# Ulanzi Studio Setup & Shortcut-Referenz für Ulanzi D100H (v1.1.0)

> **Gerät:** Ulanzi D100H (Endlos-Drehregler mit Push + 7 Hardware-Tasten)  
> **Protokoll:** HID-zu-OSC Bridge (`bridge.py`) -> Cockos REAPER DAW  
> **Stand:** 2026-11-28 16:18:00 | Version: 1.1.0  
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

## 5. Schritt-für-Schritt Einrichtung in Ulanzi Studio

1. Öffne die **Ulanzi Studio** Software auf deinem Computer.
2. Wähle dein **D100H** Gerät aus.
3. Klicke für jede Taste (1 bis 7) auf den gewünschten Klick-Typ (**Single Click**, **Double Click** oder **Triple Click**).
4. Weise als Aktion den Typ **Hotkey** bzw. **Shortcut** zu und tippe die entsprechende Tastenkombination aus den obigen Tabellen ein.
5. Speichere das Profil in Ulanzi Studio ab.
6. Fertig! Sobald REAPER geöffnet ist, werden alle 26 Aktionen verzögerungsfrei und ohne System-Warntöne in REAPER ausgeführt.
