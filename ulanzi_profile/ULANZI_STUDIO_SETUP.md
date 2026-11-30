# Ulanzi Studio Setup & Shortcut-Referenz für Ulanzi D100H (v1.1.0)

> **Gerät:** Ulanzi D100H (Endlos-Drehregler mit Push + 7 Hardware-Tasten)  
> **Protokoll:** HID-zu-OSC Bridge (`bridge.py`) -> Cockos REAPER DAW  
> **Stand:** 2026-11-28 17:19:43 | Version: 1.1.0  
> **Autor:** Frank Kuempel (FK)

Dieses Dokument enthält die exakten Tastenkombinationen für alle **26 Hardware-Funktionen** des Ulanzi D100H.

---

## 1. Drehregler / Rotary Dial (5 Aktionen)

| Hardware-Eingang | Trigger-Typ in Ulanzi Studio | Tastatur-Shortcut | Standard-Aktion in REAPER |
| :--- | :--- | :--- | :--- |
| **Dial Left (Drehen links)** | `rotateLeft` | `Ctrl + Alt + Shift + F13` | Timeline Scrub / Step zurück |
| **Dial Right (Drehen rechts)** | `rotateRight` | `Ctrl + Alt + Shift + F14` | Timeline Scrub / Step vor |
| **Dial Press (Klick)** | `press` | `Ctrl + Alt + Shift + F15` | 40297 (Unselect all tracks/items/envelope points) |
| **Dial Press + Rotate Left** | `pressRotateLeft` | `Ctrl + Alt + Shift + F16` | 1011 (View: Zoom out horizontal) |
| **Dial Press + Rotate Right** | `pressRotateRight` | `Ctrl + Alt + Shift + F17` | 1012 (View: Zoom in horizontal) |

---

## 2. Hardware-Tasten: Single Press / 1x Klick (7 Aktionen)

| Taste | Trigger-Typ in Ulanzi Studio | Tastatur-Shortcut | Standard-Aktion in REAPER |
| :--- | :--- | :--- | :--- |
| **Taste 1** | `Single Click` | `Ctrl + Alt + Shift + F18` | 1007 (Transport: Play) |
| **Taste 2** | `Single Click` | `Ctrl + Alt + Shift + F19` | 1016 (Transport: Stop) |
| **Taste 3** | `Single Click` | `Ctrl + Alt + Shift + F20` | 1013 (Transport: Record) |
| **Taste 4** | `Single Click` | `Ctrl + Alt + Shift + F21` | 40364 (Options: Toggle metronome) |
| **Taste 5** | `Single Click` | `Ctrl + Alt + Shift + F22` | 40757 (Item: Split items at edit cursor) |
| **Taste 6** | `Single Click` | `Ctrl + Alt + Shift + F23` | 40029 (Edit: Undo) |
| **Taste 7** | `Single Click` | `Ctrl + Alt + Shift + F24` | 40030 (Edit: Redo) |

---

## 3. Hardware-Tasten: Double Press / 2x Klick (7 Aktionen)

| Taste | Trigger-Typ in Ulanzi Studio | Tastatur-Shortcut | Standard-Aktion in REAPER |
| :--- | :--- | :--- | :--- |
| **Taste 1** | `Double Click` | `Ctrl + Shift + Win + F13` | 40042 (Transport: Go to start of project) |
| **Taste 2** | `Double Click` | `Ctrl + Shift + Win + F14` | 40043 (Transport: Go to end of project) |
| **Taste 3** | `Double Click` | `Ctrl + Shift + Win + F15` | 1068 (Options: Toggle repeat loop) |
| **Taste 4** | `Double Click` | `Ctrl + Shift + Win + F16` | 40157 (Markers: Insert marker at current position) |
| **Taste 5** | `Double Click` | `Ctrl + Shift + Win + F17` | 40612 (Item: Set item start to edit cursor) |
| **Taste 6** | `Double Click` | `Ctrl + Shift + Win + F18` | 40286 (Track: Go to previous track) |
| **Taste 7** | `Double Click` | `Ctrl + Shift + Win + F19` | 40285 (Track: Go to next track) |

---

## 4. Hardware-Tasten: Triple Press / 3x Klick (7 Aktionen)

| Taste | Trigger-Typ in Ulanzi Studio | Tastatur-Shortcut | Standard-Aktion in REAPER |
| :--- | :--- | :--- | :--- |
| **Taste 1** | `Triple Click` | `Alt + Shift + Win + F13` | 6 (Track: Toggle mute for selected tracks) |
| **Taste 2** | `Triple Click` | `Alt + Shift + Win + F14` | 7 (Track: Toggle solo for selected tracks) |
| **Taste 3** | `Triple Click` | `Alt + Shift + Win + F15` | 9 (Track: Toggle record arm for selected tracks) |
| **Taste 4** | `Triple Click` | `Alt + Shift + Win + F16` | 40293 (Track: View FX chain for current track) |
| **Taste 5** | `Triple Click` | `Alt + Shift + Win + F17` | 40006 (Item: Remove items) |
| **Taste 6** | `Triple Click` | `Alt + Shift + Win + F18` | 1011 (View: Zoom out horizontal) |
| **Taste 7** | `Triple Click` | `Alt + Shift + Win + F19` | 1012 (View: Zoom in horizontal) |

---

## 5. Einrichtung in Ulanzi Studio

### Methode A: Direkter 1-Klick Profil-Import (Empfohlen)
Im Ordner `ulanzi_profile/` liegt die fertig vorkonfigurierte Profildatei `REAPER_D100H_Profil.ulanziDeckProfile` bereit:
1. Öffne **Ulanzi Studio** auf deinem PC.
2. Wähle dein **D100H (Dial)** Gerät aus.
3. Klicke im Profilmenü oben auf **Profil importieren** (oder ziehe die Datei per Drag & Drop in das Fenster).
4. Wähle die Datei `ulanzi_profile/REAPER_D100H_Profil.ulanziDeckProfile` aus.
5. Fertig! Alle 26 Aktionen (Dial + 7 Tasten mit Single, Double und Triple Click) sind sofort einsatzbereit.

### Methode B: Manuelle Konfiguration nach Referenztabelle
Falls du die Tasten manuell in einem bestehenden Profil zuweisen möchtest:
1. Öffne **Ulanzi Studio** und wähle dein **D100H** Gerät.
2. Wähle für die Tasten 1 bis 7 das Plugin **Aktionsauslöser > Aktionskombination** (`com.ulanzi.ulanzideck.keylogic.combo`).
3. Klicke auf die jeweilige Klick-Ebene (**Single Click**, **Double Click** oder **Triple Click / Long Press**).
4. Weise als Unteraktion **System > Tastenkombination** zu und trage die Hotkeys aus den obigen Tabellen ein.
5. Für den Drehregler (Encoder) trage die 5 Shortcuts aus Abschnitt 1 direkt in die Regler-Gesten ein.
6. Speichere das Profil ab.
