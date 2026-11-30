<!--
Dateipfad: MANUAL.md
Zweck:     Ausführliche Bedienungsanleitung für Installation, Setup & Betrieb (Windows & macOS)
Version:   1.6.0
Stand:     2026-11-30 12:10:00
Autor:     Frank Kuempel (FK)
-->

**Deutsch** | [English](MANUAL_EN.md)

# Bedienungsanleitung: Ulanzi D100H REAPER OSC Bridge (`v1.6.0`)

## Inhaltsverzeichnis
1. [Architektur & Funktionsweise](#1-architektur--funktionsweise)
2. [Installation (Windows & macOS)](#2-installation-windows--macos)
3. [REAPER OSC-Schnittstelle einrichten](#3-reaper-osc-schnittstelle-einrichten)
4. [Ulanzi Studio konfigurieren (26 Hotkeys)](#4-ulanzi-studio-konfigurieren-26-hotkeys)
5. [Der Ulanzi D100H OSC Manager (GUI)](#5-der-ulanzi-d100h-osc-manager-gui)
6. [Die 4 Workflow-Presets im Detail](#6-die-4-workflow-presets-im-detail)
7. [Diagnose & Fehlerbehebung](#7-diagnose--fehlerbehebung)

---

## 1. Architektur & Funktionsweise

Die Integration arbeitet in drei sauber getrennten Stufen:

```text
[Ulanzi D100H Hardware]
        │  USB-HID
        ▼
[Ulanzi Studio]  ──►  Sendet F13–F24 Tastenkombinationen
        │
        ▼
[Python OSC Bridge (bridge.py)]
  • Erkennt Drehgeschwindigkeit (Slow / Medium / Fast)
  • Prüft, ob REAPER im Vordergrund ist
  • Unterdrückt Hotkeys im Betriebssystem (keine Warntöne)
        │  UDP / OSC (Port 8000)
        ▼
[Cockos REAPER]  ◄──  UlanziD100H.ReaperOSC + Action-IDs
```

1. **Ulanzi Studio** übersetzt physische Drehungen und Tastendrücke (Single, Double, Triple Press) in systemweite `F13–F24`-Tastenkombinationen, die auf keiner normalen Tastatur belegt sind.
2. **Python OSC Bridge (`bridge.py`)** fängt diese Kombinationen ab – ausschließlich dann, wenn REAPER das aktive Vordergrundfenster ist –, berechnet bei Drehbewegungen den Beschleunigungsfaktor und sendet OSC-Pakete per UDP an REAPER.
3. **REAPER** empfängt die OSC-Nachrichten über das Profil `UlanziD100H.ReaperOSC` und führt die hinterlegten Transport-, Zoom-, Track- oder Action-Befehle aus.

---

## 2. Installation (Windows & macOS)

### Schritt 2.1: Voraussetzungen installieren
1. **ReaPack** in REAPER installieren (falls noch nicht vorhanden): [reapack.com](https://reapack.com/).
2. **ReaImGui** über ReaPack installieren:
   * Menü **Extensions → ReaPack → Browse packages** öffnen.
   * Nach `ReaImGui` suchen, Rechtsklick auf **`ReaImGui: Dear ImGui for Cockos REAPER`** → **Install** → **Apply**.
   * REAPER einmal neu starten.
3. **Python 3.10+** installieren und die benötigten Bibliotheken einrichten:
   * **Windows (PowerShell / Eingabeaufforderung):**
     ```powershell
     pip install python-osc pynput
     ```
   * **macOS (Terminal):**
     ```bash
     pip3 install python-osc pynput
     ```

### Schritt 2.2: Ulanzi D100H Paket via GitHub in ReaPack einbinden
1. Öffne in REAPER **Extensions → ReaPack → Import repositories...**
2. Trage diese URL ein:
   ```text
   https://raw.githubusercontent.com/MakeMeBetterInProgramming/ULANZI_D100H_REAPER_BRIDGE/main/index.xml
   ```
3. Öffne **Extensions → ReaPack → Browse packages**, suche nach `Ulanzi D100H`, markiere das Paket zur Installation und klicke auf **Apply**.

### Schritt 2.3: macOS-Berechtigungen freigeben (nur macOS)
Damit die Python-Bridge globale Tastenkombinationen aus Ulanzi Studio abfangen darf:
1. Öffne **Systemeinstellungen → Datenschutz & Sicherheit → Bedienungshilfen**.
2. Füge **REAPER** sowie deine verwendete **Python3-Binärdatei** (bzw. Terminal) hinzu und aktiviere den Schalter.

---

## 3. REAPER OSC-Schnittstelle einrichten

1. Starte in REAPER über **Actions → Show action list...** das Skript:
   `Script: FK_UlanziD100H_OSC_Manager.lua`
2. Wechsle im Manager auf den Tab **OSC & Bridge-Status** und klicke auf:
   **`UlanziD100H.ReaperOSC jetzt generieren / aktualisieren`**
3. Öffne in REAPER die Einstellungen: **Options → Preferences → Control/OSC/web**.
4. Klicke auf **Add** und wähle folgende Einstellungen:
   * **Control surface mode:** `OSC (Open Sound Control)`
   * **Device name:** `UlanziD100H`
   * **Pattern config:** `UlanziD100H`
   * **Mode:** `Configure device IP + local port`
   * **Local listen port:** `8000` (Standard)
   * **Local IP:** `127.0.0.1`
   * **Checkbox aktivieren:** **`Allow binding messages to REAPER actions and FX learn`** *(zwingend erforderlich, damit alle Action-IDs ausgeführt werden!)*
5. Bestätige mit **OK** und klicke im Manager auf **`REAPER Config jetzt neu einlesen`**.

---

## 4. Ulanzi Studio konfigurieren (26 Hotkeys)

Öffne **Ulanzi Studio**, lege ein neues Profil für **REAPER** an und weise jedem Eingang den jeweiligen Tastatur-Shortcut zu. Eine druckbare Übersicht deiner aktuellen Belegung kannst du jederzeit im Manager über **Ulanzi Studio Tabelle exportieren** in die Zwischenablage kopieren.

### 4.1 Drehregler / Rotary Dial (5 Aktionen)

| Hardware-Eingang | Shortcut (Windows) | Shortcut (macOS) | Standardfunktion (Preset 1) |
| :--- | :--- | :--- | :--- |
| **Dial Left** (Links drehen) | `Ctrl+Alt+Shift+F13` | `Ctrl+Option+Shift+F13` | Timeline Scrubbing zurück |
| **Dial Right** (Rechts drehen) | `Ctrl+Alt+Shift+F14` | `Ctrl+Option+Shift+F14` | Timeline Scrubbing vor |
| **Dial Press** (Klick) | `Ctrl+Alt+Shift+F15` | `Ctrl+Option+Shift+F15` | Track: Unselect all tracks |
| **Dial Press + Rotate Left** | `Ctrl+Alt+Shift+F16` | `Ctrl+Option+Shift+F16` | Horizontal Zoom Out |
| **Dial Press + Rotate Right** | `Ctrl+Alt+Shift+F17` | `Ctrl+Option+Shift+F17` | Horizontal Zoom In |

### 4.2 Hardware-Tasten 1 bis 7 (21 Aktionen)

In Ulanzi Studio können pro Taste drei Trigger-Typen hinterlegt werden:

| Taste | Single Press (1× Klick)<br>*(Win / macOS)* | Double Press (2× Klick)<br>*(Win / macOS)* | Triple Press (3× Klick)<br>*(Win / macOS)* |
| :--- | :--- | :--- | :--- |
| **Taste 1** | `Ctrl+Alt+Shift+F18`<br>`Ctrl+Option+Shift+F18` | `Ctrl+Shift+Win+F13`<br>`Ctrl+Shift+Cmd+F13` | `Alt+Shift+Win+F13`<br>`Option+Shift+Cmd+F13` |
| **Taste 2** | `Ctrl+Alt+Shift+F19`<br>`Ctrl+Option+Shift+F19` | `Ctrl+Shift+Win+F14`<br>`Ctrl+Shift+Cmd+F14` | `Alt+Shift+Win+F14`<br>`Option+Shift+Cmd+F14` |
| **Taste 3** | `Ctrl+Alt+Shift+F20`<br>`Ctrl+Option+Shift+F20` | `Ctrl+Shift+Win+F15`<br>`Ctrl+Shift+Cmd+F15` | `Alt+Shift+Win+F15`<br>`Option+Shift+Cmd+F15` |
| **Taste 4** *(Taststeg)* | `Ctrl+Alt+Shift+F21`<br>`Ctrl+Option+Shift+F21` | `Ctrl+Shift+Win+F16`<br>`Ctrl+Shift+Cmd+F16` | `Alt+Shift+Win+F16`<br>`Option+Shift+Cmd+F16` |
| **Taste 5** | `Ctrl+Alt+Shift+F22`<br>`Ctrl+Option+Shift+F22` | `Ctrl+Shift+Win+F17`<br>`Ctrl+Shift+Cmd+F17` | `Alt+Shift+Win+F17`<br>`Option+Shift+Cmd+F17` |
| **Taste 6** | `Ctrl+Alt+Shift+F23`<br>`Ctrl+Option+Shift+F23` | `Ctrl+Shift+Win+F18`<br>`Ctrl+Shift+Cmd+F18` | `Alt+Shift+Win+F18`<br>`Option+Shift+Cmd+F18` |
| **Taste 7** | `Ctrl+Alt+Shift+F24`<br>`Ctrl+Option+Shift+F24` | `Ctrl+Shift+Win+F19`<br>`Ctrl+Shift+Cmd+F19` | `Alt+Shift+Win+F19`<br>`Option+Shift+Cmd+F19` |

---

## 5. Der Ulanzi D100H OSC Manager (GUI)

### Sprachumschaltung (DE / EN)
* Über den Sprachumschalter oben rechts im Manager lässt sich die gesamte Oberfläche jederzeit zwischen **Deutsch** und **English** umschalten. Die Einstellung wird dauerhaft in REAPER gespeichert.

### Tab 1: Hardware-Mapping
* **Ergonomische Workflow-Presets:** Wähle eines der 4 Presets aus und klicke auf **Preset anwenden & speichern**.
* **Linkshänder-Modus:** Spiegelt die äußeren Tasten (`1↔7`, `2↔6`, `3↔5`). **Taste 4** (mit physischem Taststeg) bleibt als Orientierungsanker in der Mitte.
* **Drehregler-Konfiguration:** Wähle für normale Drehung und Klick+Drehung zwischen *Timeline Scrubbing*, *Horizontal/Vertikal-Zoom*, *Track Volume*, *Track Pan*, *Horizontal Scroll* oder eigenen REAPER Action-IDs.
* **Tasten-Matrix (Single / Double / Triple Press):** Trage beliebige numerische REAPER Command-IDs (z. B. `40044`) oder benannte SWS-/Script-IDs (z. B. `_SWS_...`) ein. Mit dem **`>`**-Button lässt sich jede Aktion direkt testen.

### Tab 2: OSC & Bridge-Status
* **REAPER OSC-Status:** Zeigt den aktuell in `reaper.ini` konfigurierten Port und prüft, ob *Action-Binding* aktiviert ist.
* **Netzwerk & Beschleunigung:** Konfiguriere Host-IP (`127.0.0.1`), UDP-Port, Fokus-Sperre (*nur bei REAPER-Vordergrundfenster*) und die Multiplikatoren für schnelles Drehen (*Fast / Medium Multiplier*).
* **Bridge-Prozess & Autostart:**
  * Starte, stoppe oder prüfe die Hintergrund-Bridge manuell.
  * Aktiviere **`Bridge automatisch mit REAPER starten (__startup.lua)`**, damit die Bridge künftig bei jedem REAPER-Start unsichtbar im Hintergrund startet und sich beim Beenden von REAPER automatisch schließt.

---

## 6. Die 4 Workflow-Presets im Detail

### Preset 1: Tracking & Aufnahme (Standard)
* **Dial:** Timeline Scrubbing | **Shift+Dial:** Horizontal Zoom | **Dial Klick:** Unselect all tracks
* **Taste 1:** Prev Marker *(1×)* / Start of Project *(2×)* / Loop Start *(3×)*
* **Taste 2:** Next Marker *(1×)* / End of Project *(2×)* / Loop End *(3×)*
* **Taste 3:** Pre-roll Toggle *(1×)* / Metronome Toggle *(2×)* / Tap Tempo *(3×)*
* **Taste 4 (Anker):** Play/Stop *(1×)* / Start of Project *(2×)* / Repeat Toggle *(3×)*
* **Taste 5:** Record *(1×)* / Auto-Punch Mode *(2×)* / Start New File *(3×)*
* **Taste 6:** Track Record Arm *(1×)* / Cycle Record Monitor *(2×)* / Metronome Toggle *(3×)*
* **Taste 7:** Insert Marker *(1×)* / Insert & Edit Marker *(2×)* / Insert Region *(3×)*

### Preset 2: Schnitt & Arrangement (Editing)
* **Dial:** Timeline Scrubbing | **Shift+Dial:** Horizontal Zoom | **Dial Klick:** Unselect all tracks
* **Taste 1:** Remove Items *(1×)* / Ripple Cut Time Selection *(2×)* / Toggle Item Mute *(3×)*
* **Taste 2:** Select Item under Mouse *(1×)* / Select All Items in Track *(2×)* / Group Items *(3×)*
* **Taste 3:** Toggle Snapping *(1×)* / Grid 1/2 *(2×)* / Grid ×2 *(3×)*
* **Taste 4 (Anker):** Split Item at Cursor *(1×)* / Heal Splits *(2×)* / Dynamic Split *(3×)*
* **Taste 5:** Undo *(1×)* / Redo *(2×)* / Undo History *(3×)*
* **Taste 6:** Trim Left Edge to Cursor *(1×)* / Fade In to Cursor *(2×)* / Cycle Ripple Mode *(3×)*
* **Taste 7:** Trim Right Edge to Cursor *(1×)* / Fade Out from Cursor *(2×)* / Crossfade Overlapping *(3×)*

### Preset 3: Mixing & Automation
* **Dial:** Selected Track Volume | **Shift+Dial:** Selected Track Pan | **Dial Klick:** Unselect all tracks
* **Taste 1:** Previous Track *(1×)* / Select Last Touched Track *(2×)* / View FX Chain *(3×)*
* **Taste 2:** Zoom In Vertical *(1×)* / Minimize All Tracks *(2×)* / Max Track Height *(3×)*
* **Taste 3:** Zoom Out Vertical *(1×)* / Zoom Time Selection *(2×)* / Zoom Out Project *(3×)*
* **Taste 4 (Anker):** Toggle Solo *(1×)* / Unsolo All *(2×)* / Solo in Front *(3×)*
* **Taste 5:** Toggle Mute *(1×)* / Unmute All *(2×)* / Toggle Phase *(3×)*
* **Taste 6:** Automation Touch Mode *(1×)* / Toggle Volume Envelope *(2×)* / Toggle FX Bypass *(3×)*
* **Taste 7:** Next Track *(1×)* / Unselect All Tracks *(2×)* / Toggle Mixer *(3×)*

### Preset 4: Navigation, Marker & Zoom
* **Dial:** Horizontal Scroll | **Shift+Dial:** Horizontal Zoom | **Dial Klick:** Unselect all tracks
* **Taste 1:** Prev Marker *(1×)* / Prev Region *(2×)* / Insert Marker *(3×)*
* **Taste 2:** Zoom Out Horizontal *(1×)* / Restore Prev Zoom *(2×)* / Restore Next Zoom *(3×)*
* **Taste 3:** Zoom Out Vertical *(1×)* / Remove Time Selection *(2×)* / Time Selection to Items *(3×)*
* **Taste 4 (Anker):** Play/Stop *(1×)* / Play/Pause *(2×)* / Play Skip Time Selection *(3×)*
* **Taste 5:** Next Marker *(1×)* / Next Region *(2×)* / Region/Marker Manager *(3×)*
* **Taste 6:** Zoom In Horizontal *(1×)* / Zoom Time Selection *(2×)* / Zoom Out Project *(3×)*
* **Taste 7:** Zoom In Vertical *(1×)* / Max Track Height *(2×)* / Minimize All Tracks *(3×)*

---

## 7. Diagnose & Fehlerbehebung

* **Der Controller reagiert in REAPER nicht:**
  1. Prüfe, ob **Ulanzi Studio** im Hintergrund läuft und das REAPER-Profil aktiv ist.
  2. Klicke einmal in das REAPER-Hauptfenster (Standardmäßig ist die Fokus-Erkennung aktiv).
  3. Prüfe im Manager unter **OSC & Bridge-Status**, ob der Status auf `LÄUFT AKTIV` steht und kein rotes Warnbanner zu *Action-Binding* angezeigt wird.
* **Nur Play/Stop reagiert, aber keine Tasten 1–7:**
  * In REAPER unter *Preferences → Control/OSC/web → UlanziD100H → Edit* fehlt der Haken bei **`Allow binding messages to REAPER actions and FX learn`**.
* **Live-Diagnose starten:**
  * Klicke im Tab **OSC & Bridge-Status** auf **`Live-Monitor & Testmodus öffnen`**. Es öffnet sich ein Konsolenfenster, das jeden erkannten Hardware-Shortcut und das gesendete OSC-Paket in Echtzeit anzeigt.