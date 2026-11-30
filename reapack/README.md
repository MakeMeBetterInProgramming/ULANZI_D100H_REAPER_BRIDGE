# Ulanzi D100H OSC Bridge für REAPER DAW (v1.5 pre-stable Lokales Paket)

Interaktiver Konfigurations-Manager, Hintergrund-Lifecycle und OSC-Patterngenerator zur Integration des **Ulanzi D100H** Controllers in REAPER mit voller Unterstützung für 26 Eingänge (5 Dial-Aktionen + 7 Tasten mit Single, Double & Triple Press).

## Highlights (v1.5 pre-stable)
- **4 Ergonomische Workflow-Presets:** `1 - Tracking & Aufnahme`, `2 - Schnitt & Arrangement (Editing)`, `3 - Mixing & Automation`, `4 - Navigation, Marker & Zoom` mit blindem Taststeg-Anker auf **Taste 4**.
- **Links-/Rechtshänder-Modus:** Spiegelt die Tasten 1–3 ↔ 5–7 (1↔7, 2↔6, 3↔5; Taste 4 bleibt mittig) per 1-Klick-Checkbox und synchronisiert live mit `bridge/config.json`.
- **reaper.ini Single Source of Truth (`FK_UlanziD100H_ConfigSync.lua`):** Liest REAPERs autoritativen OSC-Port direkt aus der Konfiguration.
- **Action-Binding Prüfung:** Überwacht die Option *„Allow binding messages to REAPER actions and FX learn“* und warnt bei Inaktivität.
- **cmd.exe-Quote-Fix:** 100 % stabiler Windows-Hintergrundstart ohne Pfadabbrüche bei Leerzeichen.

## Lokale Offline-Installation
1. Binde dieses Repository lokal über **Extensions > ReaPack > Manage repositories > Import/export > Import repositories...** ein:
   ```text
   file:///F:/MAKER/ANTIGRAVITY/ULANZI_DH100_REAPER/reapack/index.xml
   ```
2. Installiere die Pakete `FK_UlanziD100H_OSC_Manager.lua`, `FK_UlanziD100H_Bridge_AutoLifecycle.lua` und `FK_UlanziD100H_ConfigSync.lua` über den ReaPack-Browser.
3. Starte die Action `Script: FK_UlanziD100H_OSC_Manager.lua` in der REAPER Action-Liste.
4. Klicke im Manager auf **UlanziD100H.ReaperOSC jetzt generieren**.
5. Richte in REAPER unter **Preferences > Control/OSC/web** ein OSC-Gerät mit der Datei `UlanziD100H` ein und aktiviere die Checkbox **"Allow binding messages to REAPER actions and FX learn"**.
6. Aktiviere im Manager unter **OSC & Bridge-Status** die Option **Bridge automatisch mit REAPER starten**, um die Python-Bridge vollautomatisch mit REAPER zu starten und zu beenden.

## Lokale Aktualisierung nach Code-Änderungen
1. Führe `python reapack/build_local_index.py` aus.
2. Klicke in REAPER auf **Extensions > ReaPack > Synchronize packages**.

Ausführliche Dokumentation: siehe `README.md` im Hauptverzeichnis.
