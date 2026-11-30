#!/usr/bin/env python3
# ==============================================================================
# Dateipfad: bridge/bridge.py
# Zweck:     Cross-Platform HID-zu-OSC Bridge für Ulanzi D100H & REAPER DAW
# Version:   1.0.3
# Stand:     2026-11-28 13:49:03
# Autor:     Frank Kuempel (FK)
# Lizenz:    MIT
# ==============================================================================
"""
Ulanzi D100H OSC Bridge
========================
Fängt globale Tastatur-Shortcuts (Ctrl+Alt+Shift+F13 bis F24) des Ulanzi D100H
ab und transformiert sie in echtzeitfähige, beschleunigte OSC-Pakete für REAPER.

Besonderheiten:
- Windows Native Hook (WH_KEYBOARD_LL) mit 100%iger Hotkey-Unterdrückung (kein Beep/Chime)
- Cross-Platform Fallback via pynput für macOS und Linux
- Automatische Erkennung des REAPER-Vordergrundfensters (Focus Detection)
- Dynamische Drehregler-Beschleunigungskurve (Δt-Messung zwischen Dreh-Impulsen)
- Bidirektionale Kompatibilität zur REAPER Patterndatei UlanziD100H.ReaperOSC
"""

import sys
import os
import time
import json
import signal
import platform
import argparse
import threading
from typing import Dict, Any, Optional

# OSC Client Import
try:
    from pythonosc import udp_client
except ImportError:
    print("[FEHLER] 'python-osc' ist nicht installiert!")
    print("Bitte ausführen: pip install -r requirements.txt")
    sys.exit(1)

# Platform Detection
IS_WINDOWS = platform.system() == "Windows"
IS_MACOS = platform.system() == "Darwin"
IS_LINUX = platform.system() == "Linux"

if IS_WINDOWS:
    import ctypes
    from ctypes import wintypes
    user32 = ctypes.windll.user32
    kernel32 = ctypes.windll.kernel32

    # Typ-Definitionen für 32/64-Bit Kompatibilität
    ULONG_PTR = ctypes.c_ulonglong if ctypes.sizeof(ctypes.c_void_p) == 8 else ctypes.c_ulong

    class KBDLLHOOKSTRUCT(ctypes.Structure):
        _fields_ = [
            ("vkCode", wintypes.DWORD),
            ("scanCode", wintypes.DWORD),
            ("flags", wintypes.DWORD),
            ("time", wintypes.DWORD),
            ("dwExtraInfo", ULONG_PTR)
        ]

    HOOKPROC = ctypes.WINFUNCTYPE(ctypes.c_long, ctypes.c_int, wintypes.WPARAM, ctypes.POINTER(KBDLLHOOKSTRUCT))
    HC_ACTION = 0
    WH_KEYBOARD_LL = 13
    WM_KEYDOWN = 0x0100
    WM_SYSKEYDOWN = 0x0104
    WM_KEYUP = 0x0101
    WM_SYSKEYUP = 0x0105

    # Virtual Key Codes
    VK_SHIFT = 0x10
    VK_CONTROL = 0x11
    VK_MENU = 0x12  # Alt

    VK_F13 = 0x7C
    VK_F14 = 0x7D
    VK_F15 = 0x7E
    VK_F16 = 0x7F
    VK_F17 = 0x80
    VK_F18 = 0x81
    VK_F19 = 0x82
    VK_F20 = 0x83
    VK_F21 = 0x84
    VK_F22 = 0x85
    VK_F23 = 0x86
    VK_F24 = 0x87

# Virtual Key zu Input-Mapping Identifier
VK_MAP = {
    0x7C: "dial_left",         # F13
    0x7D: "dial_right",        # F14
    0x7E: "dial_press",        # F15
    0x7F: "dial_shift_left",   # F16
    0x80: "dial_shift_right",  # F17
    0x81: "button_1",          # F18
    0x82: "button_2",          # F19
    0x83: "button_3",          # F20
    0x84: "button_4",          # F21
    0x85: "button_5",          # F22
    0x86: "button_6",          # F23
    0x87: "button_7",          # F24
}


