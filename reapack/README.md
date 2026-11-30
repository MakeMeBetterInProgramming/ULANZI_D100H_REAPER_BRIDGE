# Ulanzi D100H OSC Bridge für REAPER DAW

Interaktiver Konfigurations-Manager und OSC-Patterngenerator zur Integration des **Ulanzi D100H** Controllers in REAPER.

## Installation
1. Installiere das Paket `FK_UlanziD100H_OSC_Manager.lua` über ReaPack.
2. Starte die Action `Script: FK_UlanziD100H_OSC_Manager.lua` in der REAPER Action-Liste.
3. Klicke im Manager auf **UlanziD100H.ReaperOSC jetzt generieren**.
4. Richte in REAPER **Preferences > Control/OSC/web** ein OSC-Gerät mit der Datei `UlanziD100H` und Port `8000` ein.
5. Starte die Python Bridge im Verzeichnis `bridge/`.

Detaillierte Anleitung: siehe Haupt-Dokumentation im Projekt-Root (`README.md`).
