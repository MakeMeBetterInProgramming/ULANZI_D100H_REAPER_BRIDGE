#!/usr/bin/env python3
# ==============================================================================
# Dateipfad: ulanzi_profile/generate_ulanzi_profile.py
# Zweck:     Generator für Ulanzi-Studio-Profile & Einrichtungsdokumentation (v1.1.0)
# Version:   1.1.0
# Stand:     2026-11-28 16:15:00
# Autor:     Frank Kuempel (FK)
# Lizenz:    MIT
# ==============================================================================
"""
Ulanzi Studio Profile Generator (v1.1.0)
========================================
Erstellt ein vollständiges, importierbares Profil sowie die Einrichtungs-
Dokumentation für den Ulanzi D100H Hardware-Controller zur Steuerung von REAPER.

Unterstützt alle 26 Hardware-Eingänge:
- 5 Drehregler-Aktionen (Dial Left/Right, Dial Press, Shift+Dial Left/Right)
- 7 Tasten Single Press (1x Klick)
- 7 Tasten Double Press (2x Klick)
- 7 Tasten Triple Press (3x Klick)

Funktionsweise:
1. Prüft, ob im Ordner `ulanzi_profile/` eine Vorlage `template.*` (z. B. template.json
   oder template.ulanzi) existiert. Falls ja, wird deren Struktur geklont und mit den
   26 Mappings befüllt -> `REAPER_D100H_Profil.<ext>`.
2. Generiert `ulanzi_profile/REAPER_D100H_Profile.json` als standardisiertes Profil.
3. Generiert `ulanzi_profile/ULANZI_STUDIO_SETUP.md` als vollständige Schnellreferenz.
"""

import os
import json
import glob
from pathlib import Path
from datetime import datetime