class UlanziOSCBridge:
    def __init__(self, config_path: str, host_override: Optional[str] = None, port_override: Optional[int] = None,
                 test_mode: bool = False, verbose: bool = False):
        self.config_path = config_path
        self.test_mode = test_mode
        self.verbose = verbose
        self.running = False
        self.hook_id = None
        self.last_rotary_time = 0.0

        self.load_config()

        # Command-Line Overrides
        if host_override:
            self.reaper_ip = host_override
        if port_override:
            self.reaper_port = port_override

        # OSC Client initialisieren
        try:
            self.osc_client = udp_client.SimpleUDPClient(self.reaper_ip, self.reaper_port)
            print(f"[OSC] UDP-Client bereit -> Ziel: {self.reaper_ip}:{self.reaper_port}")
        except Exception as e:
            print(f"[FEHLER] OSC-Client konnte nicht initialisiert werden: {e}")
            sys.exit(1)

    def load_config(self):
        """Lädt und validiert die Konfiguration aus config.json."""
        if not os.path.exists(self.config_path):
            print(f"[FEHLER] Konfigurationsdatei nicht gefunden: {self.config_path}")
            sys.exit(1)

        try:
            with open(self.config_path, "r", encoding="utf-8") as f:
                self.config = json.load(f)
        except Exception as e:
            print(f"[FEHLER] Konfiguration konnte nicht gelesen werden: {e}")
            sys.exit(1)

        # Netzwerk
        net = self.config.get("network", {})
        self.reaper_ip = net.get("reaper_ip", "127.0.0.1")
        self.reaper_port = net.get("reaper_port", 8000)

        # Verhalten
        beh = self.config.get("behavior", {})
        self.require_reaper_focus = beh.get("require_reaper_focus", True)
        self.suppress_hotkeys = beh.get("suppress_hotkeys", True)
        self.use_native_windows_hook = beh.get("use_native_windows_hook", True)
        if beh.get("debug_logging", False):
            self.verbose = True

        # Beschleunigung
        acc = self.config.get("acceleration", {})
        self.acc_enabled = acc.get("enabled", True)
        self.fast_threshold_ms = acc.get("fast_threshold_ms", 45)
        self.medium_threshold_ms = acc.get("medium_threshold_ms", 110)
        self.fast_multiplier = acc.get("fast_multiplier", 5.0)
        self.medium_multiplier = acc.get("medium_multiplier", 2.5)
        self.slow_multiplier = acc.get("slow_multiplier", 1.0)

        # Mappings
        self.mappings: Dict[str, Any] = self.config.get("mappings", {})

    def is_reaper_focused(self) -> bool:
        """Prüft zuverlässig, ob REAPER aktuell das aktive Vordergrundfenster ist."""
        if not self.require_reaper_focus or self.test_mode:
            return True

        if IS_WINDOWS:
            try:
                hwnd = user32.GetForegroundWindow()
                if not hwnd:
                    return False
                length = user32.GetWindowTextLengthW(hwnd)
                if length == 0:
                    return False
                buff = ctypes.create_unicode_buffer(length + 1)
                user32.GetWindowTextW(hwnd, buff, length + 1)
                title = buff.value.lower()
                return "reaper" in title
            except Exception:
                return True

        elif IS_MACOS:
            try:
                import subprocess
                cmd = 'tell application "System Events" to get name of first application process whose frontmost is true'
                res = subprocess.check_output(['osascript', '-e', cmd], stderr=subprocess.DEVNULL, timeout=0.15).decode('utf-8').strip().lower()
                return "reaper" in res
            except Exception:
                return True

        elif IS_LINUX:
            try:
                import subprocess
                res = subprocess.check_output(['xdotool', 'getwindowfocus', 'getwindowname'], stderr=subprocess.DEVNULL, timeout=0.15).decode('utf-8').strip().lower()
                return "reaper" in res
            except Exception:
                return True

        return True

    def calculate_acceleration(self) -> (float, str, float):
        """Berechnet dynamisch den Geschwindigkeitsmultiplikator anhand des Zeitintervalls Δt."""
        now = time.perf_counter()
        if self.last_rotary_time == 0.0:
            delta_ms = 999.0
        else:
            delta_ms = (now - self.last_rotary_time) * 1000.0
        self.last_rotary_time = now

        if not self.acc_enabled:
            return 1.0, "NORMAL", delta_ms

        if delta_ms <= self.fast_threshold_ms:
            return self.fast_multiplier, "FAST", delta_ms
        elif delta_ms <= self.medium_threshold_ms:
            return self.medium_multiplier, "MEDIUM", delta_ms
        else:
            return self.slow_multiplier, "SLOW", delta_ms

    def handle_input(self, input_key: str):
        """Verarbeitet einen erkannten D100H-Eingang und sendet das passende OSC-Paket."""
        mapping = self.mappings.get(input_key)
        if not mapping:
            if self.verbose:
                print(f"[INPUT] Keine Zuweisung für: {input_key}")
            return

        is_rotary = mapping.get("type") == "rotary"
        desc = mapping.get("desc", input_key)

        if is_rotary:
            mult, tier, delta_ms = self.calculate_acceleration()
            mode = mapping.get("mode", "osc_step")

            if mode == "osc_step":
                base_val = float(mapping.get("base_value", 1.0))
                scaled_val = base_val * mult
                address = mapping.get("osc_address", "/ulanzi/dial/step")
                self.osc_client.send_message(address, float(scaled_val))
                if self.verbose or self.test_mode:
                    print(f"[DIAL] {input_key.upper()} ({tier}) -> {address} {scaled_val:+.2f} (Δt: {delta_ms:.1f}ms, Mult: {mult}x)")

            elif mode == "action":
                if tier == "FAST":
                    act_id = mapping.get("reaper_action_fast") or mapping.get("reaper_action_slow")
                else:
                    act_id = mapping.get("reaper_action_slow")
                address = f"/action/{act_id}"
                self.osc_client.send_message(address, 1.0)
                if self.verbose or self.test_mode:
                    print(f"[DIAL-ACTION] {input_key.upper()} ({tier}) -> {address} (Δt: {delta_ms:.1f}ms)")
        else:
            # Button oder Dial Press
            address = mapping.get("osc_address", "/action/1007")
            raw_arg = mapping.get("osc_arg", 1.0)
            if isinstance(raw_arg, str):
                self.osc_client.send_message(address, raw_arg)
                arg_display = f'"{raw_arg}"'
            else:
                arg_val = float(raw_arg)
                self.osc_client.send_message(address, arg_val)
                arg_display = str(arg_val)
            if self.verbose or self.test_mode:
                print(f"[BUTTON] {input_key.upper()} -> {address} {arg_display} ({desc})")

    def run_windows_native_hook(self):
        """Installiert einen systemweiten Low-Level-Tastatur-Hook unter Windows mit Blockierung."""
        print("[HOOK] Starte Windows Native Low-Level Keyboard Hook (WH_KEYBOARD_LL)...")

        def hook_proc(nCode, wParam, lParam):
            if nCode == HC_ACTION and wParam in (WM_KEYDOWN, WM_SYSKEYDOWN):
                kbd = lParam.contents
                vk = kbd.vkCode

                # Prüfe, ob es eine der Tasten F13 bis F24 ist
                if vk in VK_MAP:
                    # Prüfe Modifikatoren: Strg + Alt + Umschalt
                    ctrl_down = bool(user32.GetAsyncKeyState(VK_CONTROL) & 0x8000)
                    alt_down = bool(user32.GetAsyncKeyState(VK_MENU) & 0x8000)
                    shift_down = bool(user32.GetAsyncKeyState(VK_SHIFT) & 0x8000)

                    if ctrl_down and alt_down and shift_down:
                        # Prüfe REAPER Fokus
                        if self.is_reaper_focused():
                            input_key = VK_MAP[vk]
                            self.handle_input(input_key)

                            if self.suppress_hotkeys:
                                # 1 zurückgeben unterdrückt das Weiterleiten der Taste an Windows!
                                return 1
                        else:
                            if self.verbose:
                                print(f"[IGNORIERT] Hotkey {VK_MAP[vk]} empfangen, aber REAPER ist nicht fokussiert.")

            return user32.CallNextHookEx(self.hook_id, nCode, wParam, lParam)

        self._hook_callback = HOOKPROC(hook_proc)
        self.hook_id = user32.SetWindowsHookExW(
            WH_KEYBOARD_LL,
            self._hook_callback,
            kernel32.GetModuleHandleW(None),
            0
        )

        if not self.hook_id:
            print("[WARNUNG] SetWindowsHookExW fehlgeschlagen. Wechsle zu pynput Fallback.")
            self.run_pynput_listener()
            return

        print("[HOOK] Windows Hook erfolgreich aktiv. Drücke Strg+C zum Beenden.")
        self.running = True

        # Windows Message Pump
        msg = wintypes.MSG()
        try:
            while self.running:
                # PeekMessage statt blockierendem GetMessage, um sauberen Exit zu gewährleisten
                has_msg = user32.PeekMessageW(ctypes.byref(msg), 0, 0, 0, 1)  # PM_REMOVE = 1
                if has_msg:
                    if msg.message == 0x0012:  # WM_QUIT
                        break
                    user32.TranslateMessage(ctypes.byref(msg))
                    user32.DispatchMessageW(ctypes.byref(msg))
                else:
                    time.sleep(0.005)
        except KeyboardInterrupt:
            print("\n[STOP] Beende Bridge...")
        finally:
            if self.hook_id:
                user32.UnhookWindowsHookEx(self.hook_id)
                print("[HOOK] Windows Hook ordnungsgemäß deinstalliert.")

    def run_pynput_listener(self):
        """Cross-Platform Listener unter Verwendung von pynput für macOS und Linux."""
        try:
            from pynput import keyboard
        except ImportError:
            print("[FEHLER] 'pynput' ist nicht installiert!")
            print("Bitte ausführen: pip install -r requirements.txt")
            sys.exit(1)

        print("[HOOK] Starte Cross-Platform pynput Keyboard Listener...")
        active_modifiers = set()

        # Zuordnung von pynput Key zu F13-F24
        key_str_map = {
            keyboard.Key.f13: "dial_left",
            keyboard.Key.f14: "dial_right",
            keyboard.Key.f15: "dial_press",
            keyboard.Key.f16: "dial_shift_left",
            keyboard.Key.f17: "dial_shift_right",
            keyboard.Key.f18: "button_1",
            keyboard.Key.f19: "button_2",
            keyboard.Key.f20: "button_3",
            keyboard.Key.f21: "button_4",
            keyboard.Key.f22: "button_5",
            keyboard.Key.f23: "button_6",
            keyboard.Key.f24: "button_7",
        }

        def on_press(key):
            if key in (keyboard.Key.ctrl, keyboard.Key.ctrl_l, keyboard.Key.ctrl_r):
                active_modifiers.add('ctrl')
            elif key in (keyboard.Key.alt, keyboard.Key.alt_l, keyboard.Key.alt_r):
                active_modifiers.add('alt')
            elif key in (keyboard.Key.shift, keyboard.Key.shift_l, keyboard.Key.shift_r):
                active_modifiers.add('shift')

            # Prüfe, ob Ctrl, Alt und Shift aktiv sind
            if {'ctrl', 'alt', 'shift'}.issubset(active_modifiers):
                if key in key_str_map:
                    if self.is_reaper_focused():
                        input_key = key_str_map[key]
                        self.handle_input(input_key)
                    elif self.verbose:
                        print(f"[IGNORIERT] {key} empfangen, aber REAPER ist nicht aktiv.")

        def on_release(key):
            if key in (keyboard.Key.ctrl, keyboard.Key.ctrl_l, keyboard.Key.ctrl_r):
                active_modifiers.discard('ctrl')
            elif key in (keyboard.Key.alt, keyboard.Key.alt_l, keyboard.Key.alt_r):
                active_modifiers.discard('alt')
            elif key in (keyboard.Key.shift, keyboard.Key.shift_l, keyboard.Key.shift_r):
                active_modifiers.discard('shift')

        self.running = True
        with keyboard.Listener(on_press=on_press, on_release=on_release) as listener:
            print("[HOOK] pynput Listener aktiv. Drücke Strg+C zum Beenden.")
            try:
                listener.join()
            except KeyboardInterrupt:
                print("\n[STOP] Beende Bridge...")

    def start(self):
        """Startet die Bridge passend zum Betriebssystem."""
        print("=" * 70)
        print(" Ulanzi D100H OSC Bridge v1.0.0 für REAPER DAW")
        print(f" Ziel: {self.reaper_ip}:{self.reaper_port} | Fokus-Erkennung: {self.require_reaper_focus}")
        print(f" Beschleunigung: Fast <= {self.fast_threshold_ms}ms ({self.fast_multiplier}x), Med <= {self.medium_threshold_ms}ms ({self.medium_multiplier}x)")
        print("=" * 70)

        if IS_WINDOWS and self.use_native_windows_hook:
            self.run_windows_native_hook()
        else:
            self.run_pynput_listener()


