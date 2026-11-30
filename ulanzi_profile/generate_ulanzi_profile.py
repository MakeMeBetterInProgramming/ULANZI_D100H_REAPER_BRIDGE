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
import io
import uuid
import zipfile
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
        "## 5. Einrichtung in Ulanzi Studio",
        "",
        "### Methode A: Direkter 1-Klick Profil-Import (Empfohlen)",
        "Im Ordner `ulanzi_profile/` liegt die fertig vorkonfigurierte Profildatei `REAPER_D100H_Profil.ulanziDeckProfile` bereit:",
        "1. Öffne **Ulanzi Studio** auf deinem PC.",
        "2. Wähle dein **D100H (Dial)** Gerät aus.",
        "3. Klicke im Profilmenü oben auf **Profil importieren** (oder ziehe die Datei per Drag & Drop in das Fenster).",
        "4. Wähle die Datei `ulanzi_profile/REAPER_D100H_Profil.ulanziDeckProfile` aus.",
        "5. Fertig! Alle 26 Aktionen (Dial + 7 Tasten mit Single, Double und Triple Click) sind sofort einsatzbereit.",
        "",
        "### Methode B: Manuelle Konfiguration nach Referenztabelle",
        "Falls du die Tasten manuell in einem bestehenden Profil zuweisen möchtest:",
        "1. Öffne **Ulanzi Studio** und wähle dein **D100H** Gerät.",
        "2. Wähle für die Tasten 1 bis 7 das Plugin **Aktionsauslöser > Aktionskombination** (`com.ulanzi.ulanzideck.keylogic.combo`).",
        "3. Klicke auf die jeweilige Klick-Ebene (**Single Click**, **Double Click** oder **Triple Click / Long Press**).",
        "4. Weise als Unteraktion **System > Tastenkombination** zu und trage die Hotkeys aus den obigen Tabellen ein.",
        "5. Für den Drehregler (Encoder) trage die 5 Shortcuts aus Abschnitt 1 direkt in die Regler-Gesten ein.",
        "6. Speichere das Profil ab.",
        ""
    ])

    with open(output_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    print(f"[OK] Einrichtungsanleitung erfolgreich erstellt: {output_path}")


def process_ulanzi_deck_profile(t_file: str, out_file: str):
    """
    Entpackt ein .ulanziDeckProfile (bestehend aus #Version: 2\\n + ZIP-Archiv),
    injiziert die 26 Aktionen (Dial + 7 Tasten mit Single/Double/Triple Press)
    und packt es als importierbares Profil neu.
    """
    with open(t_file, "rb") as f:
        raw_data = f.read()

    pk_idx = raw_data.find(b"PK")
    if pk_idx == -1:
        raise ValueError("Keine ZIP-Signatur ('PK') in der Vorlage gefunden.")

    header = raw_data[:pk_idx]
    in_zip = zipfile.ZipFile(io.BytesIO(raw_data[pk_idx:]))
    out_buf = io.BytesIO()
    out_zip = zipfile.ZipFile(out_buf, "w", zipfile.ZIP_DEFLATED)

    # 7 Tasten-Koordinaten im D100H Keypad
    # 2_1: Button 1, 0_1: Button 2, 0_0: Button 3, 1_0: Button 4, 1_1: Button 5, 2_0: Button 6, 2_2: Button 7
    button_coords = ["2_1", "0_1", "0_0", "1_0", "1_1", "2_0", "2_2"]

    single_labels = {
        1: "1: Play",
        2: "2: Stop",
        3: "3: Record",
        4: "4: Metronome",
        5: "5: Split",
        6: "6: Undo",
        7: "7: Redo"
    }
    double_labels = {
        1: "1: Start",
        2: "2: End",
        3: "3: Loop",
        4: "4: Marker",
        5: "5: ItemStart",
        6: "6: PrevTrack",
        7: "7: NextTrack"
    }
    triple_labels = {
        1: "1: Mute",
        2: "2: Solo",
        3: "3: RecArm",
        4: "4: FXChain",
        5: "5: RemoveItem",
        6: "6: ZoomOut",
        7: "7: ZoomIn"
    }

    for item in in_zip.infolist():
        content_bytes = in_zip.read(item.filename)

        if item.filename.endswith("manifest.json") and "Profiles" in item.filename:
            # Page Manifest: Controller & Tasten befüllen
            page_data = json.loads(content_bytes.decode("utf-8"))
            controllers = page_data.get("Controllers", [])

            for ctrl in controllers:
                ctrl_type = ctrl.get("Type")

                if ctrl_type == "Encoder":
                    # Drehregler (5 Aktionen)
                    ctrl["Actions"]["0_2"] = {
                        "Action": "com.ulanzi.ulanzideck.system.hotkey",
                        "ActionID": str(uuid.uuid4()),
                        "ActionParam": {
                            "knob_rotate_left": {"Hotkey": "Strg+Umschalt+Alt+F13"},
                            "knob_rotate_right": {"Hotkey": "Strg+Umschalt+Alt+F14"},
                            "knob_press": {"Hotkey": "Strg+Umschalt+Alt+F15"},
                            "knob_hold_left": {"Hotkey": "Strg+Umschalt+Alt+F16"},
                            "knob_hold_right": {"Hotkey": "Strg+Umschalt+Alt+F17"}
                        },
                        "LinkedTitle": True,
                        "Name": "Tastenkombination",
                        "Plugin": {
                            "Name": "System",
                            "UUID": "com.ulanzi.deck.system",
                            "Version": "1.0"
                        },
                        "ViewParam": [
                            {
                                "IconRel": "",
                                "Text": "REAPER Scrub"
                            }
                        ]
                    }

                elif ctrl_type == "Keypad":
                    # 7 Tasten mit je 3 Aktionen (Single, Double, Triple Click)
                    keypad_actions = ctrl.setdefault("Actions", {})

                    for btn_idx, coord in enumerate(button_coords, start=1):
                        sub_actions = [
                            # 0: Single Click
                            {
                                "Action": "com.ulanzi.ulanzideck.system.hotkey",
                                "ActionID": str(uuid.uuid4()),
                                "ActionParam": {
                                    "Hotkey": f"Strg+Umschalt+Alt+F{17 + btn_idx}"
                                },
                                "LinkedTitle": True,
                                "Name": "Tastenkombination",
                                "Plugin": {
                                    "Name": "System",
                                    "UUID": "com.ulanzi.deck.system",
                                    "Version": "1.0"
                                },
                                "ViewParam": [
                                    {
                                        "Icon": "Images/btn_hotkey.png",
                                        "IconRel": "",
                                        "Text": single_labels[btn_idx]
                                    }
                                ]
                            },
                            # 1: Double Click
                            {
                                "Action": "com.ulanzi.ulanzideck.system.hotkey",
                                "ActionID": str(uuid.uuid4()),
                                "ActionParam": {
                                    "Hotkey": f"Strg+Umschalt+Win+F{12 + btn_idx}"
                                },
                                "LinkedTitle": True,
                                "Name": "Tastenkombination",
                                "Plugin": {
                                    "Name": "System",
                                    "UUID": "com.ulanzi.deck.system",
                                    "Version": "1.0"
                                },
                                "ViewParam": [
                                    {
                                        "Icon": "Images/btn_hotkey.png",
                                        "IconRel": "",
                                        "Text": double_labels[btn_idx]
                                    }
                                ]
                            },
                            # 2: Triple Click / Long Press
                            {
                                "Action": "com.ulanzi.ulanzideck.system.hotkey",
                                "ActionID": str(uuid.uuid4()),
                                "ActionParam": {
                                    "Hotkey": f"Alt+Umschalt+Win+F{12 + btn_idx}"
                                },
                                "LinkedTitle": True,
                                "Name": "Tastenkombination",
                                "Plugin": {
                                    "Name": "System",
                                    "UUID": "com.ulanzi.deck.system",
                                    "Version": "1.0"
                                },
                                "ViewParam": [
                                    {
                                        "Icon": "Images/btn_hotkey.png",
                                        "IconRel": "",
                                        "Text": triple_labels[btn_idx]
                                    }
                                ]
                            }
                        ]

                        keypad_actions[coord] = {
                            "Action": "com.ulanzi.ulanzideck.keylogic.combo",
                            "ActionID": str(uuid.uuid4()),
                            "ActionParam": {
                                "Actions": sub_actions
                            },
                            "LinkedTitle": True,
                            "Name": "Aktionskombination",
                            "Plugin": {
                                "Name": "Aktionsauslöser",
                                "UUID": "com.ulanzi.deck.keylogic",
                                "Version": "1.0"
                            },
                            "ViewParam": [
                                {
                                    "IconRel": ""
                                }
                            ]
                        }

            content_bytes = json.dumps(page_data, indent=2, ensure_ascii=False).encode("utf-8")

        elif item.filename.endswith("manifest.json") and "Profiles" not in item.filename:
            # Root Profile Manifest
            root_data = json.loads(content_bytes.decode("utf-8"))
            root_data["Name"] = "REAPER DAW"
            content_bytes = json.dumps(root_data, indent=2, ensure_ascii=False).encode("utf-8")

        out_zip.writestr(item, content_bytes)

    out_zip.close()
    final_output = header + out_buf.getvalue()

    with open(out_file, "wb") as f:
        f.write(final_output)

    print(f"[OK] UlanziDeck-Profil erfolgreich generiert: {out_file} ({len(final_output)} Bytes)")


def process_template_if_present(profile_dir: str):
    """
    Sucht nach template* Dateien im Profilordner und erzeugt ein
    maßgeschneidertes REAPER_D100H_Profil.<ext>.
    Unterstützt sowohl .ulanziDeckProfile Archive als auch Standard-.json Dateien.
    """
    templates = glob.glob(os.path.join(profile_dir, "template*.*"))
    if not templates:
        print("[INFO] Keine template* Datei in ulanzi_profile/ gefunden.")
        print("       Es wurden das Standard-JSON-Profil und die Dokumentation erzeugt.")
        return

    for t_file in templates:
        # Nicht die Zieldatei selbst matchen
        if "REAPER_D100H_Profil" in os.path.basename(t_file):
            continue

        ext = os.path.splitext(t_file)[1]
        out_file = os.path.join(profile_dir, f"REAPER_D100H_Profil{ext}")
        print(f"[TEMPLATE] Gefunden: {t_file} -> Erzeuge {out_file}...")

        if ext.lower() == ".ulanzideckprofile":
            try:
                process_ulanzi_deck_profile(t_file, out_file)
            except Exception as e:
                print(f"[WARNUNG] Konnte .ulanziDeckProfile {t_file} nicht verarbeiten: {e}")
        else:
            try:
                with open(t_file, "r", encoding="utf-8") as f:
                    template_data = json.load(f)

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
