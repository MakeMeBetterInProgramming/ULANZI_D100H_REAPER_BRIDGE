#!/usr/bin/env python3
# ==============================================================================
# Dateipfad: bridge/bridge.py
# Zweck:     Cross-Platform HID-zu-OSC Bridge für Ulanzi D100H & REAPER DAW
# Version:   1.1.1
# Stand:     2026-11-28 17:15:00
# Autor:     Frank Kuempel (FK)
# Lizenz:    MIT
# ==============================================================================
"""
Ulanzi D100H OSC Bridge (v1.1.1)
================================
Fängt globale Tastatur-Shortcuts (26 Eingänge: Dial + Single/Double/Triple Press)
des Ulanzi D100H ab und transformiert sie in echtzeitfähige OSC-Pakete für REAPER.

Besonderheiten (v1.1.1):
- Robuste Prozess-Fokus-Erkennung via GetWindowThreadProcessId & QueryFullProcessImageNameW
  (unterstützt alle REAPER-Unterfenster wie ReaImGui, Mixer, FX Chain, Floating Windows)
- Windows Native Hook (WH_KEYBOARD_LL) mit 100%iger Hotkey-Unterdrückung (kein Beep/Chime)
- Cross-Platform Fallback via pynput für macOS und Linux
- Dynamische Drehregler-Beschleunigungskurve (Δt-Messung zwischen Dreh-Impulsen)
- Bidirektionale Kompatibilität zur REAPER Patterndatei UlanziD100H.ReaperOSC
- REAPER-Lifecycle-Watchdog (--auto-exit-with-reaper / --parent-pid) mit PID-Lockfile
"""

import sys
import os
import time
import json
import signal
import platform
import argparse
import threading
import atexit
from typing import Dict, Any, Optional

try:
    import psutil
except ImportError:
    psutil = None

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
    VK_LWIN = 0x5B  # Left Windows Key
    VK_RWIN = 0x5C  # Right Windows Key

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

# Virtual Key zu Input-Mapping Identifier (Standard Fallback)
VK_MAP = {
    0x7C: "dial_left",
    0x7D: "dial_right",
    0x7E: "dial_press",
    0x7F: "dial_shift_left",
    0x80: "dial_shift_right",
    0x81: "button_1_single",
    0x82: "button_2_single",
    0x83: "button_3_single",
    0x84: "button_4_single",
    0x85: "button_5_single",
    0x86: "button_6_single",
    0x87: "button_7_single",
}