def main():
    parser = argparse.ArgumentParser(description="Ulanzi D100H HID-zu-OSC Bridge für REAPER")
    default_cfg = os.path.join(os.path.dirname(os.path.abspath(__file__)), "config.json")
    parser.add_argument("-c", "--config", default=default_cfg, help="Pfad zur config.json")
    parser.add_argument("--host", default=None, help="REAPER IP-Adresse überschreiben")
    parser.add_argument("--port", type=int, default=None, help="REAPER OSC-Port überschreiben")
    parser.add_argument("-t", "--test", action="store_true", help="Testmodus (ignoriert Fokus, loggt alle Befehle)")
    parser.add_argument("-v", "--verbose", action="store_true", help="Detaillierte Ausgaben aktivieren")
    args = parser.parse_args()

    # Sauberes Signal-Handling für Strg+C
    def sig_handler(sig, frame):
        print("\n[SIGNAL] Beenden angefordert...")
        sys.exit(0)

    signal.signal(signal.SIGINT, sig_handler)
    if hasattr(signal, "SIGTERM"):
        signal.signal(signal.SIGTERM, sig_handler)

    bridge = UlanziOSCBridge(
        config_path=args.config,
        host_override=args.host,
        port_override=args.port,
        test_mode=args.test,
        verbose=args.verbose
    )
    bridge.start()


if __name__ == "__main__":
    main()