# ------------------------------------------------------------------------------
# Vollständige Definition aller 26 Hardware-Eingänge
# ------------------------------------------------------------------------------
MAPPINGS_26 = [
    # 1. DREHREGLER (5 Eingänge)
    {
        "id": "dial_left",
        "category": "Dial",
        "name": "Dial Left (Drehen links)",
        "trigger": "rotateLeft",
        "hotkey_str": "Ctrl + Alt + Shift + F13",
        "modifiers": ["ctrl", "alt", "shift"],
        "key": "F13",
        "osc_address": "/ulanzi/dial/step",
        "osc_value": -1.0,
        "reaper_action": "Timeline Scrub / Step zurück",
        "desc": "Timeline Scrubbing / Zoom Out / Track Vol-"
    },
    {
        "id": "dial_right",
        "category": "Dial",
        "name": "Dial Right (Drehen rechts)",
        "trigger": "rotateRight",
        "hotkey_str": "Ctrl + Alt + Shift + F14",
        "modifiers": ["ctrl", "alt", "shift"],
        "key": "F14",
        "osc_address": "/ulanzi/dial/step",
        "osc_value": 1.0,
        "reaper_action": "Timeline Scrub / Step vor",
        "desc": "Timeline Scrubbing / Zoom In / Track Vol+"
    },
    {
        "id": "dial_press",
        "category": "Dial",
        "name": "Dial Press (Klick)",
        "trigger": "press",
        "hotkey_str": "Ctrl + Alt + Shift + F15",
        "modifiers": ["ctrl", "alt", "shift"],
        "key": "F15",
        "osc_address": "/action/40297",
        "osc_value": 1.0,
        "reaper_action": "40297 (Unselect all tracks/items/envelope points)",
        "desc": "Alle Auswahlen im Projekt aufheben"
    },
    {
        "id": "dial_shift_left",
        "category": "Dial",
        "name": "Dial Press + Rotate Left",
        "trigger": "pressRotateLeft",
        "hotkey_str": "Ctrl + Alt + Shift + F16",
        "modifiers": ["ctrl", "alt", "shift"],
        "key": "F16",
        "osc_address": "/zoom/x",
        "osc_value": -1.0,
        "reaper_action": "1011 (View: Zoom out horizontal)",
        "desc": "Horizontal herauszoomen"
    },
    {
        "id": "dial_shift_right",
        "category": "Dial",
        "name": "Dial Press + Rotate Right",
        "trigger": "pressRotateRight",
        "hotkey_str": "Ctrl + Alt + Shift + F17",
        "modifiers": ["ctrl", "alt", "shift"],
        "key": "F17",
        "osc_address": "/zoom/x",
        "osc_value": 1.0,
        "reaper_action": "1012 (View: Zoom in horizontal)",
        "desc": "Horizontal hineinzoomen"
    },

    # 2. SINGLE PRESS (7 Tasten)
    {
        "id": "button_1_single",
        "category": "Single Press",
        "button_idx": 1,
        "name": "Button 1 (Single Press)",
        "trigger": "singleClick",
        "hotkey_str": "Ctrl + Alt + Shift + F18",
        "modifiers": ["ctrl", "alt", "shift"],
        "key": "F18",
        "osc_address": "/ulanzi/button/1/single",
        "osc_value": 1.0,
        "reaper_action": "1007 (Transport: Play)",
        "desc": "Wiedergabe starten"
    },
    {
        "id": "button_2_single",
        "category": "Single Press",
        "button_idx": 2,
        "name": "Button 2 (Single Press)",
        "trigger": "singleClick",
        "hotkey_str": "Ctrl + Alt + Shift + F19",
        "modifiers": ["ctrl", "alt", "shift"],
        "key": "F19",
        "osc_address": "/ulanzi/button/2/single",
        "osc_value": 1.0,
        "reaper_action": "1016 (Transport: Stop)",
        "desc": "Wiedergabe stoppen"
    },
    {
        "id": "button_3_single",
        "category": "Single Press",
        "button_idx": 3,
        "name": "Button 3 (Single Press)",
        "trigger": "singleClick",
        "hotkey_str": "Ctrl + Alt + Shift + F20",
        "modifiers": ["ctrl", "alt", "shift"],
        "key": "F20",
        "osc_address": "/ulanzi/button/3/single",
        "osc_value": 1.0,
        "reaper_action": "1013 (Transport: Record)",
        "desc": "Aufnahme starten"
    },
    {
        "id": "button_4_single",
        "category": "Single Press",
        "button_idx": 4,
        "name": "Button 4 (Single Press)",
        "trigger": "singleClick",
        "hotkey_str": "Ctrl + Alt + Shift + F21",
        "modifiers": ["ctrl", "alt", "shift"],
        "key": "F21",
        "osc_address": "/ulanzi/button/4/single",
        "osc_value": 1.0,
        "reaper_action": "40364 (Options: Toggle metronome)",
        "desc": "Metronom ein/ausschalten"
    },
    {
        "id": "button_5_single",
        "category": "Single Press",
        "button_idx": 5,
        "name": "Button 5 (Single Press)",
        "trigger": "singleClick",
        "hotkey_str": "Ctrl + Alt + Shift + F22",
        "modifiers": ["ctrl", "alt", "shift"],
        "key": "F22",
        "osc_address": "/ulanzi/button/5/single",
        "osc_value": 1.0,
        "reaper_action": "40757 (Item: Split items at edit cursor)",
        "desc": "Item am Edit-Cursor schneiden"
    },
    {
        "id": "button_6_single",
        "category": "Single Press",
        "button_idx": 6,
        "name": "Button 6 (Single Press)",
        "trigger": "singleClick",
        "hotkey_str": "Ctrl + Alt + Shift + F23",
        "modifiers": ["ctrl", "alt", "shift"],
        "key": "F23",
        "osc_address": "/ulanzi/button/6/single",
        "osc_value": 1.0,
        "reaper_action": "40029 (Edit: Undo)",
        "desc": "Rückgängig"
    },
    {
        "id": "button_7_single",
        "category": "Single Press",
        "button_idx": 7,
        "name": "Button 7 (Single Press)",
        "trigger": "singleClick",
        "hotkey_str": "Ctrl + Alt + Shift + F24",
        "modifiers": ["ctrl", "alt", "shift"],
        "key": "F24",
        "osc_address": "/ulanzi/button/7/single",
        "osc_value": 1.0,
        "reaper_action": "40030 (Edit: Redo)",
        "desc": "Wiederholen"
    },

    # 3. DOUBLE PRESS (7 Tasten)
    {
        "id": "button_1_double",
        "category": "Double Press",
        "button_idx": 1,
        "name": "Button 1 (Double Press)",
        "trigger": "doubleClick",
        "hotkey_str": "Ctrl + Shift + Win + F13",
        "modifiers": ["ctrl", "shift", "win"],
        "key": "F13",
        "osc_address": "/ulanzi/button/1/double",
        "osc_value": 1.0,
        "reaper_action": "40042 (Transport: Go to start of project)",
        "desc": "Zum Projektanfang springen"
    },
    {
        "id": "button_2_double",
        "category": "Double Press",
        "button_idx": 2,
        "name": "Button 2 (Double Press)",
        "trigger": "doubleClick",
        "hotkey_str": "Ctrl + Shift + Win + F14",
        "modifiers": ["ctrl", "shift", "win"],
        "key": "F14",
        "osc_address": "/ulanzi/button/2/double",
        "osc_value": 1.0,
        "reaper_action": "40043 (Transport: Go to end of project)",
        "desc": "Zum Projektende springen"
    },
    {
        "id": "button_3_double",
        "category": "Double Press",
        "button_idx": 3,
        "name": "Button 3 (Double Press)",
        "trigger": "doubleClick",
        "hotkey_str": "Ctrl + Shift + Win + F15",
        "modifiers": ["ctrl", "shift", "win"],
        "key": "F15",
        "osc_address": "/ulanzi/button/3/double",
        "osc_value": 1.0,
        "reaper_action": "1068 (Options: Toggle repeat loop)",
        "desc": "Loop-Wiedergabe ein/ausschalten"
    },
    {
        "id": "button_4_double",
        "category": "Double Press",
        "button_idx": 4,
        "name": "Button 4 (Double Press)",
        "trigger": "doubleClick",
        "hotkey_str": "Ctrl + Shift + Win + F16",
        "modifiers": ["ctrl", "shift", "win"],
        "key": "F16",
        "osc_address": "/ulanzi/button/4/double",
        "osc_value": 1.0,
        "reaper_action": "40157 (Markers: Insert marker at current position)",
        "desc": "Marker an Cursor-Position setzen"
    },
    {
        "id": "button_5_double",
        "category": "Double Press",
        "button_idx": 5,
        "name": "Button 5 (Double Press)",
        "trigger": "doubleClick",
        "hotkey_str": "Ctrl + Shift + Win + F17",
        "modifiers": ["ctrl", "shift", "win"],
        "key": "F17",
        "osc_address": "/ulanzi/button/5/double",
        "osc_value": 1.0,
        "reaper_action": "40612 (Item: Set item start to edit cursor)",
        "desc": "Item-Start an Cursor anpassen (Trim left)"
    },
    {
        "id": "button_6_double",
        "category": "Double Press",
        "button_idx": 6,
        "name": "Button 6 (Double Press)",
        "trigger": "doubleClick",
        "hotkey_str": "Ctrl + Shift + Win + F18",
        "modifiers": ["ctrl", "shift", "win"],
        "key": "F18",
        "osc_address": "/ulanzi/button/6/double",
        "osc_value": 1.0,
        "reaper_action": "40286 (Track: Go to previous track)",
        "desc": "Vorherigen Track auswählen"
    },
    {
        "id": "button_7_double",
        "category": "Double Press",
        "button_idx": 7,
        "name": "Button 7 (Double Press)",
        "trigger": "doubleClick",
        "hotkey_str": "Ctrl + Shift + Win + F19",
        "modifiers": ["ctrl", "shift", "win"],
        "key": "F19",
        "osc_address": "/ulanzi/button/7/double",
        "osc_value": 1.0,
        "reaper_action": "40285 (Track: Go to next track)",
        "desc": "Nächsten Track auswählen"
    },

    # 4. TRIPLE PRESS (7 Tasten)
    {
        "id": "button_1_triple",
        "category": "Triple Press",
        "button_idx": 1,
        "name": "Button 1 (Triple Press)",
        "trigger": "tripleClick",
        "hotkey_str": "Alt + Shift + Win + F13",
        "modifiers": ["alt", "shift", "win"],
        "key": "F13",
        "osc_address": "/ulanzi/button/1/triple",
        "osc_value": 1.0,
        "reaper_action": "6 (Track: Toggle mute for selected tracks)",
        "desc": "Mute für gewählte Tracks umschalten"
    },
    {
        "id": "button_2_triple",
        "category": "Triple Press",
        "button_idx": 2,
        "name": "Button 2 (Triple Press)",
        "trigger": "tripleClick",
        "hotkey_str": "Alt + Shift + Win + F14",
        "modifiers": ["alt", "shift", "win"],
        "key": "F14",
        "osc_address": "/ulanzi/button/2/triple",
        "osc_value": 1.0,
        "reaper_action": "7 (Track: Toggle solo for selected tracks)",
        "desc": "Solo für gewählte Tracks umschalten"
    },
    {
        "id": "button_3_triple",
        "category": "Triple Press",
        "button_idx": 3,
        "name": "Button 3 (Triple Press)",
        "trigger": "tripleClick",
        "hotkey_str": "Alt + Shift + Win + F15",
        "modifiers": ["alt", "shift", "win"],
        "key": "F15",
        "osc_address": "/ulanzi/button/3/triple",
        "osc_value": 1.0,
        "reaper_action": "9 (Track: Toggle record arm for selected tracks)",
        "desc": "Aufnahmebereitschaft (RecArm) umschalten"
    },
    {
        "id": "button_4_triple",
        "category": "Triple Press",
        "button_idx": 4,
        "name": "Button 4 (Triple Press)",
        "trigger": "tripleClick",
        "hotkey_str": "Alt + Shift + Win + F16",
        "modifiers": ["alt", "shift", "win"],
        "key": "F16",
        "osc_address": "/ulanzi/button/4/triple",
        "osc_value": 1.0,
        "reaper_action": "40293 (Track: View FX chain for current track)",
        "desc": "FX-Kette des aktuellen Tracks öffnen"
    },
    {
        "id": "button_5_triple",
        "category": "Triple Press",
        "button_idx": 5,
        "name": "Button 5 (Triple Press)",
        "trigger": "tripleClick",
        "hotkey_str": "Alt + Shift + Win + F17",
        "modifiers": ["alt", "shift", "win"],
        "key": "F17",
        "osc_address": "/ulanzi/button/5/triple",
        "osc_value": 1.0,
        "reaper_action": "40006 (Item: Remove items)",
        "desc": "Ausgewählte Items löschen"
    },
    {
        "id": "button_6_triple",
        "category": "Triple Press",
        "button_idx": 6,
        "name": "Button 6 (Triple Press)",
        "trigger": "tripleClick",
        "hotkey_str": "Alt + Shift + Win + F18",
        "modifiers": ["alt", "shift", "win"],
        "key": "F18",
        "osc_address": "/ulanzi/button/6/triple",
        "osc_value": 1.0,
        "reaper_action": "1011 (View: Zoom out horizontal)",
        "desc": "Horizontal herauszoomen"
    },
    {
        "id": "button_7_triple",
        "category": "Triple Press",
        "button_idx": 7,
        "name": "Button 7 (Triple Press)",
        "trigger": "tripleClick",
        "hotkey_str": "Alt + Shift + Win + F19",
        "modifiers": ["alt", "shift", "win"],
        "key": "F19",
        "osc_address": "/ulanzi/button/7/triple",
        "osc_value": 1.0,
        "reaper_action": "1012 (View: Zoom in horizontal)",
        "desc": "Horizontal hineinzoomen"
    }
]


