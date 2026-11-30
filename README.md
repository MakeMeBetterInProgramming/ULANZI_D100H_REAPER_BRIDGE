# Ulanzi D100H OSC Bridge für Cockos REAPER

[![ReaPack Repository](https://img.shields.io/badge/ReaPack-Lokales_Repository-brightgreen.svg)](https://reapack.com)
[![Offline: 100%](https://img.shields.io/badge/Betrieb-100%25_Lokal_%26_Offline-blue.svg)]()
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform: Windows | macOS](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS-lightgrey.svg)]()

Vollständige, produktionsreife Lösung zur bidirektionalen und verzögerungsfreien Integration des **Ulanzi D100H** Controllers (Endlos-Drehregler mit Push-Funktion + 7 Hardware-Tasten) in die Digital Audio Workstation **Cockos REAPER** über das **OSC-Protokoll (Open Sound Control)**.

> [!NOTE]
> Dieses Projekt ist für einen **100 % lokalen und offlinefähigen Betrieb** konzipiert. Es ist weder ein GitHub-Konto noch eine Internetverbindung für die Installation oder Aktualisierung über ReaPack erforderlich.

---

## Inhaltsverzeichnis
1. [Systemarchitektur](#1-systemarchitektur)
2. [Projektstruktur](#2-projektstruktur)
3. [Schritt 1: Lokales ReaPack-Repository in REAPER einbinden](#3-schritt-1-lokales-reapack-repository-in-reaper-einbinden)
4. [Schritt 2: OSC Control Surface in REAPER aktivieren](#4-schritt-2-osc-control-surface-in-reaper-aktivieren)
5. [Schritt 3: Hotkeys in Ulanzi Studio konfigurieren](#5-schritt-3-hotkeys-in-ulanzi-studio-konfigurieren)
6. [Schritt 4: Python OSC-Bridge starten](#6-schritt-4-python-osc-bridge-starten)
7. [Bedienung des ReaImGui Managers (`FK_UlanziD100H_OSC_Manager.lua`)](#7-bedienung-des-reaimgui-managers)
8. [Lokaler Aktualisierungs-Workflow (`build_local_index.py`)](#8-lokaler-aktualisierungs-workflow-build_local_indexpy)
9. [Dynamische Drehregler-Beschleunigung (Acceleration Curve)](#9-dynamische-drehregler-beschleunigung)
10. [Fehlerbehebung & FAQ](#10-fehlerbehebung--faq)

---

## 1. Systemarchitektur

Da REAPERs interne Lua-Laufzeitumgebung keine blockierungsfreien UDP-Sockets bereitstellt, ist das System modular in zwei Komponenten aufgeteilt:

```
+------------------------------------+
|        Ulanzi D100H Hardware       |
| (Drehregler + Klick + 7 Tasten)    |
+-----------------+------------------+
                  |
                  | Sendet globale Tastatur-Shortcuts
                  v (Ctrl + Alt + Shift + F13 bis F24)
+------------------------------------+
|  Ulanzi Studio / Windows Tastatur  |
+-----------------+------------------+
                  |
                  | Abfangen via Low-Level Hook (WH_KEYBOARD_LL)
                  | & Unterdrückung von System-Warntönen
                  v
+------------------------------------+
|  Python HID-zu-OSC Bridge          |
|  - Fokus-Prüfung (nur aktiv bei    |
|    fokussiertem REAPER-Fenster)    |
|  - Dynamische Δt-Beschleunigung    |
|  - UDP-Client (127.0.0.1:8000)     |
+-----------------+------------------+
                  |
                  | UDP Open Sound Control (OSC)
                  | (z. B. /ulanzi/dial/step, /scrub, /action/@)
                  v
+------------------------------------+
|  REAPER Native OSC Control Surface |
|  (Interpretiert via                |
|   OSC/UlanziD100H.ReaperOSC)       |
+-----------------+------------------+
                  |
                  | Direkte interne Steuerung
                  v
+------------------------------------+
|  Cockos REAPER DAW Engine          |
|  - Timeline Scrubbing / Jog        |
|  - Horizontaler / Vertikaler Zoom  |
|  - Track-Volume & Pan              |
|  - Beliebige Native- & SWS-Actions |
+-----------------+------------------+
                  |
                  | ReaImGui Konfigurations-GUI
                  v
+------------------------------------+
| FK_UlanziD100H_OSC_Manager.lua     |
| (Verwaltung & Pattern-Generator)   |
+------------------------------------+
```

---

## 2. Projektstruktur

```
UlanziD100H_OSC_Bridge/
├── reapack/
│   ├── index.xml                   # Lokale ReaPack Paket-Indexdatei (file:/// URIs)
│   ├── build_local_index.py        # Python-Skript zur lokalen Neugenerierung von index.xml
│   ├── README.md                   # Paket-Dokumentation für ReaPack
│   ├── Scripts/
│   │   ├── FK_UlanziD100H_OSC_Manager.lua          # ReaImGui GUI Dashboard & Profil-Generator
│   │   ├── FK_UlanziD100H_Bridge_AutoLifecycle.lua # Automatischer Hintergrund-Start & -Stopp mit REAPER
│   │   └── FK_UlanziD100H_ConfigSync.lua           # reaper.ini Single Source of Truth & Action-Binding Synchronisation
│   └── OSC/
│       └── UlanziD100H.ReaperOSC   # REAPER OSC-Musterdefinitionsdatei
├── bridge/
│   ├── bridge.py                   # Schlanke Python-Hintergrundbridge (Fokus & Beschleunigung)
│   ├── config.json                 # JSON-Konfiguration (Netzwerk, Mappings, Schwellenwerte)
│   ├── requirements.txt            # Python-Abhängigkeiten (python-osc, pynput)
│   ├── start_bridge_windows.bat    # Windows-Starter mit Konsolenfenster
│   ├── start_bridge_windows_hidden.vbs # Windows-Starter ohne Konsolenfenster (im Hintergrund)
│   ├── start_bridge_windows.ps1    # PowerShell Starter (inkl. -Background, -Stop, -Test)
│   └── start_bridge_macos.command  # macOS Terminal-Starter
├── ulanzi_profile/
│   ├── generate_ulanzi_profile.py  # Generator für Ulanzi-Studio-Profile & Markdown-Setup
│   ├── REAPER_D100H_Profile.json   # Universell strukturiertes Ulanzi-Profil (26 Eingänge)
│   └── ULANZI_STUDIO_SETUP.md      # Schritt-für-Schritt Referenztabelle für Ulanzi Studio
├── tests/
│   └── verify_project.py           # Validierungssuite für XML, JSON, Python & Lua
├── index.xml                       # Root Mirror für direkte ReaPack-Einbindung
└── README.md                       # Vollständige Projektdokumentation
```

---

## 3. Schritt 1: Lokales ReaPack-Repository in REAPER einbinden

Das Repository wird direkt von deiner lokalen Festplatte in REAPER eingebunden:

1. Öffne in REAPER das Menü **Extensions > ReaPack > Manage repositories...**.
2. Klicke unten auf **Import/export > Import repositories...**.
3. Gib den lokalen Dateipfad oder die `file://`-URL zu deiner `reapack/index.xml` ein:
   ```text
   file:///F:/MAKER/ANTIGRAVITY/ULANZI_DH100_REAPER/reapack/index.xml
   ```
   *(Alternativ kannst du auch den Button **Browse...** anklicken und direkt die Datei `reapack/index.xml` auf deiner Festplatte auswählen).*
4. Bestätige mit **OK**. Das Repository erscheint nun als `Ulanzi D100H OSC Bridge (Local)` in deiner Repository-Liste.
5. Öffne nun **Extensions > ReaPack > Browse packages**:
   - Tippe `Ulanzi` in das Suchfeld.
   - Klicke mit der rechten Maustaste auf `FK_UlanziD100H_OSC_Manager.lua` und wähle **Install**.
   - Klicke unten rechts auf **Apply**.

---

## 4. Schritt 2: OSC Control Surface in REAPER aktivieren

1. Öffne REAPER und navigiere zu **Options > Preferences** (Tastenkürzel `Ctrl+P` bzw. `Cmd+,`).
2. Scrolle in der linken Liste nach unten zu **Control/OSC/web**.
3. Klicke auf **Add**:
   - **Control surface mode:** `OSC (Open Sound Control)`
   - **Device name:** `Ulanzi D100H`
   - **Pattern config:** Wähle `UlanziD100H` aus dem Dropdown-Menü.
     *(Sollte der Eintrag noch nicht gelistet sein, führe einmalig das Skript `FK_UlanziD100H_OSC_Manager.lua` aus und klicke auf "UlanziD100H.ReaperOSC jetzt generieren").*
   - **Mode:** `Device receives on port: 9000` / `Device sends to port: 8000`
   - **Local listen port:** `8000` (oder dein gewünschter Port, z. B. `8001`)
   - **Local IP:** `127.0.0.1` (oder leer lassen)
   - **Allow binding messages to REAPER actions and FX learn:** **AKTIVIEREN (WICHTIG!)**
4. Klicke auf **OK** und übernimm die Einstellungen mit **Apply**.

> [!IMPORTANT]
> **Warum ist "Allow binding messages to REAPER actions and FX learn" zwingend nötig?**  
> Ohne diese aktivierte Checkbox blockiert REAPER alle dynamischen OSC-Action-Befehle (`/action/<ID>`) sowie SWS-Befehle und erlaubt kein MIDI/OSC Learn. Es würden dann nur grundlegende Mixer-Transportbefehle (Play/Stop) verarbeitet. Der OSC Manager warnt dich ab Version 1.3.0 automatisch über ein auffälliges Banner, falls diese Option vergessen wurde.

---

## 5. Schritt 3: Hotkeys in Ulanzi Studio konfigurieren (26 Eingänge)

Ab Version **1.1.0** unterstützt das System die **3-fach-Belegung** der 7 Hardware-Tasten (Single Press, Double Press, Triple Press) sowie die 5 Drehregler-Aktionen (**26 Aktionen insgesamt**):

### A. Drehregler / Rotary Dial (5 Aktionen)
| Hardware-Eingang | Empfohlener Typ | Tastatur-Shortcut | Standard-Funktion in REAPER |
| :--- | :--- | :--- | :--- |
| **Dial Left (Drehen links)** | Hotkey | `Ctrl + Alt + Shift + F13` | Timeline Scrub zurück / Zoom out |
| **Dial Right (Drehen rechts)** | Hotkey | `Ctrl + Alt + Shift + F14` | Timeline Scrub vor / Zoom in |
| **Dial Press (Klick)** | Hotkey | `Ctrl + Alt + Shift + F15` | Auswahl aufheben (Unselect All) |
| **Dial Press + Rotate Left** | Hotkey | `Ctrl + Alt + Shift + F16` | Horizontal Zoom out (`/zoom/x`) |
| **Dial Press + Rotate Right** | Hotkey | `Ctrl + Alt + Shift + F17` | Horizontal Zoom in (`/zoom/x`) |

### B. Hardware-Tasten 1–7: Single Press / 1x Klick (7 Aktionen)
| Taste | Trigger-Typ in Ulanzi Studio | Tastatur-Shortcut | Standard-Aktion in REAPER |
| :--- | :--- | :--- | :--- |
| **Taste 1** | `Single Click` | `Ctrl + Alt + Shift + F18` | Transport: Play (`1007`) |
| **Taste 2** | `Single Click` | `Ctrl + Alt + Shift + F19` | Transport: Stop (`1016`) |
| **Taste 3** | `Single Click` | `Ctrl + Alt + Shift + F20` | Transport: Record (`1013`) |
| **Taste 4** | `Single Click` | `Ctrl + Alt + Shift + F21` | Options: Toggle Metronome (`40364`) |
| **Taste 5** | `Single Click` | `Ctrl + Alt + Shift + F22` | Item: Split at edit cursor (`40757`) |
| **Taste 6** | `Single Click` | `Ctrl + Alt + Shift + F23` | Edit: Undo (`40029`) |
| **Taste 7** | `Single Click` | `Ctrl + Alt + Shift + F24` | Edit: Redo (`40030`) |

### C. Hardware-Tasten 1–7: Double Press / 2x Klick (7 Aktionen)
| Taste | Trigger-Typ in Ulanzi Studio | Tastatur-Shortcut | Standard-Aktion in REAPER |
| :--- | :--- | :--- | :--- |
| **Taste 1** | `Double Click` | `Ctrl + Shift + Win + F13` | Transport: Zum Projektanfang (`40042`) |
| **Taste 2** | `Double Click` | `Ctrl + Shift + Win + F14` | Transport: Zum Projektende (`40043`) |
| **Taste 3** | `Double Click` | `Ctrl + Shift + Win + F15` | Options: Toggle repeat / loop (`1068`) |
| **Taste 4** | `Double Click` | `Ctrl + Shift + Win + F16` | Markers: Insert marker (`40157`) |
| **Taste 5** | `Double Click` | `Ctrl + Shift + Win + F17` | Item: Set item start to cursor (`40612`) |
| **Taste 6** | `Double Click` | `Ctrl + Shift + Win + F18` | Track: Go to previous track (`40286`) |
| **Taste 7** | `Double Click` | `Ctrl + Shift + Win + F19` | Track: Go to next track (`40285`) |

### D. Hardware-Tasten 1–7: Triple Press / 3x Klick (7 Aktionen)
| Taste | Trigger-Typ in Ulanzi Studio | Tastatur-Shortcut | Standard-Aktion in REAPER |
| :--- | :--- | :--- | :--- |
| **Taste 1** | `Triple Click` | `Alt + Shift + Win + F13` | Track: Toggle mute selected track (`6`) |
| **Taste 2** | `Triple Click` | `Alt + Shift + Win + F14` | Track: Toggle solo selected track (`7`) |
| **Taste 3** | `Triple Click` | `Alt + Shift + Win + F15` | Track: Toggle record arm (`9`) |
| **Taste 4** | `Triple Click` | `Alt + Shift + Win + F16` | Track: View FX chain (`40293`) |
| **Taste 5** | `Triple Click` | `Alt + Shift + Win + F17` | Item: Remove items (`40006`) |
| **Taste 6** | `Triple Click` | `Alt + Shift + Win + F18` | View: Zoom out horizontal (`1011`) |
| **Taste 7** | `Triple Click` | `Alt + Shift + Win + F19` | View: Zoom in horizontal (`1012`) |

> [!TIP]
> **Automatischer Ulanzi-Studio Profil-Generator:**  
> Im Ordner `ulanzi_profile/` befindet sich das Skript `generate_ulanzi_profile.py`. Es erzeugt automatisch die Datei `REAPER_D100H_Profile.json` sowie `ULANZI_STUDIO_SETUP.md`. Falls du eine aus Ulanzi Studio exportierte Vorlagendatei (`template.json` o. ä.) in diesen Ordner legst, klont das Skript deren Containerstruktur automatisch!

---

## 6. Schritt 4: Python OSC-Bridge starten

Die Bridge vermittelt zwischen den Tastaturereignissen und REAPERs OSC-Schnittstelle.

### Vorbereitung (Einmalig)
Stelle sicher, dass **Python 3.8+** auf deinem System installiert ist.
```bash
cd bridge
pip install -r requirements.txt
```

### Start-Optionen

#### ★ EMPFOHLEN: Vollautomatischer Start & Stopp mit REAPER (v1.3.0)
Ab v1.3.0 arbeitet das System mit `reaper.ini` als Single Source of Truth und synchronisiert den konfigurierten OSC-Listenport vollautomatisch:
1. Öffne in REAPER das Skript `FK_UlanziD100H_OSC_Manager.lua`.
2. Das System liest REAPERs Konfiguration (`reaper.ini`) sofort automatisch aus und prüft, ob das OSC-Gerät `UlanziD100H` sowie das Action-Binding aktiv sind.
3. Wechsle bei Bedarf in den Tab **OSC & Bridge-Status**, um Diagnose-Details einzusehen oder die Einstellungen mit einem Klick neu abzugleichen.
4. Setze das Häkchen bei **"Bridge automatisch mit REAPER starten (__startup.lua)"**.

**Was passiert im Hintergrund?**
- REAPER bindet das leichtgewichtige Hintergrundskript `FK_UlanziD100H_Bridge_AutoLifecycle.lua` in `<ResourcePath>/Scripts/__startup.lua` ein.
- Beim Starten von REAPER ermittelt das Skript über `FK_UlanziD100H_ConfigSync.lua` den autoritativen Listen-Port direkt aus `reaper.ini`.
- Die Bridge wird lautlos und fensterlos direkt über `reaper.ExecProcess("<PYTHONW_PATH>" "<BRIDGE_SCRIPT>" --port <PORT> --auto-exit-with-reaper, -2)` ohne `cmd.exe`-Umweg im Hintergrund gestartet; `bridge.py` löst `config.json` und `bridge.pid` über `BASE_DIR` stets unabhängig vom Arbeitsverzeichnis auf.
- Ein Lockfile (`bridge.pid`) verhindert versehentliche Doppelstarts.
- Der Win32 Low-Level Keyboard Hook arbeitet mit vollständigen 64-Bit Pointer-Typen und unterdrückt Warntöne zuverlässig.
- Die intelligente Fokus-Erkennung identifiziert REAPER zuverlässig auch dann, wenn ReaImGui-Dialoge, Effekt-Fenster oder Unterfenster den Fokus besitzen.
- Beim Beenden von REAPER ruft `reaper.atexit` sofort den sauberen Termination-Befehl für die Bridge auf.
- Ein integrierter Watchdog-Thread in `bridge.py` (`--auto-exit-with-reaper`) überwacht zusätzlich den REAPER-Prozess und beendet die Bridge auch bei einem unerwarteten Absturz von REAPER zuverlässig.

---

### Manuelle Start-Optionen (Fallback & Debugging)

#### A. Direkt aus dem OSC Manager
Im Tab **OSC & Bridge-Status** stehen Buttons für **"Bridge jetzt starten (Hintergrund)"** und **"Bridge jetzt beenden"** inklusive Live-Status- und PID-Anzeige bereit.

#### B. Konsolen-Modus unter Windows (zum Testen & Einrichten)
Doppelklicke auf:
```text
bridge/start_bridge_windows.bat
```

#### B. Hintergrund-Modus (lautlos & ohne Fenster für den Alltag)
Doppelklicke auf:
```text
bridge/start_bridge_windows_hidden.vbs
```
*Die Bridge startet unsichtbar im Hintergrund (`pythonw.exe`). Um sie automatisch bei jedem Systemstart zu laden, lege eine Verknüpfung zu dieser `.vbs`-Datei in deinen Windows Autostart-Ordner (`Win+R` > `shell:startup`).*

#### C. PowerShell Steuerung
```powershell
# Interaktiv starten
.\start_bridge_windows.ps1

# Lautlos im Hintergrund starten
.\start_bridge_windows.ps1 -Background

# Laufende Bridge beenden
.\start_bridge_windows.ps1 -Stop

# Diagnose-Modus (ignoriert Fokus, loggt alle Befehle)
.\start_bridge_windows.ps1 -Test -VerboseOutput
```

### Starten unter macOS
```bash
chmod +x bridge/start_bridge_macos.command
./bridge/start_bridge_macos.command
```

---

## 7. Bedienung des ReaImGui Managers

Öffne in REAPER die Action List (`?` drücken) und starte:
```text
Script: FK_UlanziD100H_OSC_Manager.lua
```

### Funktionen der Benutzeroberfläche (v1.5 pre-stable):
1. **4 Ergonomische Workflow-Presets & Links-/Rechtshänder-Modus:**
   - **Taststeg-Anker auf Taste 4:** Taste 4 (mittig über dem Drehregler mit fühlbarem Steg) trägt in jedem Profil die primäre Hauptaktion als blinder Orientierungspunkt.
   - `1 - Tracking & Aufnahme` (Play/Stop auf Taste 4, Record/Arm/Marker auf Zeigefinger Tasten 5–7, Dial = Scrub + Shift Zoom X)
   - `2 - Schnitt & Arrangement (Editing)` (Split/Heal/Dynamic Split auf Taste 4, Undo/Trim/Fade auf Tasten 5–7, Dial = Feines Scrubbing + Shift Zoom X)
   - `3 - Mixing & Automation` (Solo/Unsolo auf Taste 4, Mute/Automation/Next Track auf Tasten 5–7, Dial = Track Volume + Shift Track Pan)
   - `4 - Navigation, Marker & Zoom` (Play/Stop/Pause auf Taste 4, Marker/Zoom auf Tasten 5–7, Dial = Horizontal Scroll `SCROLL_X` + Shift Zoom X)
   - **Linkshänder-Modus:** Per Checkbox lassen sich Tasten `1–3 ↔ 5–7` spiegelbildlich tauschen (`1↔7`, `2↔6`, `3↔5`; Taste 4 bleibt unverändert). Der Modus wird persistent in REAPER gespeichert und sofort per Live-Hot-Reload an die laufende Python-Bridge übertragen.
   - **Reset auf Standard-Presets:** Setzt die aktuelle Belegung bei Bedarf mit einem Klick auf die v1.4.0-Standardbelegung zurück.
2. **Drehregler-Modus anpassen:**
   - Wähle für normale Drehung und Drehung mit gedrücktem Regler aus: *Timeline Scrubbing*, *Zoom X*, *Zoom Y*, *Track Volume*, *Track Pan*, *Horizontal Scroll (`SCROLL_X`)* oder *Custom Action IDs*.
3. **Hardware-Tasten zuweisen:**
   - Trage beliebige REAPER Action-IDs (Standard-Zahlen wie `40757` oder SWS-Strings wie `_SWS_ABOUT`) ein.
   - Der Manager zeigt sofort den echten Aktionsnamen aus REAPER an.
   - Teste Aktionen direkt mit dem `>`-Button.
4. **1-Klick-Patterngenerator:**
   - Klicke im Tab *OSC & Bridge-Status* auf **"UlanziD100H.ReaperOSC jetzt generieren / aktualisieren"**. Die Datei wird direkt in REAPERs `OSC/`-Ordner geschrieben.
5. **Ulanzi Studio Export:**
   - Klicke auf **"Ulanzi Studio Tabelle exportieren"**, um alle Mappings als Texttabelle für Ulanzi Studio in die Zwischenablage zu kopieren.

---

## 8. Lokaler Aktualisierungs-Workflow (`build_local_index.py`)

Wenn du das Skript `FK_UlanziD100H_OSC_Manager.lua` oder die `.ReaperOSC`-Datei anpasst, kannst du das lokale ReaPack-Repository in zwei Schritten aktualisieren:

### 1. Index lokal neu generieren
Führe das mitgelieferte Python-Skript aus:
```bash
python reapack/build_local_index.py
```
*Das Skript liest die Metadaten-Header (`@version`, `@description`, `@changelog`) aus und aktualisiert die lokale `reapack/index.xml` mit aktuellem Zeitstempel und relativen Pfaden.*

### 2. In REAPER synchronisieren
Klicke in REAPER auf:
```text
Extensions > ReaPack > Synchronize packages
```
ReaPack liest die aktualisierte `index.xml` sofort ein und aktualisiert die installierten Skripte – **vollständig offline und ohne Git/GitHub**.

---

## 9. Dynamische Drehregler-Beschleunigung

Die Bridge misst das Zeitintervall ($\Delta t$) zwischen zwei Drehimpulsen:

$$\Delta t = t_{\text{aktuell}} - t_{\text{vorherig}}$$

In `bridge/config.json` können die Schwellenwerte angepasst werden:
```json
"acceleration": {
  "enabled": true,
  "fast_threshold_ms": 45,
  "medium_threshold_ms": 110,
  "fast_multiplier": 5.0,
  "medium_multiplier": 2.5,
  "slow_multiplier": 1.0
}
```

- **Langsam ($\Delta t > 110\,\text{ms}$):** Faktor `1.0x` (framegenaues Positionieren des Cursors).
- **Mittel ($45\,\text{ms} < \Delta t \le 110\,\text{ms}$):** Faktor `2.5x` (zügiges Navigieren über Takte hinweg).
- **Schnell ($\Delta t \le 45\,\text{ms}$):** Faktor `5.0x` (schnelles Scrubbing über das gesamte Projekt).

---

## 10. Fehlerbehebung & FAQ

### REAPER meldet "ReaImGui ist nicht installiert"
Installiere ReaImGui über ReaPack: **Extensions > ReaPack > Browse packages** > Suche nach `ReaImGui` > Rechtsklick > **Install** > **Apply**.

### Keine Reaktion in REAPER
1. Prüfe, ob die Bridge läuft (`python bridge/bridge.py -t -v` im Konsolenfenster starten und am Regler drehen).
2. Vergewissere dich, dass in REAPER unter *Preferences > Control/OSC/web* der **Local listen port** auf `8000` steht.
3. Prüfe, ob REAPER das aktive Vordergrundfenster ist (die Fokus-Erkennung blockiert Befehle, wenn andere Anwendungen aktiv sind).

### Windows erzeugt einen Signalton beim Tastendruck
Stelle sicher, dass in `bridge/config.json` gesetzt ist:
```json
"suppress_hotkeys": true,
"use_native_windows_hook": true
```
Der native Windows-Hook (`WH_KEYBOARD_LL`) fängt die Hotkeys auf Systemebene ab und blockiert sie für Windows.

---

## Lizenz
MIT License — Copyright (c) 2026 Frank Kuempel.
100 % lokale und freie Nutzung für private und kommerzielle Audio-Produktion.