class UlanziOSCBridge:
    def __init__(self, config_path: str, host_override: Optional[str] = None, port_override: Optional[int] = None,
                 test_mode: bool = False, verbose: bool = False, auto_exit_with_reaper: bool = False,
                 parent_pid: Optional[int] = None):
        self.config_path = config_path
        self.test_mode = test_mode
        self.verbose = verbose
        self.auto_exit_with_reaper = auto_exit_with_reaper
        self.parent_pid = parent_pid
        self.running = False
        self.hook_id = None
        self.last_rotary_time = 0.0

        # PID-Dateipfad im selben Ordner wie das Skript
        self.script_dir = os.path.dirname(os.path.abspath(__file__))
        self.pid_file = os.path.join(self.script_dir, "bridge.pid")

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

        # PID-Datei schreiben und Exit-Hook registrieren
        self.write_pid_file()
        atexit.register(self.remove_pid_file)

    def write_pid_file(self):
        """Schreibt die eigene Prozess-ID in bridge.pid zur Prozessverwaltung."""
        try:
            with open(self.pid_file, "w", encoding="utf-8") as f:
                f.write(str(os.getpid()))
        except Exception as e:
            if self.verbose:
                print(f"[WARNUNG] Konnte PID-Datei nicht schreiben: {e}")

    def remove_pid_file(self):
        """Löscht die PID-Datei beim Beenden der Bridge."""
        try:
            if os.path.exists(self.pid_file):
                os.remove(self.pid_file)
        except Exception:
            pass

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
        if not self.auto_exit_with_reaper:
            self.auto_exit_with_reaper = beh.get("auto_exit_with_reaper", False)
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
        """
        Prüft zuverlässig, ob REAPER aktuell das aktive Vordergrundfenster ist.
        Unter Windows wird primär der Prozessname (reaper.exe) des Vordergrundfensters
        via GetWindowThreadProcessId + QueryFullProcessImageNameW (bzw. psutil) ermittelt,
        damit auch ReaImGui-Fenster, Mixer, FX-Fenster etc. als REAPER erkannt werden.
        """
        if not self.require_reaper_focus or self.test_mode:
            return True

        if IS_WINDOWS:
            try:
                hwnd = user32.GetForegroundWindow()
                if not hwnd:
                    return False

                # 1. Prozess-ID des Vordergrundfensters ermitteln
                fg_pid = wintypes.DWORD()
                user32.GetWindowThreadProcessId(hwnd, ctypes.byref(fg_pid))
                pid_val = fg_pid.value

                if pid_val > 0:
                    # A. Schneller Check über psutil falls verfügbar
                    if psutil is not None:
                        try:
                            proc_name = psutil.Process(pid_val).name().lower()
                            if "reaper" in proc_name:
                                return True
                        except Exception:
                            pass

                    # B. Robuste Win32 API-Abfrage über QueryFullProcessImageNameW
                    PROCESS_QUERY_LIMITED_INFORMATION = 0x1000
                    h_proc = kernel32.OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, pid_val)
                    if h_proc:
                        try:
                            buf_size = wintypes.DWORD(1024)
                            buf = ctypes.create_unicode_buffer(1024)
                            if kernel32.QueryFullProcessImageNameW(h_proc, 0, buf, ctypes.byref(buf_size)):
                                image_path = buf.value.lower()
                                if "reaper" in image_path:
                                    return True
                        finally:
                            kernel32.CloseHandle(h_proc)

                # C. Fallback: Fenstertitel prüfen
                length = user32.GetWindowTextLengthW(hwnd)
                if length > 0:
                    buff = ctypes.create_unicode_buffer(length + 1)
                    user32.GetWindowTextW(hwnd, buff, length + 1)
                    title = buff.value.lower()
                    if "reaper" in title:
                        return True

                return False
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

    def is_reaper_process_alive(self) -> bool:
        """Prüft, ob der REAPER-Prozess im Betriebssystem noch aktiv ausgeführt wird."""
        # 1. Spezifische Parent-PID prüfen, falls übergeben
        if self.parent_pid:
            if IS_WINDOWS:
                try:
                    SYNCHRONIZE = 0x00100000
                    PROCESS_QUERY_LIMITED_INFORMATION = 0x1000
                    handle = kernel32.OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION | SYNCHRONIZE, False, int(self.parent_pid))
                    if not handle:
                        return False
                    exit_code = wintypes.DWORD()
                    kernel32.GetExitCodeProcess(handle, ctypes.byref(exit_code))
                    kernel32.CloseHandle(handle)
                    return exit_code.value == 259  # STILL_ACTIVE = 259
                except Exception:
                    pass
            else:
                try:
                    os.kill(int(self.parent_pid), 0)
                    return True
                except (OSError, ProcessLookupError):
                    return False

        # 2. Generischer Prozess-Check nach Name
        if IS_WINDOWS:
            try:
                TH32CS_SNAPPROCESS = 0x00000002

                class PROCESSENTRY32W(ctypes.Structure):
                    _fields_ = [
                        ('dwSize', wintypes.DWORD),
                        ('cntUsage', wintypes.DWORD),
                        ('th32ProcessID', wintypes.DWORD),
                        ('th32DefaultHeapID', ctypes.c_void_p),
                        ('th32ModuleID', wintypes.DWORD),
                        ('cntThreads', wintypes.DWORD),
                        ('th32ParentProcessID', wintypes.DWORD),
                        ('pcPriClassBase', ctypes.c_long),
                        ('dwFlags', wintypes.DWORD),
                        ('szExeFile', ctypes.c_wchar * 260)
                    ]

                h_snap = kernel32.CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0)
                if h_snap == -1 or not h_snap:
                    return True
                entry = PROCESSENTRY32W()
                entry.dwSize = ctypes.sizeof(PROCESSENTRY32W)
                has_next = kernel32.Process32FirstW(h_snap, ctypes.byref(entry))
                found = False
                while has_next:
                    if "reaper" in entry.szExeFile.lower():
                        found = True
                        break
                    has_next = kernel32.Process32NextW(h_snap, ctypes.byref(entry))
                kernel32.CloseHandle(h_snap)
                return found
            except Exception:
                return True
        else:
            try:
                import subprocess
                res = subprocess.check_output(['pgrep', '-i', 'reaper'], stderr=subprocess.DEVNULL)
                return len(res.strip()) > 0
            except Exception:
                return True

    def start_watchdog(self):
        """Startet einen Hintergrund-Watchdog, der die Bridge beendet, wenn REAPER schließt."""
        if not (self.auto_exit_with_reaper or self.parent_pid):
            return

        def watchdog_loop():
            if self.verbose:
                print(f"[WATCHDOG] REAPER-Prozessüberwachung aktiv (Parent-PID: {self.parent_pid})...")
            reaper_ever_seen = False

            # Kurze Pause für den REAPER-Start
            time.sleep(1.0)

            while self.running:
                is_alive = self.is_reaper_process_alive()
                if is_alive:
                    reaper_ever_seen = True
                elif reaper_ever_seen:
                    # Zweite Prüfung nach 600ms gegen kurzzeitige Abweichungen
                    time.sleep(0.6)
                    if not self.is_reaper_process_alive():
                        print("\n[WATCHDOG] REAPER wurde beendet. Beende Ulanzi Bridge automatisch...")
                        self.stop()
                        break
                time.sleep(2.0)

        t = threading.Thread(target=watchdog_loop, daemon=True, name="ReaperWatchdog")
        t.start()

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
        if not mapping and input_key.endswith("_single"):
            # Abwärtskompatibler Fallback für "button_X"
            mapping = self.mappings.get(input_key[:-7])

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
            # Button (Single / Double / Triple) oder Dial Press
            address = mapping.get("osc_address", "")
            raw_arg = mapping.get("osc_arg", 1.0)
            if isinstance(raw_arg, str):
                arg_val = raw_arg
                arg_display = f'"{raw_arg}"'
            else:
                arg_val = float(raw_arg)
                arg_display = str(arg_val)

            # 1. Konfigurierte OSC-Adresse senden (z. B. /ulanzi/button/1/single)
            if address:
                self.osc_client.send_message(address, arg_val)

            # 2. Falls eine REAPER Action-ID hinterlegt ist, direkt abfeuern
            act_id = mapping.get("reaper_action")
            if act_id:
                if isinstance(act_id, str) and not act_id.isdigit():
                    self.osc_client.send_message("/action/str", act_id)
                else:
                    self.osc_client.send_message(f"/action/{act_id}", 1.0)
                    press_type = "single"
                    if "_double" in input_key:
                        press_type = "double"
                    elif "_triple" in input_key:
                        press_type = "triple"
                    self.osc_client.send_message(f"/ulanzi/button/{act_id}/{press_type}", 1.0)

            if self.verbose or self.test_mode:
                print(f"[BUTTON] {input_key.upper()} -> {address} {arg_display} (Action: {act_id or '-'}) ({desc})")

    def run_windows_native_hook(self):
        """Installiert einen systemweiten Low-Level-Tastatur-Hook unter Windows mit Blockierung."""
        print("[HOOK] Starte Windows Native Low-Level Keyboard Hook (WH_KEYBOARD_LL)...")

        def hook_proc(nCode, wParam, lParam):
            if nCode == HC_ACTION and wParam in (WM_KEYDOWN, WM_SYSKEYDOWN):
                kbd = lParam.contents
                vk = kbd.vkCode

                # Prüfe F13 (0x7C) bis F24 (0x87)
                if 0x7C <= vk <= 0x87:
                    ctrl_down = bool(user32.GetAsyncKeyState(VK_CONTROL) & 0x8000)
                    alt_down = bool(user32.GetAsyncKeyState(VK_MENU) & 0x8000)
                    shift_down = bool(user32.GetAsyncKeyState(VK_SHIFT) & 0x8000)
                    win_down = bool((user32.GetAsyncKeyState(0x5B) & 0x8000) or (user32.GetAsyncKeyState(0x5C) & 0x8000))

                    input_key = None

                    # Modus 1: Ctrl + Alt + Shift (ohne Win) -> Dial (F13-F17) & Buttons 1-7 Single (F18-F24)
                    if ctrl_down and alt_down and shift_down and not win_down:
                        if vk == 0x7C: input_key = "dial_left"
                        elif vk == 0x7D: input_key = "dial_right"
                        elif vk == 0x7E: input_key = "dial_press"
                        elif vk == 0x7F: input_key = "dial_shift_left"
                        elif vk == 0x80: input_key = "dial_shift_right"
                        elif 0x81 <= vk <= 0x87:
                            btn_idx = vk - 0x81 + 1  # F18 -> 1 ... F24 -> 7
                            input_key = f"button_{btn_idx}_single"

                    # Modus 2: Ctrl + Shift + Win (ohne Alt) -> Buttons 1-7 Double (F13-F19)
                    elif ctrl_down and shift_down and win_down and not alt_down:
                        if 0x7C <= vk <= 0x82:
                            btn_idx = vk - 0x7C + 1  # F13 -> 1 ... F19 -> 7
                            input_key = f"button_{btn_idx}_double"

                    # Modus 3: Alt + Shift + Win (ohne Ctrl) -> Buttons 1-7 Triple (F13-F19)
                    elif alt_down and shift_down and win_down and not ctrl_down:
                        if 0x7C <= vk <= 0x82:
                            btn_idx = vk - 0x7C + 1  # F13 -> 1 ... F19 -> 7
                            input_key = f"button_{btn_idx}_triple"

                    if input_key:
                        if self.is_reaper_focused():
                            self.handle_input(input_key)
                            if self.suppress_hotkeys:
                                return 1  # Verhindert Weiterleitung an Windows & Startmenü
                        else:
                            if self.verbose:
                                print(f"[IGNORIERT] {input_key} empfangen, aber REAPER ist nicht fokussiert.")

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

        print("[HOOK] Windows Hook erfolgreich aktiv (26 Eingänge: Single/Double/Triple). Drücke Strg+C zum Beenden.")
        self.running = True
        self.start_watchdog()

        # Windows Message Pump
        msg = wintypes.MSG()
        try:
            while self.running:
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
            self.stop()

    def run_pynput_listener(self):
        """Cross-Platform Listener unter Verwendung von pynput für macOS und Linux."""
        try:
            from pynput import keyboard
        except ImportError:
            print("[FEHLER] 'pynput' ist nicht installiert!")
            print("Bitte ausführen: pip install -r requirements.txt")
            sys.exit(1)

        print("[HOOK] Starte Cross-Platform pynput Keyboard Listener (26 Eingänge)...")
        active_modifiers = set()

        def on_press(key):
            if key in (keyboard.Key.ctrl, keyboard.Key.ctrl_l, keyboard.Key.ctrl_r):
                active_modifiers.add('ctrl')
            elif key in (keyboard.Key.alt, keyboard.Key.alt_l, keyboard.Key.alt_r):
                active_modifiers.add('alt')
            elif key in (keyboard.Key.shift, keyboard.Key.shift_l, keyboard.Key.shift_r):
                active_modifiers.add('shift')
            elif key in (keyboard.Key.cmd, keyboard.Key.cmd_l, keyboard.Key.cmd_r):
                active_modifiers.add('win')

            ctrl_down = 'ctrl' in active_modifiers
            alt_down = 'alt' in active_modifiers
            shift_down = 'shift' in active_modifiers
            win_down = 'win' in active_modifiers

            input_key = None

            # 1. Single Press & Dial: Ctrl + Alt + Shift (ohne Win)
            if ctrl_down and alt_down and shift_down and not win_down:
                single_map = {
                    keyboard.Key.f13: "dial_left",
                    keyboard.Key.f14: "dial_right",
                    keyboard.Key.f15: "dial_press",
                    keyboard.Key.f16: "dial_shift_left",
                    keyboard.Key.f17: "dial_shift_right",
                    keyboard.Key.f18: "button_1_single",
                    keyboard.Key.f19: "button_2_single",
                    keyboard.Key.f20: "button_3_single",
                    keyboard.Key.f21: "button_4_single",
                    keyboard.Key.f22: "button_5_single",
                    keyboard.Key.f23: "button_6_single",
                    keyboard.Key.f24: "button_7_single",
                }
                input_key = single_map.get(key)

            # 2. Double Press: Ctrl + Shift + Win (ohne Alt) -> F13..F19 (Button 1..7)
            elif ctrl_down and shift_down and win_down and not alt_down:
                double_map = {
                    keyboard.Key.f13: "button_1_double",
                    keyboard.Key.f14: "button_2_double",
                    keyboard.Key.f15: "button_3_double",
                    keyboard.Key.f16: "button_4_double",
                    keyboard.Key.f17: "button_5_double",
                    keyboard.Key.f18: "button_6_double",
                    keyboard.Key.f19: "button_7_double",
                }
                input_key = double_map.get(key)

            # 3. Triple Press: Alt + Shift + Win (ohne Ctrl) -> F13..F19 (Button 1..7)
            elif alt_down and shift_down and win_down and not ctrl_down:
                triple_map = {
                    keyboard.Key.f13: "button_1_triple",
                    keyboard.Key.f14: "button_2_triple",
                    keyboard.Key.f15: "button_3_triple",
                    keyboard.Key.f16: "button_4_triple",
                    keyboard.Key.f17: "button_5_triple",
                    keyboard.Key.f18: "button_6_triple",
                    keyboard.Key.f19: "button_7_triple",
                }
                input_key = triple_map.get(key)

            if input_key:
                if self.is_reaper_focused():
                    self.handle_input(input_key)
                elif self.verbose:
                    print(f"[IGNORIERT] {input_key} empfangen, aber REAPER ist nicht aktiv.")

        def on_release(key):
            if key in (keyboard.Key.ctrl, keyboard.Key.ctrl_l, keyboard.Key.ctrl_r):
                active_modifiers.discard('ctrl')
            elif key in (keyboard.Key.alt, keyboard.Key.alt_l, keyboard.Key.alt_r):
                active_modifiers.discard('alt')
            elif key in (keyboard.Key.shift, keyboard.Key.shift_l, keyboard.Key.shift_r):
                active_modifiers.discard('shift')
            elif key in (keyboard.Key.cmd, keyboard.Key.cmd_l, keyboard.Key.cmd_r):
                active_modifiers.discard('win')

        self.running = True
        self.start_watchdog()
        self._listener = keyboard.Listener(on_press=on_press, on_release=on_release)
        self._listener.start()
        print("[HOOK] pynput Listener aktiv. Drücke Strg+C zum Beenden.")
        try:
            while self.running:
                time.sleep(0.1)
        except KeyboardInterrupt:
            print("\n[STOP] Beende Bridge...")
        finally:
            self.stop()

    def stop(self):
        """Beendet alle aktiven Hooks, Threads und löscht das PID-File."""
        self.running = False
        if IS_WINDOWS and self.hook_id:
            try:
                user32.UnhookWindowsHookEx(self.hook_id)
                self.hook_id = None
                print("[HOOK] Windows Hook ordnungsgemäß deinstalliert.")
            except Exception:
                pass
        self.remove_pid_file()
        # Beenden erzwingen, falls noch Windows Message Loop wartet
        if IS_WINDOWS:
            try:
                user32.PostQuitMessage(0)
            except Exception:
                pass

    def start(self):
        """Startet die Bridge passend zum Betriebssystem."""
        print("=" * 70)
        print(" Ulanzi D100H OSC Bridge v1.1.1 für REAPER DAW")
        print(f" Ziel: {self.reaper_ip}:{self.reaper_port} | Fokus-Erkennung: {self.require_reaper_focus}")
        print(f" Modus: 26 Eingänge (5 Dial + 7 Single + 7 Double + 7 Triple Press)")
        print(f" PID-Datei: {self.pid_file} (PID: {os.getpid()})")
        if self.auto_exit_with_reaper or self.parent_pid:
            print(f" Watchdog: Aktiviert (beendet Bridge automatisch mit REAPER)")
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
    parser.add_argument("--auto-exit-with-reaper", action="store_true", help="Beendet die Bridge automatisch, wenn REAPER schließt")
    parser.add_argument("--parent-pid", type=int, default=None, help="Prozess-ID von REAPER zur Überwachung")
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
        verbose=args.verbose,
        auto_exit_with_reaper=args.auto_exit_with_reaper,
        parent_pid=args.parent_pid
    )
    bridge.start()


if __name__ == "__main__":
    main()