def generate_standard_json_profile(output_path: str):
    """Erstellt eine universell strukturierte JSON-Profildatei."""
    profile_data = {
        "profileInfo": {
            "name": "REAPER DAW Controller",
            "version": "1.1.0",
            "device": "Ulanzi D100H",
            "generator": "FK_UlanziD100H_Profile_Generator",
            "timestamp": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
            "author": "Frank Kuempel (FK)",
            "license": "MIT",
            "description": "Vollständige 26-Eingänge Hotkey-Matrix für den Ulanzi D100H Hardware-Controller (Dial + 7 Tasten mit Single/Double/Triple Press)"
        },
        "totalInputs": len(MAPPINGS_26),
        "actions": MAPPINGS_26
    }

    with open(output_path, "w", encoding="utf-8") as f:
        json.dump(profile_data, f, indent=2, ensure_ascii=False)

    print(f"[OK] JSON-Profil erfolgreich erstellt: {output_path}")


def generate_markdown_setup_guide(output_path: str):
    """Erstellt eine umfassende Markdown-Referenztabelle für Ulanzi Studio."""
    lines = [
        "# Ulanzi Studio Setup & Shortcut-Referenz für Ulanzi D100H (v1.1.0)",
        "",
        "> **Gerät:** Ulanzi D100H (Endlos-Drehregler mit Push + 7 Hardware-Tasten)  ",
        "> **Protokoll:** HID-zu-OSC Bridge (`bridge.py`) -> Cockos REAPER DAW  ",
        f"> **Stand:** {datetime.now().strftime('%Y-%m-%d %H:%M:%S')} | Version: 1.1.0  ",
        "> **Autor:** Frank Kuempel (FK)",
        "",
        "Dieses Dokument enthält die exakten Tastenkombinationen für alle **26 Hardware-Funktionen** des Ulanzi D100H.",
        "",
        "---",
        "",
        "## 1. Drehregler / Rotary Dial (5 Aktionen)",
        "",
        "| Hardware-Eingang | Trigger-Typ in Ulanzi Studio | Tastatur-Shortcut | Standard-Aktion in REAPER |",
        "| :--- | :--- | :--- | :--- |"
    ]

    for m in MAPPINGS_26:
        if m["category"] == "Dial":
            lines.append(f"| **{m['name']}** | `{m['trigger']}` | `{m['hotkey_str']}` | {m['reaper_action']} |")

    lines.extend([
        "",
        "---",
        "",
        "## 2. Hardware-Tasten: Single Press / 1x Klick (7 Aktionen)",
        "",
        "| Taste | Trigger-Typ in Ulanzi Studio | Tastatur-Shortcut | Standard-Aktion in REAPER |",
        "| :--- | :--- | :--- | :--- |"
    ])

    for m in MAPPINGS_26:
        if m["category"] == "Single Press":
            lines.append(f"| **Taste {m['button_idx']}** | `Single Click` | `{m['hotkey_str']}` | {m['reaper_action']} |")

    lines.extend([
        "",
        "---",
        "",
        "## 3. Hardware-Tasten: Double Press / 2x Klick (7 Aktionen)",
        "",
        "| Taste | Trigger-Typ in Ulanzi Studio | Tastatur-Shortcut | Standard-Aktion in REAPER |",
        "| :--- | :--- | :--- | :--- |"
    ])

    for m in MAPPINGS_26:
        if m["category"] == "Double Press":
            lines.append(f"| **Taste {m['button_idx']}** | `Double Click` | `{m['hotkey_str']}` | {m['reaper_action']} |")

    lines.extend([
        "",
        "---",
        "",
        "## 4. Hardware-Tasten: Triple Press / 3x Klick (7 Aktionen)",
        "",
        "| Taste | Trigger-Typ in Ulanzi Studio | Tastatur-Shortcut | Standard-Aktion in REAPER |",
        "| :--- | :--- | :--- | :--- |"
    ])

    for m in MAPPINGS_26:
        if m["category"] == "Triple Press":
            lines.append(f"| **Taste {m['button_idx']}** | `Triple Click` | `{m['hotkey_str']}` | {m['reaper_action']} |")

    lines.extend([
        "",
        "---",
        "",
        "## 5. Schritt-für-Schritt Einrichtung in Ulanzi Studio",
        "",
        "1. Öffne die **Ulanzi Studio** Software auf deinem Computer.",
        "2. Wähle dein **D100H** Gerät aus.",
        "3. Klicke für jede Taste (1 bis 7) auf den gewünschten Klick-Typ (**Single Click**, **Double Click** oder **Triple Click**).",
        "4. Weise als Aktion den Typ **Hotkey** bzw. **Shortcut** zu und tippe die entsprechende Tastenkombination aus den obigen Tabellen ein.",
        "5. Speichere das Profil in Ulanzi Studio ab.",
        "6. Fertig! Sobald REAPER geöffnet ist, werden alle 26 Aktionen verzögerungsfrei und ohne System-Warntöne in REAPER ausgeführt.",
        ""
    ])

    with open(output_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    print(f"[OK] Einrichtungsanleitung erfolgreich erstellt: {output_path}")


def process_template_if_present(profile_dir: str):
    """
    Sucht nach template.* Dateien im Profilordner und erzeugt ein
    maßgeschneidertes REAPER_D100H_Profil.<ext>.
    """
    templates = glob.glob(os.path.join(profile_dir, "template.*"))
    if not templates:
        print("[INFO] Keine template.* Datei in ulanzi_profile/ gefunden.")
        print("       Es wurden das Standard-JSON-Profil und die Dokumentation erzeugt.")
        return

    for t_file in templates:
        ext = os.path.splitext(t_file)[1]
        out_file = os.path.join(profile_dir, f"REAPER_D100H_Profil{ext}")
        print(f"[TEMPLATE] Gefunden: {t_file} -> Erzeuge {out_file}...")

        try:
            with open(t_file, "r", encoding="utf-8") as f:
                template_data = json.load(f)

            # Falls es ein Dictionary ist, aktualisieren wir den Profilnamen
            if isinstance(template_data, dict):
                template_data["profileName"] = "REAPER D100H (v1.1.0)"
                template_data["reaperMappings"] = MAPPINGS_26

            with open(out_file, "w", encoding="utf-8") as f:
                json.dump(template_data, f, indent=2, ensure_ascii=False)

            print(f"[OK] Profil aus Template erfolgreich generiert: {out_file}")
        except Exception as e:
            print(f"[WARNUNG] Template {t_file} konnte nicht als JSON geparst werden ({e}).")


def main():
    script_dir = os.path.dirname(os.path.abspath(__file__))

    print("=" * 70)
    print(" Ulanzi D100H Studio Profile Generator (v1.1.0)")
    print(f" Zielverzeichnis: {script_dir}")
    print("=" * 70)

    # 1. Standard JSON-Profil erstellen
    json_path = os.path.join(script_dir, "REAPER_D100H_Profile.json")
    generate_standard_json_profile(json_path)

    # 2. Markdown Dokumentation erstellen
    md_path = os.path.join(script_dir, "ULANZI_STUDIO_SETUP.md")
    generate_markdown_setup_guide(md_path)

    # 3. Falls Template vorhanden, maßgeschneidertes Profil erstellen
    process_template_if_present(script_dir)

    print("=" * 70)
    print("[FERTIG] Ulanzi Studio Profile und Referenzen bereit!")
    print("=" * 70)


if __name__ == "__main__":
    main()
