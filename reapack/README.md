# Ulanzi D100H OSC Bridge für REAPER DAW (Lokales Paket)

Interaktiver Konfigurations-Manager und OSC-Patterngenerator zur Integration des **Ulanzi D100H** Controllers in REAPER mit voller Unterstützung für 26 Eingänge (5 Dial-Aktionen + 7 Tasten mit Single, Double & Triple Press).

## Lokale Offline-Installation
1. Binde dieses Repository lokal über **Extensions > ReaPack > Manage repositories > Import/export > Import repositories...** ein:
   ```text
   file:///F:/MAKER/ANTIGRAVITY/ULANZI_DH100_REAPER/reapack/index.xml
   ```
2. Installiere die Pakete `FK_UlanziD100H_OSC_Manager.lua` und `FK_UlanziD100H_Bridge_AutoLifecycle.lua` über den ReaPack-Browser.
3. Starte die Action `Script: FK_UlanziD100H_OSC_Manager.lua` in der REAPER Action-Liste.
4. Klicke im Manager auf **UlanziD100H.ReaperOSC jetzt generieren**.
5. Richte in REAPER unter **Preferences > Control/OSC/web** ein OSC-Gerät mit der Datei `UlanziD100H` und Port `8000` ein.
6. Aktiviere im Manager unter **OSC & Bridge-Status** die Option **Bridge automatisch mit REAPER starten**, um die Python-Bridge vollautomatisch mit REAPER zu starten und zu beenden.

## Lokale Aktualisierung nach Code-Änderungen
1. Führe `python reapack/build_local_index.py` aus.
2. Klicke in REAPER auf **Extensions > ReaPack > Synchronize packages**.

Ausführliche Dokumentation: siehe `README.md` im Hauptverzeichnis.
