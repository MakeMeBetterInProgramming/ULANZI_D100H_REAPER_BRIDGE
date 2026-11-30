# Ulanzi D100H OSC Bridge für Cockos REAPER

[![ReaPack Repository](https://img.shields.io/badge/ReaPack-Repository-brightgreen.svg)](https://reapack.com)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform: Windows | macOS](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS-lightgrey.svg)]()

Vollständige, produktionsreife Lösung zur bidirektionalen und verzögerungsfreien Integration des **Ulanzi D100H** Controllers (Endlos-Drehregler mit Push-Funktion + 7 Hardware-Tasten) in die Digital Audio Workstation **Cockos REAPER** über das **OSC-Protokoll (Open Sound Control)**.

---

## Inhaltsverzeichnis
1. [Systemarchitektur](#1-systemarchitektur)
2. [Projektstruktur](#2-projektstruktur)
3. [Schritt 1: REAPER-Paket über ReaPack installieren](#3-schritt-1-reaper-paket-über-reapack-installieren)
4. [Schritt 2: OSC Control Surface in REAPER aktivieren](#4-schritt-2-osc-control-surface-in-reaper-aktivieren)
5. [Schritt 3: Hotkeys in Ulanzi Studio konfigurieren](#5-schritt-3-hotkeys-in-ulanzi-studio-konfigurieren)
6. [Schritt 4: Python OSC-Bridge starten](#6-schritt-4-python-osc-bridge-starten)
7. [Bedienung des ReaImGui Managers (`FK_UlanziD100H_OSC_Manager.lua`)](#7-bedienung-des-reaimgui-managers)
8. [Dynamische Drehregler-Beschleunigung (Acceleration Curve)](#8-dynamische-drehregler-beschleunigung)
9. [Fehlerbehebung & FAQ](#9-fehlerbehebung--faq)

---

## 1. Systemarchitektur

Da REAPERs interne Lua-Laufzeitumgebung keine blockierungsfreien UDP-Sockets bereitstellt, ist das System modular und hocheffizient in zwei Komponenten aufgeteilt:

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
+------------------------------------+
```

---

## 2. Projektstruktur

```
UlanziD100H_OSC_Bridge/
├── .github/
│   └── workflows/
│       └── reapack-index.yml       # Automatischer GitHub Actions Workflow für ReaPack
├── reapack/
│   ├── index.xml                   # Valide ReaPack Paket-Indexdatei
│   ├── README.md                   # Paket-Dokumentation für ReaPack
│   ├── Scripts/
│   │   └── FK_UlanziD100H_OSC_Manager.lua  # ReaImGui GUI Dashboard & Profil-Generator
│   └── OSC/
│       └── UlanziD100H.ReaperOSC   # REAPER OSC-Musterdefinitionsdatei
├── bridge/
│   ├── bridge.py                   # Schlanke Python-Hintergrundbridge (Fokus & Beschleunigung)
│   ├── config.json                 # JSON-Konfiguration (Netzwerk, Tasten, Schwellenwerte)
│   ├── requirements.txt            # Python-Abhängigkeiten (python-osc, pynput)
│   ├── start_bridge_windows.bat    # Windows-Starter mit Konsolenfenster
│   ├── start_bridge_windows_hidden.vbs # Windows-Starter ohne Konsolenfenster (im Hintergrund)
│   ├── start_bridge_windows.ps1    # PowerShell Starter (inkl. -Background, -Stop, -Test)
│   └── start_bridge_macos.command  # macOS Terminal-Starter
├── .reapack-index.conf             # Konfiguration für reapack-index
├── index.xml                       # Root Mirror für direkte ReaPack-Einbindung
└── README.md                       # Vollständige Dokumentation
```

---

## 3. Schritt 1: REAPER-Paket über ReaPack installieren

Das REAPER-Paket kann sowohl über GitHub als auch direkt offline aus einem lokalen Verzeichnis installiert werden.

### Option A: Online über GitHub Repository (Empfohlen)
1. Öffne in REAPER das Menü **Extensions > ReaPack > Import repositories...**.
2. Füge die URL deiner `index.xml` ein:
   ```text
   https://raw.githubusercontent.com/<DeinBenutzername>/UlanziD100H_OSC_Bridge/main/reapack/index.xml
   ```
3. Bestätige mit **OK**.
4. Gehe auf **Extensions > ReaPack > Browse packages**, suche nach `Ulanzi D100H`, klicke mit der rechten Maustaste darauf und wähle **Install**.
5. Klicke unten rechts auf **Apply**.

### Option B: Lokale Offline-Einbindung
1. Öffne in REAPER **Extensions > ReaPack > Import repositories...**.
2. Wähle **Browse...** und navigiere zur Datei `reapack/index.xml` in diesem Projektordner.
3. Bestätige mit **OK** und installiere das Paket über den Paket-Browser.

---

## 4. Schritt 2: OSC Control Surface in REAPER aktivieren

1. Öffne REAPER und navigiere zu **Options > Preferences** (Tastenkürzel `Ctrl+P` / `Cmd+,`).
2. Scrolle in der linken Liste nach unten zu **Control/OSC/web**.
3. Klicke auf **Add**:
   - **Control surface mode:** `OSC (Open Sound Control)`
   - **Device name:** `Ulanzi D100H`
   - **Pattern config:** Wähle `UlanziD100H` aus dem Dropdown-Menü.
     *(Sollte die Datei noch nicht gelistet sein, starte vorher das Skript `FK_UlanziD100H_OSC_Manager.lua` und klicke auf "UlanziD100H.ReaperOSC generieren", oder kopiere die Datei manuell in den Ordner `REAPER/OSC/`).*
   - **Mode:** `Device receives on port: 9000` / `Device sends to port: 8000`
   - **Local listen port:** `8000`
   - **Local IP:** `127.0.0.1` (bzw. leer lassen für alle lokalen Interfaces)
4. Klicke auf **OK** und schließe die Einstellungen mit **Apply**.

---

## 5. Schritt 3: Hotkeys in Ulanzi Studio konfigurieren

Öffne die Software **Ulanzi Studio** zur Konfiguration deines Ulanzi D100H und hinterlege für die 12 Hardware-Eingänge folgende Tastatur-Shortcuts:

| Hardware-Eingang | Empfohlener Typ | Tastatur-Shortcut | Standard-Funktion in REAPER |
| :--- | :--- | :--- | :--- |
| **Dial Left (Drehen links)** | Hotkey | `Ctrl + Alt + Shift + F13` | Timeline Scrub zurück / Zoom out |
| **Dial Right (Drehen rechts)** | Hotkey | `Ctrl + Alt + Shift + F14` | Timeline Scrub vor / Zoom in |
| **Dial Press (Klick)** | Hotkey | `Ctrl + Alt + Shift + F15` | Auswahl aufheben (Unselect All) |
| **Dial Press + Rotate Left** | Hotkey | `Ctrl + Alt + Shift + F16` | Horizontal Zoom out (`/zoom/x`) |
| **Dial Press + Rotate Right** | Hotkey | `Ctrl + Alt + Shift + F17` | Horizontal Zoom in (`/zoom/x`) |
| **Button 1** | Hotkey | `Ctrl + Alt + Shift + F18` | Transport: Play (`1007`) |
| **Button 2** | Hotkey | `Ctrl + Alt + Shift + F19` | Transport: Stop (`1016`) |
| **Button 3** | Hotkey | `Ctrl + Alt + Shift + F20` | Transport: Record (`1013`) |
| **Button 4** | Hotkey | `Ctrl + Alt + Shift + F21` | Options: Toggle Metronome (`40364`) |
| **Button 5** | Hotkey | `Ctrl + Alt + Shift + F22` | Item: Split at edit cursor (`40757`) |
| **Button 6** | Hotkey | `Ctrl + Alt + Shift + F23` | Edit: Undo (`40029`) |
| **Button 7** | Hotkey | `Ctrl + Alt + Shift + F24` | Edit: Redo (`40030`) |

> [!TIP]
> Die Hotkeys `F13` bis `F24` liegen außerhalb der normalen Standardtastatur. Sie stören somit keine bestehenden DAW-Tastaturbefehle. In Windows unterdrückt die Bridge diese Tastenkombinationen vollständig, sodass weder störende Warntöne noch ungewollte Eingaben in anderen Programmen entstehen.

---

## 6. Schritt 4: Python OSC-Bridge starten

Die Bridge läuft schlank und ressourcensparend im Hintergrund.

### Vorbereitung (Einmalig)
Stelle sicher, dass **Python 3.8+** auf deinem System installiert ist.
```bash
cd bridge
pip install -r requirements.txt
```

### Starten unter Windows

#### Variante A: Interaktiv mit Konsolenfenster (zum Testen)
Doppelklicke auf:
```text
bridge/start_bridge_windows.bat
```

#### Variante B: Lautlos im Hintergrund ohne Konsolenfenster (Produktivbetrieb)
Doppelklicke auf:
```text
bridge/start_bridge_windows_hidden.vbs
```
*Die Bridge läuft völlig unsichtbar im Hintergrund (`pythonw.exe`). Eventuelle Fehlermeldungen werden in `bridge/bridge.log` geschrieben.*

#### Variante C: Über PowerShell
```powershell
# Interaktiver Start
.\start_bridge_windows.ps1

# Lautlos im Hintergrund
.\start_bridge_windows.ps1 -Background

# Laufende Instanz beenden
.\start_bridge_windows.ps1 -Stop

# Diagnose-Testmodus (ignoriert REAPER-Fokus)
.\start_bridge_windows.ps1 -Test -VerboseOutput
```

### Autostart unter Windows einrichten
Um die Bridge automatisch mit Windows zu starten:
1. Drücke `Win + R`, tippe `shell:startup` ein und drücke Enter.
2. Erstelle eine Verknüpfung zu `start_bridge_windows_hidden.vbs` in diesem Autostart-Ordner.

### Starten unter macOS
Mache das Skript bei Bedarf ausführbar und starte es per Doppelklick:
```bash
chmod +x bridge/start_bridge_macos.command
./bridge/start_bridge_macos.command
```
*(Hinweis: Unter macOS muss dem Terminal bzw. Python in den Systemeinstellungen unter **Datenschutz & Sicherheit > Bedienungshilfen** die Erlaubnis zur Eingabeüberwachung erteilt werden).*

---

## 7. Bedienung des ReaImGui Managers

Starte in REAPER das Skript über die Action List (`?` drücken):
```text
Script: FK_UlanziD100H_OSC_Manager.lua
```

### Benutzeroberfläche & Funktionen
- **Preset-Auswahl:**
  - `Preset 1: Standard Transport & Timeline Scrub` (Scrubbing, Play, Stop, Record, Split, Metronome, Undo, Redo)
  - `Preset 2: Navigation & Zooming` (H-Zoom, V-Zoom, Markers, Loop, Project Bounds)
  - `Preset 3: Mixer & Ausgewählter Track` (Fader Volume, Pan, Mute, Solo, Rec-Arm, FX-Chain)
  - `Preset 4: Audio- & Item-Editing` (Audio-Jog, Trim, Glue, Quantize, Split)
- **Drehregler-Modus:**
  - Wähle für die Drehung zwischen `Timeline Scrubbing`, `Horizontaler Zoom`, `Vertikaler Zoom`, `Lautstärke`, `Panorama` oder `Benutzerdefinierte Actions`.
  - Bei `Benutzerdefinierte Actions` kannst du separate Command-IDs für langsames Drehen und schnelles Drehen hinterlegen!
- **Tasten 1 bis 7 Zuweisung:**
  - Gib direkt die numerische Action-ID (z. B. `40757`) oder die String-ID (z. B. `_SWS_ABOUT`) ein.
  - Der Manager liest automatisch den offiziellen Namen der Aktion aus REAPER aus und zeigt ihn in Echtzeit an.
  - Mit dem `>` Button kann jede Aktion direkt im Manager getestet werden.
- **1-Klick-Patterngenerator:**
  - Erzeugt und installiert die Datei `UlanziD100H.ReaperOSC` direkt in deinem REAPER-Ressourcenverzeichnis unter `OSC/`.
- **1-Klick-Export für Ulanzi Studio:**
  - Generiert eine übersichtliche Tabelle aller benötigten Shortcuts zum Kopieren in die Zwischenablage.

---

## 8. Dynamische Drehregler-Beschleunigung

Der D100H Drehregler besitzt keine Motorisierung, liefert aber bei jeder Raste einen Tastatur-Impuls. Die Bridge misst präzise das Zeitintervall ($\Delta t$) zwischen zwei aufeinanderfolgenden Impulsen:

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

- **Langsame Drehung ($\Delta t > 110\,\text{ms}$):** Multiplikator `1.0x` für framegenaues, feines Positionieren des Cursors oder präzises Einpegeln von Lautstärken.
- **Mittlere Drehung ($45\,\text{ms} < \Delta t \le 110\,\text{ms}$):** Multiplikator `2.5x` für zügiges Navigieren über Takte hinweg.
- **Schnelle Drehung ($\Delta t \le 45\,\text{ms}$):** Multiplikator `5.0x` für rasantes Timeline-Scrubbing über das gesamte Arrangement.

---

## 9. Fehlerbehebung & FAQ

### 1. REAPER meldet "ReaImGui ist nicht installiert"
Öffne in REAPER **Extensions > ReaPack > Browse packages**, suche nach `ReaImGui: Dear ImGui for Cockos REAPER`, installiere es und klicke auf **Apply**.

### 2. Der Drehregler oder die Tasten reagieren in REAPER nicht
1. Prüfe, ob die Bridge gestartet ist. Führe im Ordner `bridge/` den Befehl `python bridge.py -t -v` aus. Drehe am Dial: Es müssen Konsolenzeilen wie `[DIAL] DIAL_LEFT (SLOW) -> /ulanzi/dial/step -1.00` erscheinen.
2. Prüfe in REAPER unter **Preferences > Control/OSC/web**, ob der **Local listen port** auf `8000` eingestellt ist und der Pattern-Modus auf `UlanziD100H` steht.
3. Prüfe, ob REAPER das aktive Vordergrundfenster ist (die Fokus-Erkennung ignoriert Eingaben, wenn eine andere Applikation aktiv ist).

### 3. Windows erzeugt einen Signalton beim Drücken von Tasten
Aktiviere in `bridge/config.json` die Optionen:
```json
"suppress_hotkeys": true,
"use_native_windows_hook": true
```
Der native Windows-Hook (`WH_KEYBOARD_LL`) fängt die Tasten auf Systemebene ab und verhindert, dass Windows versucht, den Hotkey an das OS oder nicht reagierende Fenster weiterzuleiten.

---

## Lizenz
MIT License — Copyright (c) 2026 Florian Kümmerle.
Frei zur privaten und kommerziellen Nutzung.
