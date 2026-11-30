-- ==============================================================================
-- Dateipfad: reapack/Scripts/FK_UlanziD100H_OSC_Manager.lua
-- Zweck:     ReaImGui Konfigurations-Manager & Profil-Generator für Ulanzi D100H
-- Version:   1.6.1
-- Stand:     2026-11-30 18:17:00
-- Autor:     Frank Kuempel (FK)
-- Lizenz:    MIT
-- ==============================================================================
-- @description Ulanzi D100H OSC Manager
-- @author Frank Kuempel (FK)
-- @version 1.6.1
-- @changelog v1.6.1: Fix Windows-Dateidialoge (Backslash-Normalisierung & Fallback), ReaPack-Bridge-Auslieferung im Scripts-Ordner & Auto-Detect-Priorisierung
-- @about
--   # Ulanzi D100H OSC Manager (v1.6.1)
--   Interaktives ReaImGui-Konfigurationsfenster zur perfekten Integration des
--   Ulanzi D100H Hardware-Controllers (Drehregler mit Push + 7 Tasten) in REAPER
--   unter Windows und macOS.
--   
--   ### Hauptmerkmale:
--   - Zweisprachige Benutzeroberfläche (Deutsch / English) mit dauerhafter Speicherung
--   - Vollständige Unterstützung für Windows (win32) und macOS (darwin)
--   - Visuelle Zuweisung aller 26 Eingänge (Dial Left/Right/Press/Shift + 7 Tasten in Single, Double & Triple Press)
--   - 3-fach-Belegung für alle 7 Hardware-Tasten (Single Press, Double Press, Triple Press)
--   - Unterstützung für native REAPER-Befehle, SWS-Actions und Custom Scripts
--   - Drehregler-Modi: Timeline-Scrubbing, Horizontal/Vertikal-Zoom, Track-Volume/Pan oder Custom Actions
--   - 1-Klick-Installation der passenden `.ReaperOSC`-Patterndatei im REAPER OSC-Verzeichnis
--   - 1-Klick-Export der Tastaturbelegungstabelle für Ulanzi Studio (26 Hotkeys, Win/Cmd angepasst)
--   - Konfigurierbarer OSC-UDP-Listenport mit Live-Synchronisation in bridge/config.json
--   - Automatischer Start & Stopp der Python-OSC-Bridge via REAPER __startup.lua & Lifecycle-Skript
--   - Vordefinierte Presets für Tracking, Editing, Mixing und Navigation
-- @provides
--   [main] .
--   [main] FK_UlanziD100H_Bridge_AutoLifecycle.lua
--   [nomain] FK_UlanziD100H_ConfigSync.lua
--   [data] ../OSC/UlanziD100H.ReaperOSC
--   [nomain] ../../bridge/bridge.py
--   [nomain] ../../bridge/config.json
--   [nomain] ../../bridge/requirements.txt

-- ------------------------------------------------------------------------------
-- 0. Plattform-Erkennung (Windows & macOS) & Zentrale i18n-Tabelle (DE / EN)
-- ------------------------------------------------------------------------------
local IS_WINDOWS = (reaper.GetOS():match("Win") ~= nil)
local SUPER_MOD = IS_WINDOWS and "Win" or "Cmd"

local ui_lang = reaper.GetExtState("UlanziD100H_OSC", "ui_lang")
if ui_lang ~= "EN" then
  ui_lang = "DE"
end

local I18N = {
  DE = {
    -- ReaImGui Fallback
    imgui_missing_title = "Ulanzi D100H OSC Manager - ReaImGui erforderlich",
    imgui_missing_msg = "ReaImGui ist nicht installiert oder nicht aktiviert!\n\n" ..
                        "Der Ulanzi D100H OSC Manager benötigt die Erweiterung 'ReaImGui'.\n\n" ..
                        "Installation über ReaPack:\n" ..
                        "1. Öffne im REAPER-Menü: Extensions > ReaPack > Browse packages\n" ..
                        "2. Suche im Suchfeld nach 'ReaImGui'\n" ..
                        "3. Rechtsklick auf 'ReaImGui: Dear ImGui for Cockos REAPER' > Install\n" ..
                        "4. Klicke unten rechts auf 'Apply'\n" ..
                        "5. Starte dieses Skript danach erneut.\n\n" ..
                        "Möchtest du das REAPER-Ressourcenverzeichnis öffnen?",
    -- Hauptfenster & Header
    window_title = "Ulanzi D100H OSC Manager v1.6.1",
    header_title = "Ulanzi D100H Hardware-Controller / REAPER OSC Bridge (v1.6.1)",
    header_subtitle = "Bidirektionale OSC-Integration mit Drehregler-Beschleunigung & Hotkey-Unterdrückung.",
    lang_label = "Sprache:",
    -- Tabs
    tab_mapping = "Hardware-Mapping",
    tab_osc = "OSC & Bridge-Status",
    tab_help = "Schnellstart-Anleitung",
    -- Presets
    presets_section = "Ergonomische Workflow-Presets (v1.6.1):",
    preset_1 = "1 - Tracking & Aufnahme",
    preset_2 = "2 - Schnitt & Arrangement (Editing)",
    preset_3 = "3 - Mixing & Automation",
    preset_4 = "4 - Navigation, Marker & Zoom",
    preset_combo = "Aktives Preset laden",
    btn_apply_preset = "Preset anwenden & speichern",
    btn_reset_presets = "Reset auf Standard-Presets",
    chk_left_handed = "Linkshänder-Modus (Tasten 1–3 <-> 5–7 spiegeln)",
    lh_active_badge = "[Aktiv: 1<->7, 2<->6, 3<->5 gespiegelt]",
    lh_mode_label = "Linkshänder-Modus",
    rh_mode_label = "Rechtshänder-Layout",
    lh_short = "Linkshänder",
    rh_short = "Rechtshänder",
    -- Dial Modes
    dial_mode_0 = "Timeline Scrubbing (/scrub)",
    dial_mode_1 = "Horizontaler Zoom (/zoom/x)",
    dial_mode_2 = "Vertikaler Zoom (/zoom/y)",
    dial_mode_3 = "Lautstärke gewählter Track (/track/volume)",
    dial_mode_4 = "Panorama gewählter Track (/track/pan)",
    dial_mode_5 = "Horizontal Scroll (/scroll/x)",
    dial_mode_6 = "Benutzerdefinierte REAPER-Actions",
    -- Dial Section
    dial_section = "[Drehregler / Dial Configuration]",
    dial_rotate = "Drehung (F13/F14)",
    dial_left_action = "Links-Aktion (Slow)",
    dial_right_action = "Rechts-Aktion (Slow)",
    dial_shift_rotate = "Klick + Drehung (F16/F17)",
    dial_press = "Dial Klick (F15)",
    -- Buttons Section
    buttons_section = "[Hardware-Tasten 1 bis 7 (Single / Double / Triple Press = 21 Aktionen)]",
    buttons_orient_prefix = "Orientierung: Taste 1–3: Links | Taste 4: Mitte [Taststeg] | Taste 5–7: Rechts",
    buttons_orient_lh = "  (Linkshänder-Spiegelung AKTIV)",
    buttons_orient_rh = "  (Rechtshänder-Layout)",
    subtab_single = "Single Press (1x Klick)",
    subtab_double = "Double Press (2x Klick)",
    subtab_triple = "Triple Press (3x Klick)",
    col_button = "Taste",
    col_shortcut = "Hardware Shortcut",
    col_cmd_id = "Command-ID",
    col_action_desc = "Aktions-Bezeichnung",
    col_test = "Test",
    btn_name_fmt = "Taste %d",
    btn_name_anchor = "Taste 4 *",
    btn_save_cfg = "Konfiguration speichern",
    btn_export_table = "Ulanzi Studio Tabelle exportieren",
    unassigned = "(Nicht zugewiesen)",
    -- Banner
    banner_csurf_title = "[!] HINWEIS: Kein UlanziD100H Control Surface in REAPER angelegt!",
    banner_csurf_body = "In REAPER ist unter 'Options > Preferences > Control/OSC/web' noch kein OSC-Gerät mit der Pattern-Konfiguration 'UlanziD100H' hinterlegt.",
    banner_bind_title = "WARNUNG: REAPER Action-Binding für UlanziD100H ist deaktiviert!",
    banner_bind_body = "Bitte öffne in REAPER: Options > Preferences > Control/OSC/web > UlanziD100H > Edit und aktiviere die Checkbox \"Allow binding messages to REAPER actions and FX learn\".",
    banner_bind_why = "Warum ist das wichtig? Ohne diese Option blockiert REAPER alle individuellen Action-Befehle (/action/<ID>) sowie SWS-Skripte und erlaubt kein direktes OSC-Lernen (MIDI/OSC Learn) für Plugins oder Actions – es würden dann nur wenige fest verdrahtete Basis-Befehle wie Play/Stop funktionieren.",
    btn_open_osc_prefs = "Control/OSC/web Einstellungen öffnen",
    btn_reload_reaper_cfg = "REAPER Config jetzt neu einlesen",
    -- Tab 2: OSC & Bridge
    sec_reaper_osc = "[Autoritative REAPER OSC-Konfiguration (reaper.ini)]",
    osc_source_fmt = "Quelle: REAPER Control/OSC/web | Pattern: %s | Port: %d | Action-Binding: ",
    bind_active = "Aktiv (OK)",
    bind_inactive = "DEAKTIVIERT (Warnung!)",
    bind_ok_info = "OK: Action-Binding ist aktiv. Alle 21 Tasten-Befehle und Drehregler-Aktionen werden direkt verarbeitet.",
    sec_osc_pattern = "[Status der REAPER OSC-Patterndatei]",
    osc_file_ok = "OK: 'OSC/UlanziD100H.ReaperOSC' ist vorhanden!",
    osc_file_missing = "FEHLT: 'OSC/UlanziD100H.ReaperOSC' wurde noch nicht in REAPER installiert!",
    path_label = "Pfad: ",
    btn_install_osc = "UlanziD100H.ReaperOSC jetzt generieren / aktualisieren",
    btn_open_reaper_prefs = "REAPER OSC-Einstellungen öffnen",
    sec_net_acc = "[Netzwerk & Beschleunigungs-Parameter]",
    lbl_reaper_ip = "REAPER Host IP",
    lbl_osc_port = "OSC UDP-Port (REAPER)",
    port_hint = "Hinweis: Denselben Port in REAPER unter Options > Preferences > Control/OSC/web > UlanziD100H > Local listen port eintragen.",
    btn_save_port_restart = "Port speichern & Bridge neu starten",
    chk_focus = "Hotkeys nur bei REAPER-Vordergrundfenster ausführen",
    chk_suppress = "Hotkeys im System unterdrücken (verhindert Warntöne)",
    lbl_accel_curve = "Drehregler-Beschleunigungskurve:",
    lbl_fast_mult = "Fast Multiplier",
    lbl_med_mult = "Medium Multiplier",
    btn_copy_config_json = "Bridge config.json in Zwischenablage kopieren",
    sec_bridge_proc = "[Python OSC-Bridge Prozess & Autostart]",
    lbl_bridge_path = "Pfad zu bridge.py",
    btn_find_path = "Pfad suchen",
    btn_auto_detect = "Auto-Detect",
    dlg_select_bridge = "bridge.py auswählen",
    dlg_select_python_win = "pythonw.exe auswählen",
    dlg_select_python_mac = "python3 auswählen",
    lbl_python_path_win = "Pfad zu pythonw.exe",
    lbl_python_path_mac = "Pfad zu python3",
    btn_find_python = "Python suchen",
    bridge_running_fmt = "● Bridge-Status: LÄUFT AKTIV (PID %d)",
    bridge_stopped = "○ Bridge-Status: GESTOPPT (Nicht aktiv)",
    btn_start_bridge = "Bridge jetzt starten / neu starten",
    btn_stop_bridge = "Bridge jetzt beenden",
    btn_check_status = "Status prüfen",
    btn_live_monitor = "Live-Monitor & Testmodus öffnen (Konsolenfenster)",
    btn_osc_monitor = "REAPER OSC-Monitor öffnen (Listen)",
    lbl_diag = "Diagnose & Startbefehl:",
    no_cmd_yet = "(Noch kein Startbefehl abgesetzt)",
    no_msg = "Keine Meldung",
    status_prefix = "Status: ",
    last_crash_prefix = "⚠️ Letzter Fehler (bridge_crash.log): ",
    chk_autostart = "Bridge automatisch mit REAPER starten (__startup.lua)",
    autostart_on_hint = "Aktiv: REAPER startet die Bridge beim Öffnen automatisch im Hintergrund.",
    autostart_off_hint = "Inaktiv: Bridge muss manuell oder über ein externes Skript gestartet werden.",
    -- Tab 3: Help
    help_title = "Schritt-für-Schritt Einrichtung:",
    help_step_1 = "1. Klicke im Tab 'OSC & Bridge-Status' auf 'UlanziD100H.ReaperOSC jetzt generieren / aktualisieren'.",
    help_step_2 = "2. Öffne Preferences > Control/OSC/web > Add > Modus 'OSC (Open Sound Control)'.",
    help_step_3 = "3. Wähle als Pattern-Konfiguration 'UlanziD100H' und stelle Port 8000 ein (Checkbox Action-Binding aktivieren).",
    help_step_4 = "4. Trage im Ulanzi Studio für jede Taste den entsprechenden F13-F24 Shortcut ein (siehe Export-Tabelle).",
    help_step_5 = "5. Aktiviere im Tab 'OSC & Bridge-Status' die Option 'Bridge automatisch mit REAPER starten' (oder starte sie manuell).",
    help_step_6_win = "6. Fertig! Sobald REAPER im Vordergrund ist, reagiert der D100H verzögerungsfrei.",
    help_step_6_mac = "6. macOS-Hinweis: Erlaube Python/Terminal unter 'Systemeinstellungen > Datenschutz & Sicherheit > Bedienungshilfen'.",
    -- Status bar & Modals
    ready_msg = "Bereit. Ändere Mappings nach Wunsch und speichere deine Konfiguration.",
    modal_export_title = "Ulanzi Studio Export",
    modal_export_desc = "Übersichtstabelle der Tastatur-Shortcuts für Ulanzi Studio:",
    btn_copy_clipboard = "In Zwischenablage kopieren",
    btn_close = "Schließen",
    -- Status messages
    st_ini_loaded = "reaper.ini eingelesen: Port %d (%s), Action-Binding: %s",
    st_ini_active = "Aktiv",
    st_ini_disabled = "DEAKTIVIERT!",
    st_ini_not_found = "Hinweis: Kein UlanziD100H OSC Control Surface in reaper.ini gefunden.",
    st_migrated = "Alte Konfiguration (< v1.4.0) automatisch auf neues ergonomisches Layout migriert!",
    st_saved = "Konfiguration, Layout (%s) & bridge/config.json gespeichert!",
    st_osc_write_err = "Fehler beim Schreiben der Datei: %s",
    st_osc_installed = "UlanziD100H.ReaperOSC erfolgreich in OSC/ installiert!",
    st_bridge_not_found = "FEHLER: bridge.py Pfad nicht gefunden! Bitte manuell eintragen.",
    st_bridge_already_running = "Bridge läuft bereits aktiv (PID %d).",
    st_bridge_started = "Bridge erfolgreich gestartet! (PID %d)",
    st_bridge_exited = "Bridge beendet: %s",
    st_bridge_start_sent = "Bridge-Startbefehl gesendet. Prüfe Status...",
    st_bridge_stopped_pid = "Bridge (PID %s) erfolgreich beendet.",
    st_bridge_none_active = "Keine aktive Bridge gefunden.",
    st_live_monitor_started = "Live-Monitor Konsolenfenster gestartet!",
    st_autostart_on = "Autostart in __startup.lua aktiviert!",
    st_autostart_off = "Autostart in __startup.lua deaktiviert.",
    st_autostart_err = "FEHLER: Konnte __startup.lua nicht schreiben!",
    st_preset_applied = "Preset angewendet & gespeichert: %s [%s]",
    st_reset_done = "Auf Standard-Presets (v1.6.0: 1 - Tracking & Aufnahme) zurückgesetzt!",
    st_config_copied = "config.json Inhalt in Zwischenablage kopiert!",
    st_bridge_found = "Bridge-Pfad gefunden: %s",
    st_bridge_auto_fail = "bridge.py konnte nicht automatisch gefunden werden.",
    st_python_found = "Python gefunden: %s",
    st_table_copied = "Ulanzi Studio Tabelle in Zwischenablage kopiert!",
    st_lang_changed = "Sprache umgestellt auf: Deutsch (DE)",
    -- Export Table
    exp_header = " ULANZI STUDIO HOTKEY-MAPPING FÜR ULANZI D100H (26 EINGÄNGE / %s)",
    exp_col_input = "D100H Hardware-Eingang",
    exp_col_hotkey = "Tastatur-Shortcut",
    exp_col_func = "REAPER Funktion / OSC",
    exp_sec_dial = "[1. DREHREGLER / ROTARY DIAL (5 AKTIONEN)]",
    exp_dial_left = "Dial Left (Drehen links)",
    exp_dial_right = "Dial Right (Drehen rechts)",
    exp_dial_press = "Dial Press (Klick)",
    exp_dial_s_left = "Dial Press + Rotate Left",
    exp_dial_s_right = "Dial Press + Rotate Right",
    exp_sec_single = "[2. TASTEN 1-7: SINGLE PRESS / 1x KLICK (7 AKTIONEN)]",
    exp_sec_double = "[3. TASTEN 1-7: DOUBLE PRESS / 2x KLICK (7 AKTIONEN)]",
    exp_sec_triple = "[4. TASTEN 1-7: TRIPLE PRESS / 3x KLICK (7 AKTIONEN)]",
    exp_note_title = "\nHinweis für Ulanzi Studio:",
    exp_note_1 = "1. Wähle im Ulanzi Studio für jede Taste den Trigger-Typ (Single, Double, Triple).",
    exp_note_2 = "2. Hinterlege für jeden Trigger den oben gelisteten Tastatur-Shortcut.",
    exp_note_3_win = "3. Starte die Python Bridge im Hintergrund (Autostart oder start_bridge_windows.bat).",
    exp_note_3_mac = "3. Starte die Python Bridge im Hintergrund (Autostart oder start_bridge_macos.command)."
  },
  EN = {
    -- ReaImGui Fallback
    imgui_missing_title = "Ulanzi D100H OSC Manager - ReaImGui required",
    imgui_missing_msg = "ReaImGui is not installed or not enabled!\n\n" ..
                        "Ulanzi D100H OSC Manager requires the 'ReaImGui' extension.\n\n" ..
                        "Installation via ReaPack:\n" ..
                        "1. Open REAPER menu: Extensions > ReaPack > Browse packages\n" ..
                        "2. Search for 'ReaImGui'\n" ..
                        "3. Right-click 'ReaImGui: Dear ImGui for Cockos REAPER' > Install\n" ..
                        "4. Click 'Apply' in the bottom right\n" ..
                        "5. Restart this script afterwards.\n\n" ..
                        "Would you like to open the REAPER resource directory?",
    -- Main window & Header
    window_title = "Ulanzi D100H OSC Manager v1.6.1",
    header_title = "Ulanzi D100H Hardware Controller / REAPER OSC Bridge (v1.6.1)",
    header_subtitle = "Bidirectional OSC integration with rotary dial acceleration & hotkey suppression.",
    lang_label = "Language:",
    -- Tabs
    tab_mapping = "Hardware Mapping",
    tab_osc = "OSC & Bridge Status",
    tab_help = "Quick Start Guide",
    -- Presets
    presets_section = "Ergonomic Workflow Presets (v1.6.1):",
    preset_1 = "1 - Tracking & Recording",
    preset_2 = "2 - Editing & Arrangement",
    preset_3 = "3 - Mixing & Automation",
    preset_4 = "4 - Navigation, Markers & Zoom",
    preset_combo = "Load active preset",
    btn_apply_preset = "Apply & Save Preset",
    btn_reset_presets = "Reset to Default Presets",
    chk_left_handed = "Left-handed mode (mirror buttons 1–3 <-> 5–7)",
    lh_active_badge = "[Active: 1<->7, 2<->6, 3<->5 mirrored]",
    lh_mode_label = "Left-handed Mode",
    rh_mode_label = "Right-handed Layout",
    lh_short = "Left-handed",
    rh_short = "Right-handed",
    -- Dial Modes
    dial_mode_0 = "Timeline Scrubbing (/scrub)",
    dial_mode_1 = "Horizontal Zoom (/zoom/x)",
    dial_mode_2 = "Vertical Zoom (/zoom/y)",
    dial_mode_3 = "Selected Track Volume (/track/volume)",
    dial_mode_4 = "Selected Track Pan (/track/pan)",
    dial_mode_5 = "Horizontal Scroll (/scroll/x)",
    dial_mode_6 = "Custom REAPER Actions",
    -- Dial Section
    dial_section = "[Rotary Dial Configuration]",
    dial_rotate = "Rotate (F13/F14)",
    dial_left_action = "Left Action (Slow)",
    dial_right_action = "Right Action (Slow)",
    dial_shift_rotate = "Press + Rotate (F16/F17)",
    dial_press = "Dial Press (F15)",
    -- Buttons Section
    buttons_section = "[Hardware Buttons 1 to 7 (Single / Double / Triple Press = 21 Actions)]",
    buttons_orient_prefix = "Orientation: Buttons 1–3: Left | Button 4: Center [Tactile Bump] | Buttons 5–7: Right",
    buttons_orient_lh = "  (Left-handed mirroring ACTIVE)",
    buttons_orient_rh = "  (Right-handed Layout)",
    subtab_single = "Single Press (1x Click)",
    subtab_double = "Double Press (2x Click)",
    subtab_triple = "Triple Press (3x Click)",
    col_button = "Button",
    col_shortcut = "Hardware Shortcut",
    col_cmd_id = "Command ID",
    col_action_desc = "Action Description",
    col_test = "Test",
    btn_name_fmt = "Button %d",
    btn_name_anchor = "Button 4 *",
    btn_save_cfg = "Save Configuration",
    btn_export_table = "Export Ulanzi Studio Table",
    unassigned = "(Unassigned)",
    -- Banner
    banner_csurf_title = "[!] NOTICE: No UlanziD100H Control Surface configured in REAPER!",
    banner_csurf_body = "Under 'Options > Preferences > Control/OSC/web', no OSC device using the 'UlanziD100H' pattern config has been added yet.",
    banner_bind_title = "WARNING: REAPER Action Binding for UlanziD100H is disabled!",
    banner_bind_body = "Please open REAPER: Options > Preferences > Control/OSC/web > UlanziD100H > Edit and enable \"Allow binding messages to REAPER actions and FX learn\".",
    banner_bind_why = "Why is this important? Without this option, REAPER blocks all custom action commands (/action/<ID>) and SWS scripts and prevents direct OSC learn for plugins or actions.",
    btn_open_osc_prefs = "Open Control/OSC/web Settings",
    btn_reload_reaper_cfg = "Reload REAPER Config Now",
    -- Tab 2: OSC & Bridge
    sec_reaper_osc = "[Authoritative REAPER OSC Configuration (reaper.ini)]",
    osc_source_fmt = "Source: REAPER Control/OSC/web | Pattern: %s | Port: %d | Action Binding: ",
    bind_active = "Active (OK)",
    bind_inactive = "DISABLED (Warning!)",
    bind_ok_info = "OK: Action binding is active. All 21 button commands and rotary dial actions are processed directly.",
    sec_osc_pattern = "[REAPER OSC Pattern File Status]",
    osc_file_ok = "OK: 'OSC/UlanziD100H.ReaperOSC' is installed!",
    osc_file_missing = "MISSING: 'OSC/UlanziD100H.ReaperOSC' is not yet installed in REAPER!",
    path_label = "Path: ",
    btn_install_osc = "Generate / Update UlanziD100H.ReaperOSC",
    btn_open_reaper_prefs = "Open REAPER OSC Preferences",
    sec_net_acc = "[Network & Acceleration Parameters]",
    lbl_reaper_ip = "REAPER Host IP",
    lbl_osc_port = "OSC UDP Port (REAPER)",
    port_hint = "Note: Enter the exact same port in REAPER under Options > Preferences > Control/OSC/web > UlanziD100H > Local listen port.",
    btn_save_port_restart = "Save Port & Restart Bridge",
    chk_focus = "Only trigger hotkeys when REAPER is in foreground",
    chk_suppress = "Suppress hotkeys in OS (prevents system beeps)",
    lbl_accel_curve = "Rotary Dial Acceleration Curve:",
    lbl_fast_mult = "Fast Multiplier",
    lbl_med_mult = "Medium Multiplier",
    btn_copy_config_json = "Copy Bridge config.json to Clipboard",
    sec_bridge_proc = "[Python OSC Bridge Process & Autostart]",
    lbl_bridge_path = "Path to bridge.py",
    btn_find_path = "Find Path",
    btn_auto_detect = "Auto-Detect",
    dlg_select_bridge = "Select bridge.py",
    dlg_select_python_win = "Select pythonw.exe",
    dlg_select_python_mac = "Select python3",
    lbl_python_path_win = "Path to pythonw.exe",
    lbl_python_path_mac = "Path to python3",
    btn_find_python = "Find Python",
    bridge_running_fmt = "● Bridge Status: RUNNING (PID %d)",
    bridge_stopped = "○ Bridge Status: STOPPED (Inactive)",
    btn_start_bridge = "Start / Restart Bridge Now",
    btn_stop_bridge = "Stop Bridge Now",
    btn_check_status = "Check Status",
    btn_live_monitor = "Open Live Monitor & Test Mode (Console)",
    btn_osc_monitor = "Open REAPER OSC Monitor (Listen)",
    lbl_diag = "Diagnostics & Launch Command:",
    no_cmd_yet = "(No launch command issued yet)",
    no_msg = "No message",
    status_prefix = "Status: ",
    last_crash_prefix = "⚠️ Last Error (bridge_crash.log): ",
    chk_autostart = "Auto-start Bridge with REAPER (__startup.lua)",
    autostart_on_hint = "Active: REAPER automatically starts the Bridge in the background on launch.",
    autostart_off_hint = "Inactive: Bridge must be started manually or via an external script.",
    -- Tab 3: Help
    help_title = "Step-by-Step Setup:",
    help_step_1 = "1. In the 'OSC & Bridge Status' tab, click 'Generate / Update UlanziD100H.ReaperOSC'.",
    help_step_2 = "2. Open Preferences > Control/OSC/web > Add > Mode 'OSC (Open Sound Control)'.",
    help_step_3 = "3. Select 'UlanziD100H' as Pattern config, set port 8000, and enable Action Binding.",
    help_step_4 = "4. In Ulanzi Studio, assign the F13-F24 shortcuts to each button (see Export Table).",
    help_step_5 = "5. Enable 'Auto-start Bridge with REAPER' in the 'OSC & Bridge Status' tab (or start it manually).",
    help_step_6_win = "6. Done! Whenever REAPER is focused, the D100H responds with zero latency.",
    help_step_6_mac = "6. macOS Note: Grant Accessibility permissions to Python/Terminal in 'System Settings > Privacy & Security > Accessibility'.",
    -- Status bar & Modals
    ready_msg = "Ready. Customize mappings as desired and save your configuration.",
    modal_export_title = "Ulanzi Studio Export",
    modal_export_desc = "Keyboard shortcut mapping table for Ulanzi Studio:",
    btn_copy_clipboard = "Copy to Clipboard",
    btn_close = "Close",
    -- Status messages
    st_ini_loaded = "reaper.ini loaded: Port %d (%s), Action Binding: %s",
    st_ini_active = "Active",
    st_ini_disabled = "DISABLED!",
    st_ini_not_found = "Notice: No UlanziD100H OSC Control Surface found in reaper.ini.",
    st_migrated = "Legacy config (< v1.4.0) automatically migrated to ergonomic layout!",
    st_saved = "Configuration, layout (%s) & bridge/config.json saved!",
    st_osc_write_err = "Error writing file: %s",
    st_osc_installed = "UlanziD100H.ReaperOSC successfully installed in OSC/!",
    st_bridge_not_found = "ERROR: bridge.py path not found! Please enter manually.",
    st_bridge_already_running = "Bridge is already running (PID %d).",
    st_bridge_started = "Bridge started successfully! (PID %d)",
    st_bridge_exited = "Bridge exited: %s",
    st_bridge_start_sent = "Bridge launch command sent. Checking status...",
    st_bridge_stopped_pid = "Bridge (PID %s) stopped successfully.",
    st_bridge_none_active = "No active Bridge found.",
    st_live_monitor_started = "Live Monitor console window started!",
    st_autostart_on = "Autostart enabled in __startup.lua!",
    st_autostart_off = "Autostart disabled in __startup.lua.",
    st_autostart_err = "ERROR: Could not write __startup.lua!",
    st_preset_applied = "Preset applied & saved: %s [%s]",
    st_reset_done = "Reset to default presets (v1.6.0: 1 - Tracking & Recording)!",
    st_config_copied = "config.json copied to clipboard!",
    st_bridge_found = "Bridge path found: %s",
    st_bridge_auto_fail = "Could not auto-detect bridge.py.",
    st_python_found = "Python found: %s",
    st_table_copied = "Ulanzi Studio table copied to clipboard!",
    st_lang_changed = "Language switched to: English (EN)",
    -- Export Table
    exp_header = " ULANZI STUDIO HOTKEY MAPPING FOR ULANZI D100H (26 INPUTS / %s)",
    exp_col_input = "D100H Hardware Input",
    exp_col_hotkey = "Keyboard Shortcut",
    exp_col_func = "REAPER Function / OSC",
    exp_sec_dial = "[1. ROTARY DIAL (5 ACTIONS)]",
    exp_dial_left = "Dial Left (Rotate CCW)",
    exp_dial_right = "Dial Right (Rotate CW)",
    exp_dial_press = "Dial Press (Click)",
    exp_dial_s_left = "Dial Press + Rotate Left",
    exp_dial_s_right = "Dial Press + Rotate Right",
    exp_sec_single = "[2. BUTTONS 1-7: SINGLE PRESS / 1x CLICK (7 ACTIONS)]",
    exp_sec_double = "[3. BUTTONS 1-7: DOUBLE PRESS / 2x CLICK (7 ACTIONS)]",
    exp_sec_triple = "[4. BUTTONS 1-7: TRIPLE PRESS / 3x CLICK (7 ACTIONS)]",
    exp_note_title = "\nNote for Ulanzi Studio:",
    exp_note_1 = "1. In Ulanzi Studio, select the trigger type (Single, Double, Triple) for each button.",
    exp_note_2 = "2. Assign the keyboard shortcut listed above to each trigger.",
    exp_note_3_win = "3. Start the Python Bridge in the background (Autostart or start_bridge_windows.bat).",
    exp_note_3_mac = "3. Start the Python Bridge in the background (Autostart or start_bridge_macos.command)."
  }
}

local function T(key, ...)
  local tbl = I18N[ui_lang] or I18N.DE
  local val = tbl[key] or I18N.DE[key] or key
  if select("#", ...) > 0 then
    return string.format(val, ...)
  end
  return val
end

local function set_ui_lang(lang)
  if lang ~= "DE" and lang ~= "EN" then return end
  ui_lang = lang
  reaper.SetExtState("UlanziD100H_OSC", "ui_lang", lang, true)
end

local function get_dial_modes()
  return {
    T("dial_mode_0"),
    T("dial_mode_1"),
    T("dial_mode_2"),
    T("dial_mode_3"),
    T("dial_mode_4"),
    T("dial_mode_5"),
    T("dial_mode_6")
  }
end

local function get_preset_display_name(idx)
  return T("preset_" .. tostring(idx))
end

-- ------------------------------------------------------------------------------
-- 1. ReaImGui Abhängigkeitsprüfung mit detailliertem Fallback
-- ------------------------------------------------------------------------------
if not reaper.ImGui_CreateContext then
  local ret = reaper.MB(T("imgui_missing_msg"), T("imgui_missing_title"), 4)
  if ret == 6 then
    local res_path = reaper.GetResourcePath()
    if IS_WINDOWS then
      os.execute('explorer "' .. res_path .. '"')
    else
      os.execute('open "' .. res_path .. '"')
    end
  end
  return
end

-- ------------------------------------------------------------------------------
-- 2. Eingebetteter, schlanker JSON-Parser & Serializer (keine Abhängigkeiten)
-- ------------------------------------------------------------------------------
local JSON = {}

function JSON.stringify(val, indent)
  indent = indent or ""
  local next_indent = indent .. "  "
  local t = type(val)
  if t == "nil" then
    return "null"
  elseif t == "boolean" then
    return val and "true" or "false"
  elseif t == "number" then
    return tostring(val)
  elseif t == "string" then
    return string.format("%q", val):gsub("\\\n", "\\n")
  elseif t == "table" then
    -- Prüfe, ob Array oder Dictionary
    local is_array = true
    local count = 0
    for k, _ in pairs(val) do
      count = count + 1
      if type(k) ~= "number" or k <= 0 or math.floor(k) ~= k then
        is_array = false
      end
    end
    if is_array and count > 0 then
      local parts = {}
      for i = 1, #val do
        table.insert(parts, next_indent .. JSON.stringify(val[i], next_indent))
      end
      return "[\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "]"
    elseif count == 0 then
      return "{}"
    else
      local parts = {}
      -- Alphabetisch sortieren für reproduzierbaren Output
      local keys = {}
      for k, _ in pairs(val) do table.insert(keys, tostring(k)) end
      table.sort(keys)
      for _, k in ipairs(keys) do
        local v = val[k]
        if v == nil then v = val[tonumber(k)] end
        table.insert(parts, next_indent .. string.format("%q", k) .. ": " .. JSON.stringify(v, next_indent))
      end
      return "{\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "}"
    end
  end
  return "null"
end

function JSON.parse(str)
  if not str or str == "" then return nil end
  -- Schlanker, sicherer Decoder für JSON-Daten
  local pos = 1
  local function skip_whitespace()
    while pos <= #str do
      local c = str:sub(pos, pos)
      if c == " " or c == "\t" or c == "\r" or c == "\n" then
        pos = pos + 1
      else
        break
      end
    end
  end

  local parse_value

  local function parse_string()
    pos = pos + 1 -- skip opening quote
    local start_pos = pos
    local result = {}
    while pos <= #str do
      local c = str:sub(pos, pos)
      if c == '"' then
        pos = pos + 1
        return table.concat(result)
      elseif c == '\\' then
        pos = pos + 1
        local esc = str:sub(pos, pos)
        if esc == 'n' then table.insert(result, "\n")
        elseif esc == 'r' then table.insert(result, "\r")
        elseif esc == 't' then table.insert(result, "\t")
        elseif esc == '"' then table.insert(result, '"')
        elseif esc == '\\' then table.insert(result, '\\')
        else table.insert(result, esc) end
        pos = pos + 1
      else
        table.insert(result, c)
        pos = pos + 1
      end
    end
    return table.concat(result)
  end

  local function parse_number()
    local start_pos = pos
    if str:sub(pos, pos) == '-' then pos = pos + 1 end
    while pos <= #str do
      local c = str:sub(pos, pos)
      if (c >= '0' and c <= '9') or c == '.' or c == 'e' or c == 'E' or c == '+' or c == '-' then
        pos = pos + 1
      else
        break
      end
    end
    local num_str = str:sub(start_pos, pos - 1)
    return tonumber(num_str) or 0
  end

  local function parse_array()
    pos = pos + 1 -- skip '['
    local arr = {}
    skip_whitespace()
    if str:sub(pos, pos) == ']' then
      pos = pos + 1
      return arr
    end
    while pos <= #str do
      skip_whitespace()
      table.insert(arr, parse_value())
      skip_whitespace()
      local c = str:sub(pos, pos)
      if c == ']' then
        pos = pos + 1
        return arr
      elseif c == ',' then
        pos = pos + 1
      else
        break
      end
    end
    return arr
  end

  local function parse_object()
    pos = pos + 1 -- skip '{'
    local obj = {}
    skip_whitespace()
    if str:sub(pos, pos) == '}' then
      pos = pos + 1
      return obj
    end
    while pos <= #str do
      skip_whitespace()
      if str:sub(pos, pos) ~= '"' then break end
      local key = parse_string()
      skip_whitespace()
      if str:sub(pos, pos) == ':' then
        pos = pos + 1
      end
      skip_whitespace()
      local val = parse_value()
      obj[key] = val
      skip_whitespace()
      local c = str:sub(pos, pos)
      if c == '}' then
        pos = pos + 1
        return obj
      elseif c == ',' then
        pos = pos + 1
      else
        break
      end
    end
    return obj
  end

  function parse_value()
    skip_whitespace()
    if pos > #str then return nil end
    local c = str:sub(pos, pos)
    if c == '"' then
      return parse_string()
    elseif c == '{' then
      return parse_object()
    elseif c == '[' then
      return parse_array()
    elseif c == 't' and str:sub(pos, pos + 3) == "true" then
      pos = pos + 4
      return true
    elseif c == 'f' and str:sub(pos, pos + 4) == "false" then
      pos = pos + 5
      return false
    elseif c == 'n' and str:sub(pos, pos + 3) == "null" then
      pos = pos + 4
      return nil
    elseif (c >= '0' and c <= '9') or c == '-' then
      return parse_number()
    else
      pos = pos + 1
      return nil
    end
  end

  return parse_value()
end

-- ------------------------------------------------------------------------------
-- 3. Preset-Datenbank & Standardkonfiguration (v1.4.0 - Ergonomisches Layout)
-- ------------------------------------------------------------------------------
local DIAL_MODES = {
  "Timeline Scrubbing (/scrub)",
  "Horizontaler Zoom (/zoom/x)",
  "Vertikaler Zoom (/zoom/y)",
  "Lautstärke gewählter Track (/track/volume)",
  "Panorama gewählter Track (/track/pan)",
  "Horizontal Scroll (/scroll/x)",
  "Benutzerdefinierte REAPER-Actions"
}

local DEFAULT_CONFIG = {
  network = {
    reaper_ip = "127.0.0.1",
    reaper_port = 8000,
    client_port = 9000
  },
  behavior = {
    require_reaper_focus = true,
    suppress_hotkeys = true,
    use_native_windows_hook = true,
    auto_exit_with_reaper = true
  },
  acceleration = {
    enabled = true,
    fast_threshold_ms = 45,
    medium_threshold_ms = 110,
    fast_multiplier = 5.0,
    medium_multiplier = 2.5,
    slow_multiplier = 1.0
  },
  dial = {
    mode_idx = 0, -- 0: Scrub, 1: Zoom X, 2: Zoom Y, 3: Vol, 4: Pan, 5: Scroll X, 6: Actions
    action_left_slow = 40140,  -- View: Scroll view left
    action_left_fast = 40142,  -- View: Scroll view left (fast)
    action_right_slow = 40141, -- View: Scroll view right
    action_right_fast = 40143, -- View: Scroll view right (fast)
    press_action = 40297,      -- Track: Unselect all tracks
    press_desc = "Track: Unselect all tracks"
  },
  dial_shift = {
    mode_idx = 1, -- Default: Horizontal Zoom (ZOOM_X) bei gedrücktem Dial
    action_left_slow = 1011,
    action_left_fast = 1011,
    action_right_slow = 1012,
    action_right_fast = 1012
  },
  -- Standard: Profil 1 (Tracking & Aufnahme, Rechtshänder-Layout, Taste 4 = Taststeg-Anker)
  buttons = {
    [1] = {
      single = { action = 40172, desc = "Markers: Go to previous marker/project start" },
      double = { action = 40042, desc = "Transport: Go to start of project" },
      triple = { action = 40222, desc = "Loop points: Set start point" }
    },
    [2] = {
      single = { action = 40173, desc = "Markers: Go to next marker/project end" },
      double = { action = 40043, desc = "Transport: Go to end of project" },
      triple = { action = 40223, desc = "Loop points: Set end point" }
    },
    [3] = {
      single = { action = 41819, desc = "Pre-roll: Toggle pre-roll before recording" },
      double = { action = 40364, desc = "Options: Toggle metronome" },
      triple = { action = 1134,  desc = "Transport: Tap tempo" }
    },
    [4] = {
      single = { action = 40044, desc = "Transport: Play/stop" },
      double = { action = 40042, desc = "Transport: Go to start of project" },
      triple = { action = 1068,  desc = "Transport: Toggle repeat" }
    },
    [5] = {
      single = { action = 1013,  desc = "Transport: Record" },
      double = { action = 40252, desc = "Record: Set record mode to selected item auto-punch" },
      triple = { action = 40666, desc = "Record: Start new files during recording" }
    },
    [6] = {
      single = { action = 9,     desc = "Track: Toggle record arm for selected tracks" },
      double = { action = 40495, desc = "Track: Cycle track record monitor" },
      triple = { action = 40364, desc = "Options: Toggle metronome" }
    },
    [7] = {
      single = { action = 40157, desc = "Markers: Insert marker at current position" },
      double = { action = 40171, desc = "Markers: Insert and/or edit marker at current position" },
      triple = { action = 40174, desc = "Markers: Insert region from time selection" }
    }
  }
}

-- Vier praxiserprobte ergonomische Workflow-Presets (Basis: Rechtshänder-Layout, Taste 4 = Taststeg)
local PRESETS = {
  {
    name = "1 - Tracking & Aufnahme",
    dial_mode = 0,  -- Timeline Scrub
    shift_mode = 1, -- Horizontal Zoom (ZOOM_X)
    dial_press = 40297,
    buttons = {
      [1] = {
        single = { action = 40172, desc = "Markers: Go to previous marker/project start" },
        double = { action = 40042, desc = "Transport: Go to start of project" },
        triple = { action = 40222, desc = "Loop points: Set start point" }
      },
      [2] = {
        single = { action = 40173, desc = "Markers: Go to next marker/project end" },
        double = { action = 40043, desc = "Transport: Go to end of project" },
        triple = { action = 40223, desc = "Loop points: Set end point" }
      },
      [3] = {
        single = { action = 41819, desc = "Pre-roll: Toggle pre-roll before recording" },
        double = { action = 40364, desc = "Options: Toggle metronome" },
        triple = { action = 1134,  desc = "Transport: Tap tempo" }
      },
      [4] = {
        single = { action = 40044, desc = "Transport: Play/stop" },
        double = { action = 40042, desc = "Transport: Go to start of project" },
        triple = { action = 1068,  desc = "Transport: Toggle repeat" }
      },
      [5] = {
        single = { action = 1013,  desc = "Transport: Record" },
        double = { action = 40252, desc = "Record: Set record mode to selected item auto-punch" },
        triple = { action = 40666, desc = "Record: Start new files during recording" }
      },
      [6] = {
        single = { action = 9,     desc = "Track: Toggle record arm for selected tracks" },
        double = { action = 40495, desc = "Track: Cycle track record monitor" },
        triple = { action = 40364, desc = "Options: Toggle metronome" }
      },
      [7] = {
        single = { action = 40157, desc = "Markers: Insert marker at current position" },
        double = { action = 40171, desc = "Markers: Insert and/or edit marker at current position" },
        triple = { action = 40174, desc = "Markers: Insert region from time selection" }
      }
    }
  },
  {
    name = "2 - Schnitt & Arrangement (Editing)",
    dial_mode = 0,  -- Feines Timeline Scrubbing (SCRUB)
    shift_mode = 1, -- Horizontal Zoom (ZOOM_X)
    dial_press = 40297,
    buttons = {
      [1] = {
        single = { action = 40006, desc = "Item: Remove items" },
        double = { action = 40311, desc = "Time selection: Remove contents of time selection - moving later items" },
        triple = { action = 40175, desc = "Item properties: Toggle mute" }
      },
      [2] = {
        single = { action = 40528, desc = "Item: Select item under mouse cursor" },
        double = { action = 40421, desc = "Item: Select all items in track" },
        triple = { action = 40032, desc = "Item grouping: Group items" }
      },
      [3] = {
        single = { action = 1157,  desc = "Options: Toggle snapping" },
        double = { action = 40783, desc = "Grid: Adjust by 1/2" },
        triple = { action = 40786, desc = "Grid: Adjust by 2" }
      },
      [4] = {
        single = { action = 40012, desc = "Item: Split items at edit or play cursor" },
        double = { action = 40548, desc = "Item: Heal splits in items" },
        triple = { action = 40760, desc = "Item: Dynamic split items..." }
      },
      [5] = {
        single = { action = 40029, desc = "Edit: Undo" },
        double = { action = 40030, desc = "Edit: Redo" },
        triple = { action = 40072, desc = "View: Show undo history" }
      },
      [6] = {
        single = { action = 41305, desc = "Item edit: Trim left edge of item to edit cursor" },
        double = { action = 40509, desc = "Item: Fade items in to cursor" },
        triple = { action = 1155,  desc = "Options: Cycle ripple editing mode" }
      },
      [7] = {
        single = { action = 41311, desc = "Item edit: Trim right edge of item to edit cursor" },
        double = { action = 40510, desc = "Item: Fade items out from cursor" },
        triple = { action = 41059, desc = "Item: Crossfade any overlapping items" }
      }
    }
  },
  {
    name = "3 - Mixing & Automation",
    dial_mode = 3,  -- Selected Track Volume (TRACK_VOLUME)
    shift_mode = 4, -- Selected Track Pan (TRACK_PAN)
    dial_press = 40297,
    buttons = {
      [1] = {
        single = { action = 40286, desc = "Track: Go to previous track" },
        double = { action = 40505, desc = "Track: Select last touched track" },
        triple = { action = 40291, desc = "Track: View FX chain for current/last touched track" }
      },
      [2] = {
        single = { action = 40111, desc = "View: Zoom in vertical" },
        double = { action = 40727, desc = "View: Minimize all tracks" },
        triple = { action = 40113, desc = "View: Toggle track zoom to maximum height" }
      },
      [3] = {
        single = { action = 40112, desc = "View: Zoom out vertical" },
        double = { action = 40031, desc = "View: Zoom time selection" },
        triple = { action = 40295, desc = "View: Zoom out project" }
      },
      [4] = {
        single = { action = 7,     desc = "Track: Toggle solo for selected tracks" },
        double = { action = 40340, desc = "Track: Unsolo all tracks" },
        triple = { action = 40745, desc = "Options: Solo in front" }
      },
      [5] = {
        single = { action = 6,     desc = "Track: Toggle mute for selected tracks" },
        double = { action = 40339, desc = "Track: Unmute all tracks" },
        triple = { action = 10,    desc = "Track: Toggle phase for selected tracks" }
      },
      [6] = {
        single = { action = 40402, desc = "Track: Set track automation mode to touch" },
        double = { action = 40406, desc = "Track: Toggle track volume envelope visible" },
        triple = { action = 8,     desc = "Track: Toggle FX bypass for selected tracks" }
      },
      [7] = {
        single = { action = 40285, desc = "Track: Go to next track" },
        double = { action = 40297, desc = "Track: Unselect all tracks" },
        triple = { action = 40078, desc = "View: Toggle mixer visible" }
      }
    }
  },
  {
    name = "4 - Navigation, Marker & Zoom",
    dial_mode = 5,  -- Horizontal Scroll (SCROLL_X)
    shift_mode = 1, -- Horizontal Zoom (ZOOM_X)
    dial_press = 40297,
    buttons = {
      [1] = {
        single = { action = 40172, desc = "Markers: Go to previous marker/project start" },
        double = { action = 41762, desc = "Regions: Go to previous region" },
        triple = { action = 40157, desc = "Markers: Insert marker at current position" }
      },
      [2] = {
        single = { action = 1011,  desc = "View: Zoom out horizontal" },
        double = { action = 40848, desc = "View: Restore previous zoom level" },
        triple = { action = 40849, desc = "View: Restore next zoom level" }
      },
      [3] = {
        single = { action = 40112, desc = "View: Zoom out vertical" },
        double = { action = 40020, desc = "Time selection: Remove time selection and loop points" },
        triple = { action = 40290, desc = "Time selection: Set time selection to items" }
      },
      [4] = {
        single = { action = 40044, desc = "Transport: Play/stop" },
        double = { action = 40073, desc = "Transport: Play/pause" },
        triple = { action = 40317, desc = "Transport: Play - skip time selection" }
      },
      [5] = {
        single = { action = 40173, desc = "Markers: Go to next marker/project end" },
        double = { action = 41761, desc = "Regions: Go to next region after current region finishes playing" },
        triple = { action = 40326, desc = "View: Show region/marker manager window" }
      },
      [6] = {
        single = { action = 1012,  desc = "View: Zoom in horizontal" },
        double = { action = 40031, desc = "View: Zoom time selection" },
        triple = { action = 40295, desc = "View: Zoom out project" }
      },
      [7] = {
        single = { action = 40111, desc = "View: Zoom in vertical" },
        double = { action = 40113, desc = "View: Toggle track zoom to maximum height" },
        triple = { action = 40727, desc = "View: Minimize all tracks" }
      }
    }
  }
}

-- ------------------------------------------------------------------------------
-- 4. Statusvariablen & Dateipfade
-- ------------------------------------------------------------------------------
local state = {
  config = nil,
  osc_port = 8000,
  status_msg = "",
  status_color = 0x55FF55FF,
  osc_file_exists = false,
  osc_file_path = "",
  osc_file_time = "",
  search_filter = "",
  selected_button_for_assign = 1,
  export_modal_open = false,
  preset_selected = 0,
  left_handed = false,
  bridge_script_path = "",
  python_path = "",
  bridge_last_cmd = "",
  bridge_last_status = "",
  bridge_last_log = "",
  bridge_last_crash = nil,
  bridge_running = false,
  bridge_pid = nil,
  autostart_enabled = false,
  reaper_csurf_found = false,
  reaper_allow_binding = false,
  reaper_listen_port = nil,
  reaper_device_name = "",
  reaper_pattern_file = "",
  reaper_device_ip = "",
  reaper_device_port = 0,
  reaper_ini_key = ""
}

local save_osc_port_and_sync
local ConfigSync
local sync_from_reaper_ini
local start_bridge_manual
local check_bridge_status
local build_bridge_json_table
local sync_full_bridge_config

local function normalize_path(path)
  if not path then return "" end
  return path:gsub("\\", "/")
end

local function file_exists(p)
  if not p or p == "" then return false end
  local f = io.open(p, "r")
  if f then f:close() return true end
  return false
end

local function get_directory(path)
  if not path then return "" end
  return path:match("^(.*)[/\\].*") or ""
end

local function deep_copy(orig)
  local copy
  if type(orig) == 'table' then
    copy = {}
    for k, v in next, orig, nil do copy[deep_copy(k)] = deep_copy(v) end
    setmetatable(copy, deep_copy(getmetatable(orig)))
  else
    copy = orig
  end
  return copy
end

local function get_config_sync()
  if ConfigSync then return ConfigSync end
  local src = debug.getinfo(1, "S").source
  if src and src:sub(1, 1) == "@" then
    local d = get_directory(src:sub(2))
    local cand = {
      d .. "/FK_UlanziD100H_ConfigSync.lua",
      reaper.GetResourcePath() .. "/Scripts/FK_UlanziD100H_ConfigSync.lua"
    }
    for _, c in ipairs(cand) do
      if file_exists(c) then
        local ok, mod = pcall(dofile, c)
        if ok and type(mod) == "table" and mod.read_reaper_ini then
          ConfigSync = mod
          return ConfigSync
        end
      end
    end
  end
  return nil
end

local function open_reaper_control_prefs()
  if reaper.ViewPrefs then
    local ok = pcall(function() reaper.ViewPrefs(0, "Control/OSC/web") end)
    if not ok then
      pcall(function() reaper.ViewPrefs(0, "Control") end)
    end
  else
    reaper.Main_OnCommand(40016, 0) -- Options: Show preferences...
  end
end

sync_from_reaper_ini = function(restart_if_needed)
  local cs = get_config_sync()
  local ini_res = nil
  if cs then
    local sync_res = cs.sync_configuration(state.bridge_script_path)
    ini_res = sync_res.ini_info
    if sync_res.effective_port then
      state.osc_port = sync_res.effective_port
      if state.config and state.config.network then
        state.config.network.reaper_port = sync_res.effective_port
      end
    end
  end

  if ini_res and ini_res.found then
    state.reaper_csurf_found = true
    state.reaper_allow_binding = ini_res.allow_binding
    state.reaper_listen_port = ini_res.listen_port
    state.reaper_device_name = ini_res.device_name
    state.reaper_pattern_file = ini_res.pattern_file
    state.reaper_device_ip = ini_res.device_ip
    state.reaper_device_port = ini_res.device_port
    state.reaper_ini_key = ini_res.key
    state.status_msg = T("st_ini_loaded",
      state.osc_port, ini_res.key, ini_res.allow_binding and T("st_ini_active") or T("st_ini_disabled"))
    state.status_color = ini_res.allow_binding and 0x55FF55FF or 0xFFA500FF
  else
    state.reaper_csurf_found = false
    state.reaper_allow_binding = false
    state.reaper_listen_port = nil
    state.status_msg = T("st_ini_not_found")
    state.status_color = 0xFFA500FF
  end

  if restart_if_needed and start_bridge_manual then
    check_bridge_status(true)
    if state.bridge_running then
      start_bridge_manual(true)
    end
  end
end

-- Spiegelt Hardware-Tasten für Linkshänder-Modus (1<->7, 2<->6, 3<->5; Taste 4 bleibt Mitte/Taststeg)
local function mirror_buttons(buttons_tbl)
  if not buttons_tbl then return end
  local pairs_to_swap = { {1, 7}, {2, 6}, {3, 5} }
  for _, pair in ipairs(pairs_to_swap) do
    local a, b = pair[1], pair[2]
    local tmp = deep_copy(buttons_tbl[a])
    buttons_tbl[a] = deep_copy(buttons_tbl[b])
    buttons_tbl[b] = tmp
  end
end

-- Lade gespeicherte Konfiguration aus REAPER ExtState oder Default (mit v1.4-Schema-Migration)
local CONFIG_SCHEMA_VERSION = "1.4.0"

local function load_configuration()
  state.left_handed = (reaper.GetExtState("UlanziD100H_OSC", "left_handed") == "1")
  local saved_preset = tonumber(reaper.GetExtState("UlanziD100H_OSC", "active_preset"))
  if saved_preset and saved_preset >= 0 and saved_preset < #PRESETS then
    state.preset_selected = saved_preset
  end
  sync_from_reaper_ini(false)
  local ext_port = tonumber(reaper.GetExtState("UlanziD100H_OSC", "osc_port"))
  if not state.reaper_csurf_found then
    if ext_port and ext_port >= 1024 and ext_port <= 65535 then
      state.osc_port = ext_port
    else
      state.osc_port = 8000
    end
  end

  local saved_schema = reaper.GetExtState("UlanziD100H_OSC", "ConfigSchemaVersion")
  local ext = reaper.GetExtState("UlanziD100H_OSC", "MappingConfig")
  if ext and ext ~= "" and saved_schema == CONFIG_SCHEMA_VERSION then
    local parsed = JSON.parse(ext)
    if parsed and parsed.buttons then
      state.config = parsed
      if state.config.network then
        state.config.network.reaper_port = state.osc_port
      end
      return
    end
  end

  -- Keine gültige v1.4-Config vorhanden (oder veraltete Config < v1.4.0 aus ExtState):
  -- Automatische Migration auf neues ergonomisches Layout (Profil 1: Tracking & Aufnahme)
  local keep_ip = "127.0.0.1"
  if ext and ext ~= "" then
    local old_parsed = JSON.parse(ext)
    if old_parsed and old_parsed.network and old_parsed.network.reaper_ip and old_parsed.network.reaper_ip ~= "" then
      keep_ip = old_parsed.network.reaper_ip
    end
  end

  state.config = deep_copy(DEFAULT_CONFIG)
  state.config.network.reaper_ip = keep_ip
  state.config.network.reaper_port = state.osc_port
  state.preset_selected = 0
  if state.left_handed then
    mirror_buttons(state.config.buttons)
  end

  -- Neue Config sofort persistent in ExtState & bridge/config.json sichern
  reaper.SetExtState("UlanziD100H_OSC", "ConfigSchemaVersion", CONFIG_SCHEMA_VERSION, true)
  reaper.SetExtState("UlanziD100H_OSC", "MappingConfig", JSON.stringify(state.config, ""), true)
  reaper.SetExtState("UlanziD100H_OSC", "active_preset", "0", true)
  if sync_full_bridge_config then
    sync_full_bridge_config()
  end
  if ext and ext ~= "" and saved_schema ~= CONFIG_SCHEMA_VERSION then
    state.status_msg = T("st_migrated")
    state.status_color = 0x55FF55FF
  end
end

local function save_configuration()
  if state.config and state.config.network then
    state.config.network.reaper_port = state.osc_port
  end
  local json_str = JSON.stringify(state.config, "")
  reaper.SetExtState("UlanziD100H_OSC", "ConfigSchemaVersion", CONFIG_SCHEMA_VERSION, true)
  reaper.SetExtState("UlanziD100H_OSC", "MappingConfig", json_str, true)
  reaper.SetExtState("UlanziD100H_OSC", "left_handed", state.left_handed and "1" or "0", true)
  reaper.SetExtState("UlanziD100H_OSC", "active_preset", tostring(state.preset_selected or 0), true)
  reaper.SetExtState("UlanziD100H_OSC", "osc_port", tostring(state.osc_port), true)

  if sync_full_bridge_config then
    sync_full_bridge_config()
  elseif save_osc_port_and_sync then
    save_osc_port_and_sync(state.osc_port)
  end
  state.status_msg = T("st_saved", state.left_handed and T("lh_short") or T("rh_short"))
  state.status_color = 0x55FF55FF
end

-- Prüfe OSC-Patterndatei in REAPER
local function check_osc_file_status()
  local res_path = reaper.GetResourcePath()
  state.osc_file_path = res_path .. "/OSC/UlanziD100H.ReaperOSC"
  local f = io.open(state.osc_file_path, "r")
  if f then
    state.osc_file_exists = true
    f:close()
  else
    state.osc_file_exists = false
  end
end

-- Erzeuge bzw. aktualisiere die .ReaperOSC Datei
local function install_osc_pattern_file()
  local res_path = reaper.GetResourcePath()
  local osc_dir = res_path .. "/OSC"
  reaper.RecursiveCreateDirectory(osc_dir, 0)
  
  local target_path = osc_dir .. "/UlanziD100H.ReaperOSC"
  
  -- 1. Versuche zuerst die kanonische Quelldatei aus dem Paket zu lesen
  local content = nil
  local src = debug.getinfo(1, "S").source
  if src and src:sub(1, 1) == "@" then
    local d = get_directory(src:sub(2))
    local cand_paths = {
      d .. "/../OSC/UlanziD100H.ReaperOSC",
      d .. "/OSC/UlanziD100H.ReaperOSC",
      res_path .. "/Data/OSC/UlanziD100H.ReaperOSC"
    }
    for _, cp in ipairs(cand_paths) do
      if file_exists(cp) then
        local cf = io.open(cp, "r")
        if cf then
          content = cf:read("*a")
          cf:close()
          break
        end
      end
    end
  end

  -- 2. Fallback: Kanonisches Template (garantiert mit ZOOM_X und @ als letztem Pfadsegment)
  if not content or content == "" then
    content = [[# ==============================================================================
# Dateipfad: OSC/UlanziD100H.ReaperOSC
# Zweck:     REAPER OSC Pattern-Konfigurationsdatei für Ulanzi D100H Controller
# Version:   1.6.0
# Generiert: ]] .. os.date("%Y-%m-%d %H:%M:%S") .. [[
# ==============================================================================

DEVICE_TRACK_COUNT 0
DEVICE_SEND_COUNT 0
DEVICE_RECEIVE_COUNT 0
DEVICE_FX_COUNT 0
DEVICE_FX_PARAM_COUNT 0
DEVICE_MARKER_COUNT 0
DEVICE_REGION_COUNT 0

# 1. Transport-Steuerung
PLAY            t/play          b/play          t/ulanzi/button/play
STOP            t/stop          b/stop          t/ulanzi/button/stop
RECORD          t/record        b/record        t/ulanzi/button/record
PAUSE           t/pause         b/pause         t/ulanzi/button/pause
REPEAT          t/repeat        b/repeat        t/ulanzi/button/repeat

# 2. Timeline-Scrubbing & Navigation (Rotary mit Beschleunigung)
SCRUB           r/scrub         r/ulanzi/dial/step      r/ulanzi/dial/scrub     r/ulanzi/dial/jog       r/jog

# 3. Zoom-Steuerung (Horizontal & Vertikal, nur r/ erlaubt)
ZOOM_X          r/zoom/x        r/ulanzi/dial/zoom_x
ZOOM_Y          r/zoom/y        r/ulanzi/dial/zoom_y

# 4. Timeline-Scrollen (nur r/ erlaubt)
SCROLL_X        r/scroll/x      r/ulanzi/dial/scroll_x
SCROLL_Y        r/scroll/y      r/ulanzi/dial/scroll_y

# 5. Ausgewählter Track (Volume, Pan, Mute, Solo, Rec-Arm)
TRACK_VOLUME    n/track/volume  r/track/volume  r/ulanzi/dial/volume
TRACK_PAN       n/track/pan     r/track/pan     r/ulanzi/dial/pan
TRACK_MUTE      t/track/mute    b/track/mute
TRACK_SOLO      t/track/solo    b/track/solo
TRACK_REC_ARM   t/track/recarm  b/track/recarm

# 6. Universelle REAPER Action-Trigger (@ immer als letztes Pfad-Segment!)
ACTION          t/action/@      s/action/str    t/ulanzi/action/@       t/ulanzi/button/@       t/ulanzi/button/single/@        t/ulanzi/button/double/@        t/ulanzi/button/triple/@
]]
  end

  -- Sicherheits-Sanitizing: Verhindert versehentliche Tippfehler
  content = content:gsub("TOOM_X", "ZOOM_X"):gsub("TOOM_Y", "ZOOM_Y")

  local f = io.open(target_path, "w")
  if not f then
    state.status_msg = T("st_osc_write_err", target_path)
    state.status_color = 0xFF5555FF
    return false
  end

  f:write(content)
  f:close()
  check_osc_file_status()
  state.status_msg = T("st_osc_installed")
  state.status_color = 0x55FF55FF
  return true
end

-- ------------------------------------------------------------------------------
-- Plattform-sicherer Dateiauswahl-Dialog (JS_ReaScriptAPI -> nativer REAPER-Dialog)
-- ------------------------------------------------------------------------------
local function to_os_path(path)
  if not path or path == "" then return "" end
  if IS_WINDOWS then
    return path:gsub("/", "\\")
  end
  return path:gsub("\\", "/")
end

local function dir_exists(dir_path)
  if not dir_path or dir_path == "" then return false end
  local os_dir = to_os_path(dir_path)
  if reaper.EnumerateFiles and reaper.EnumerateFiles(os_dir, 0) ~= nil then
    return true
  end
  if reaper.EnumerateSubdirectories and reaper.EnumerateSubdirectories(os_dir, 0) ~= nil then
    return true
  end
  return false
end

local function browse_file_dialog(title, initial_path, extension_filter, fallback_dir)
  local init_file = ""
  local init_dir = ""

  if initial_path and initial_path ~= "" then
    local os_candidate = to_os_path(initial_path)
    if (reaper.file_exists and reaper.file_exists(os_candidate)) or file_exists(initial_path) then
      init_file = os_candidate
      init_dir = to_os_path(get_directory(initial_path))
    else
      local parent_dir = get_directory(initial_path)
      if dir_exists(parent_dir) then
        init_dir = to_os_path(parent_dir)
      elseif dir_exists(initial_path) then
        init_dir = os_candidate
      end
    end
  end

  if init_dir == "" then
    if fallback_dir and fallback_dir ~= "" and dir_exists(fallback_dir) then
      init_dir = to_os_path(fallback_dir)
    else
      init_dir = IS_WINDOWS and "C:\\" or "/"
    end
  end

  -- Unter Windows strikt auf Backslashes normalisieren (verhindert lautlosen Abbruch in GetUserFileNameForRead)
  local init_path = init_file ~= "" and init_file or init_dir
  if IS_WINDOWS then
    init_path = init_path:gsub("/", "\\")
    init_dir = init_dir:gsub("/", "\\")
    if init_file == "" and init_path:sub(-1) ~= "\\" then
      init_path = init_path .. "\\"
    end
  end

  if reaper.JS_Dialog_BrowseForOpenFile then
    local js_filter = ""
    if extension_filter and extension_filter ~= "" then
      js_filter = extension_filter:upper() .. " (*." .. extension_filter .. ")\0*." .. extension_filter .. "\0All files (*.*)\0*.*\0"
    end
    local js_file = init_file ~= "" and (init_file:match("[^/\\]+$") or "") or ""
    local retval, selected = reaper.JS_Dialog_BrowseForOpenFile(title, init_dir, js_file, js_filter, false)
    if retval == 1 and selected and selected ~= "" then
      return normalize_path(selected)
    end
    return nil
  end

  -- Nativer REAPER-Dateidialog (keine Zusatz-Extensions erforderlich)
  local ok, selected = reaper.GetUserFileNameForRead(init_path, title, extension_filter or "")
  if ok and selected and selected ~= "" then
    return normalize_path(selected)
  end
  return nil
end

-- ------------------------------------------------------------------------------
-- Bridge-Prozess, PID-Tracking & Autostart Management (Windows & macOS)
-- ------------------------------------------------------------------------------
local function find_pythonw_executable(bridge_dir, ignore_extstate)
  if not ignore_extstate then
    local custom = reaper.GetExtState("UlanziD100H_OSC", "PythonPath")
    if custom and custom ~= "" and file_exists(custom) then
      return normalize_path(custom)
    end
  end

  if not IS_WINDOWS then
    -- macOS: .venv/bin/python3 -> Homebrew / System python3 -> Fallback
    local venv_py = bridge_dir and (bridge_dir .. "/.venv/bin/python3") or ""
    if file_exists(venv_py) then return normalize_path(venv_py) end
    local mac_candidates = {
      "/opt/homebrew/bin/python3",
      "/usr/local/bin/python3",
      "/usr/bin/python3"
    }
    for _, p in ipairs(mac_candidates) do
      if file_exists(p) then
        reaper.SetExtState("UlanziD100H_OSC", "PythonPath", p, true)
        return p
      end
    end
    return "python3"
  end

  local venv_py = bridge_dir and (bridge_dir .. "/.venv/Scripts/pythonw.exe") or ""
  if file_exists(venv_py) then return normalize_path(venv_py) end

  local handle = io.popen('where pythonw.exe 2>nul')
  if handle then
    local out = handle:read("*l")
    handle:close()
    if out and out ~= "" and file_exists(out) then
      local norm = normalize_path(out)
      reaper.SetExtState("UlanziD100H_OSC", "PythonPath", norm, true)
      return norm
    end
  end

  local handle_pyw = io.popen('where pyw.exe 2>nul')
  if handle_pyw then
    local out = handle_pyw:read("*l")
    handle_pyw:close()
    if out and out ~= "" and file_exists(out) then
      local norm = normalize_path(out)
      reaper.SetExtState("UlanziD100H_OSC", "PythonPath", norm, true)
      return norm
    end
  end

  local standard_py = {
    "C:/Python314/pythonw.exe",
    "C:/Python313/pythonw.exe",
    "C:/Python312/pythonw.exe",
    "C:/Python311/pythonw.exe",
    "C:/Python310/pythonw.exe",
    "C:/Program Files/Python314/pythonw.exe",
    "C:/Program Files/Python313/pythonw.exe",
    "C:/Program Files/Python312/pythonw.exe"
  }
  for _, p in ipairs(standard_py) do
    if file_exists(p) then
      reaper.SetExtState("UlanziD100H_OSC", "PythonPath", p, true)
      return p
    end
  end

  return "pythonw"
end

local function auto_detect_bridge_path(force_redetect)
  local res_path = normalize_path(reaper.GetResourcePath())
  local res_lower = res_path:lower()
  local script_source = debug.getinfo(1, "S").source
  local this_dir = ""
  if script_source and script_source:sub(1, 1) == "@" then
    this_dir = normalize_path(get_directory(script_source:sub(2)))
  end

  -- 1. Priorität: Bridge innerhalb des REAPER-Ressourcenordners (ReaPack-Paketordner unter Scripts/ bzw. Data/)
  local reapack_candidates = {}
  if this_dir ~= "" and this_dir:lower():sub(1, #res_lower) == res_lower then
    table.insert(reapack_candidates, this_dir .. "/bridge/bridge.py")
    table.insert(reapack_candidates, this_dir .. "/../bridge/bridge.py")
  end
  table.insert(reapack_candidates, res_path .. "/Scripts/Ulanzi D100H OSC Bridge/Scripts/bridge/bridge.py")
  table.insert(reapack_candidates, res_path .. "/Scripts/UlanziD100H/bridge/bridge.py")
  table.insert(reapack_candidates, res_path .. "/Scripts/bridge/bridge.py")
  table.insert(reapack_candidates, res_path .. "/Data/bridge/bridge.py")

  local saved_path = reaper.GetExtState("UlanziD100H_OSC", "BridgeScriptPath")
  local saved_norm = saved_path and normalize_path(saved_path) or ""
  local saved_is_valid = (saved_norm ~= "" and file_exists(saved_norm))
  local saved_in_reaper = (saved_is_valid and saved_norm:lower():sub(1, #res_lower) == res_lower)

  -- Wenn bereits ein gültiger Pfad innerhalb des REAPER-Ordners gespeichert ist (und kein erzwungener Reset), beibehalten
  if not force_redetect and saved_in_reaper then
    state.bridge_script_path = saved_norm
    return state.bridge_script_path
  end

  -- ReaPack-/REAPER-lokale Bridge hat Vorrang vor veralteten Pfaden außerhalb des REAPER-Ordners
  for _, c in ipairs(reapack_candidates) do
    if file_exists(c) then
      local normalized = normalize_path(c)
      state.bridge_script_path = normalized
      reaper.SetExtState("UlanziD100H_OSC", "BridgeScriptPath", normalized, true)
      return normalized
    end
  end

  -- 2. Falls keine REAPER-lokale Installation existiert: gültigen gespeicherten Pfad nutzen
  if not force_redetect and saved_is_valid then
    state.bridge_script_path = saved_norm
    return state.bridge_script_path
  end

  -- 3. Fallback: Relativ zum aktuellen Skript (z. B. lokaler Git-Checkout)
  local relative_candidates = {}
  if this_dir ~= "" then
    table.insert(relative_candidates, this_dir .. "/bridge/bridge.py")
    table.insert(relative_candidates, this_dir .. "/../bridge/bridge.py")
    table.insert(relative_candidates, this_dir .. "/../../bridge/bridge.py")
  end

  for _, c in ipairs(relative_candidates) do
    if file_exists(c) then
      local normalized = normalize_path(c)
      state.bridge_script_path = normalized
      reaper.SetExtState("UlanziD100H_OSC", "BridgeScriptPath", normalized, true)
      return normalized
    end
  end

  return nil
end

save_osc_port_and_sync = function(new_port)
  local port = tonumber(new_port) or 8000
  if port < 1024 then port = 1024 end
  if port > 65535 then port = 65535 end
  state.osc_port = port
  if state.config and state.config.network then
    state.config.network.reaper_port = port
  end
  reaper.SetExtState("UlanziD100H_OSC", "osc_port", tostring(port), true)

  -- bridge/config.json auf der Festplatte synchronisieren
  local b_dir = state.bridge_script_path and get_directory(state.bridge_script_path) or ""
  if b_dir == "" then
    auto_detect_bridge_path()
    b_dir = state.bridge_script_path and get_directory(state.bridge_script_path) or ""
  end
  if b_dir ~= "" then
    local cfg_path = b_dir .. "/config.json"
    if file_exists(cfg_path) then
      local f = io.open(cfg_path, "r")
      if f then
        local content = f:read("*a")
        f:close()
        local parsed = JSON.parse(content)
        if parsed and parsed.network then
          parsed.network.reaper_port = port
          local wf = io.open(cfg_path, "w")
          if wf then
            wf:write(JSON.stringify(parsed, ""))
            wf:close()
          end
        end
      end
    end
  end
  return port
end

local function is_process_alive(pid)
  if not pid or pid <= 0 then return false end
  if reaper.GetOS():match("Win") then
    if reaper.ExecProcess then
      local out = reaper.ExecProcess('tasklist /FI "PID eq ' .. tostring(pid) .. '" /NH', 1000)
      if out and out ~= "" then
        local body = out:match("^[^\n]*\n(.*)$") or out
        if body:match("INFO:") or body:match("INFORMATION:") then
          return false
        end
        return (body:match("%f[%d]" .. tostring(pid) .. "%f[%D]") ~= nil)
      end
      return false
    end
    local cmd = 'tasklist /FI "PID eq ' .. tostring(pid) .. '" 2>nul | findstr /I "' .. tostring(pid) .. '" >nul'
    local res = os.execute(cmd)
    return (res == 0 or res == true)
  else
    if reaper.ExecProcess then
      local out = reaper.ExecProcess('/bin/sh -c "kill -0 ' .. tostring(pid) .. ' 2>/dev/null"', 1000)
      if out and out:match("^0[\r\n]?") then
        return true
      end
      return false
    end
    local cmd = 'kill -0 ' .. tostring(pid) .. ' 2>/dev/null'
    local res = os.execute(cmd)
    return (res == 0 or res == true)
  end
end

local last_status_check_time = -10
check_bridge_status = function(force)
  local now = os.clock()
  if not force and (now - last_status_check_time) < 2.0 then
    return
  end
  last_status_check_time = now
  state.bridge_running = false
  state.bridge_pid = nil

  if not state.bridge_script_path or state.bridge_script_path == "" then
    auto_detect_bridge_path()
  end
  state.python_path = reaper.GetExtState("UlanziD100H_OSC", "PythonPath")
  state.bridge_last_cmd = reaper.GetExtState("UlanziD100H_OSC", "BridgeLastCmd")
  state.bridge_last_status = reaper.GetExtState("UlanziD100H_OSC", "BridgeLastStatus")
  state.bridge_last_log = reaper.GetExtState("UlanziD100H_OSC", "BridgeLastLog")

  if not state.bridge_script_path or state.bridge_script_path == "" then
    return
  end

  local b_dir = get_directory(state.bridge_script_path)
  local pid_file = b_dir ~= "" and (b_dir .. "/bridge.pid") or nil
  if pid_file and file_exists(pid_file) then
    local f = io.open(pid_file, "r")
    if f then
      local txt = f:read("*a")
      f:close()
      local pid = tonumber(txt:match("%d+"))
      if pid and pid > 0 then
        if force then
          if is_process_alive(pid) then
            state.bridge_running = true
            state.bridge_pid = pid
          else
            -- Verwaiste PID-Datei zwingend bereinigen (Prozess existiert nicht mehr)
            os.remove(pid_file)
            reaper.SetExtState("UlanziD100H_OSC", "BridgePid", "", true)
            reaper.SetExtState("UlanziD100H_OSC", "BridgeLastStatus", "Gestoppt (Inaktiv)", true)
          end
        else
          -- Blockierungsfreies Polling im UI-Loop: ausschließlich io.open auf bridge.pid (kein tasklist!)
          state.bridge_running = true
          state.bridge_pid = pid
        end
      end
    end
  end

  if force and not state.bridge_running then
    local ext_pid = tonumber(reaper.GetExtState("UlanziD100H_OSC", "BridgePid"))
    if ext_pid and ext_pid > 0 then
      if is_process_alive(ext_pid) then
        state.bridge_running = true
        state.bridge_pid = ext_pid
      else
        reaper.SetExtState("UlanziD100H_OSC", "BridgePid", "", true)
      end
    end
  end

  -- Crash-Log Diagnose prüfen
  local crash_file = b_dir ~= "" and (b_dir .. "/bridge_crash.log") or nil
  if not state.bridge_running and crash_file and file_exists(crash_file) then
    local cf = io.open(crash_file, "r")
    if cf then
      local ctxt = cf:read("*a")
      cf:close()
      if ctxt and ctxt ~= "" then
        local last_line = ctxt:match("[^\r\n]+[\r\n]*$") or ""
        state.bridge_last_crash = last_line:gsub("^%s+", ""):gsub("%s+$", "")
      end
    end
  else
    state.bridge_last_crash = nil
  end
end

start_bridge_manual = function(force_restart)
  if not state.bridge_script_path or state.bridge_script_path == "" then
    auto_detect_bridge_path()
  end
  if not state.bridge_script_path or state.bridge_script_path == "" or not file_exists(state.bridge_script_path) then
    state.status_msg = T("st_bridge_not_found")
    state.status_color = 0xFF5555FF
    return false
  end

  local b_dir = get_directory(state.bridge_script_path)
  local pid_file = b_dir ~= "" and (b_dir .. "/bridge.pid") or nil

  check_bridge_status(true)
  if state.bridge_running and state.bridge_pid then
    if force_restart then
      if IS_WINDOWS then
        if reaper.ExecProcess then
          reaper.ExecProcess('taskkill /F /PID ' .. tostring(state.bridge_pid), 1000)
        else
          os.execute('taskkill /F /PID ' .. tostring(state.bridge_pid) .. ' >nul 2>&1')
        end
      else
        os.execute('kill -9 ' .. tostring(state.bridge_pid) .. ' >/dev/null 2>&1')
      end
      if pid_file and file_exists(pid_file) then os.remove(pid_file) end
    else
      state.status_msg = T("st_bridge_already_running", state.bridge_pid)
      state.status_color = 0x55FF55FF
      return true
    end
  elseif pid_file and file_exists(pid_file) then
    os.remove(pid_file)
  end

  local py_exe = find_pythonw_executable(b_dir)
  state.python_path = py_exe
  reaper.SetExtState("UlanziD100H_OSC", "PythonPath", py_exe, true)

  local port_num = state.osc_port or (state.config and state.config.network and state.config.network.reaper_port) or 8000
  local pythonw_path = IS_WINDOWS and py_exe:gsub("/", "\\") or py_exe
  local bridge_path = IS_WINDOWS and state.bridge_script_path:gsub("/", "\\") or state.bridge_script_path
  local cmd = '"' .. pythonw_path .. '" "' .. bridge_path .. '" --port ' .. tostring(port_num) .. ' --auto-exit-with-reaper'

  state.bridge_last_cmd = cmd
  reaper.SetExtState("UlanziD100H_OSC", "BridgeLastCmd", cmd, true)
  local log_line = string.format("[%s] ExecProcess: %s", os.date("%Y-%m-%d %H:%M:%S"), cmd)
  state.bridge_last_log = log_line
  reaper.SetExtState("UlanziD100H_OSC", "BridgeLastLog", log_line, true)

  if b_dir ~= "" then
    local lf = io.open(b_dir .. "/bridge_autostart.log", "a")
    if lf then lf:write(log_line .. "\n") lf:close() end
  end

  reaper.ExecProcess(cmd, -2)

  -- Warten auf Erscheinen von bridge.pid rein über io.open (ohne tasklist-Pumpen), danach 1x verifizieren
  local start_time = os.clock()
  local found_pid = nil
  while (os.clock() - start_time) < 0.8 do
    if pid_file then
      local pf = io.open(pid_file, "r")
      if pf then
        local txt = pf:read("*a")
        pf:close()
        local p = tonumber(txt:match("%d+"))
        if p and p > 0 then
          found_pid = p
          break
        end
      end
    end
  end
  check_bridge_status(true)

  if state.bridge_running and state.bridge_pid then
    reaper.SetExtState("UlanziD100H_OSC", "BridgePid", tostring(state.bridge_pid), true)
    reaper.SetExtState("UlanziD100H_OSC", "BridgeLastStatus", string.format("Aktiv (PID %d)", state.bridge_pid), true)
    state.status_msg = T("st_bridge_started", state.bridge_pid)
    state.status_color = 0x55FF55FF
  else
    reaper.SetExtState("UlanziD100H_OSC", "BridgeLastStatus", "Startbefehl gesendet (Prüfung ausstehend)", true)
    if state.bridge_last_crash and state.bridge_last_crash ~= "" then
      state.status_msg = T("st_bridge_exited", state.bridge_last_crash)
      state.status_color = 0xFF5555FF
    else
      state.status_msg = T("st_bridge_start_sent")
      state.status_color = 0xFFAA00FF
    end
  end
  return true
end

local function stop_bridge_manual()
  check_bridge_status(true)
  local b_dir = state.bridge_script_path and get_directory(state.bridge_script_path) or ""
  local pid_file = b_dir ~= "" and (b_dir .. "/bridge.pid") or nil

  if state.bridge_running and state.bridge_pid then
    if IS_WINDOWS then
      if reaper.ExecProcess then
        reaper.ExecProcess('taskkill /F /PID ' .. tostring(state.bridge_pid), 1000)
      else
        os.execute('taskkill /F /PID ' .. tostring(state.bridge_pid) .. ' >nul 2>&1')
      end
    else
      os.execute('kill -9 ' .. tostring(state.bridge_pid) .. ' >/dev/null 2>&1')
    end
    state.status_msg = T("st_bridge_stopped_pid", tostring(state.bridge_pid))
    state.status_color = 0xFFAA00FF
    reaper.SetExtState("UlanziD100H_OSC", "BridgeLastStatus", "Gestoppt", true)
  else
    state.status_msg = T("st_bridge_none_active")
    state.status_color = 0x888888FF
  end

  if pid_file and file_exists(pid_file) then os.remove(pid_file) end
  reaper.SetExtState("UlanziD100H_OSC", "BridgePid", "", true)
  check_bridge_status(true)
end

local function open_live_monitor()
  -- Laufende Hintergrund-Bridge zuerst beenden, damit keine zwei Instanzen gleichzeitig senden!
  stop_bridge_manual()
  if not state.bridge_script_path or state.bridge_script_path == "" then
    auto_detect_bridge_path()
  end
  local b_dir = state.bridge_script_path and get_directory(state.bridge_script_path) or ""
  if IS_WINDOWS then
    local bat = b_dir .. "/start_bridge_live_monitor.bat"
    if file_exists(bat) then
      reaper.ExecProcess('"' .. bat:gsub("/", "\\") .. '"', -2)
    else
      local mon_cmd = '"python" "' .. state.bridge_script_path:gsub("/", "\\") .. '" --port ' .. tostring(state.osc_port or 8000) .. ' -t -v'
      reaper.ExecProcess(mon_cmd, -2)
    end
  else
    local py_exe = find_pythonw_executable(b_dir)
    local mon_cmd = '"' .. py_exe .. '" "' .. state.bridge_script_path .. '" --port ' .. tostring(state.osc_port or 8000) .. ' -t -v'
    reaper.ExecProcess(mon_cmd, -2)
  end
  state.status_msg = T("st_live_monitor_started")
  state.status_color = 0x55FF55FF
end

local function find_lifecycle_script_path()
  local src = debug.getinfo(1, "S").source
  if src and src:sub(1, 1) == "@" then
    local d = get_directory(src:sub(2))
    local p = d .. "/FK_UlanziD100H_Bridge_AutoLifecycle.lua"
    if file_exists(p) then return normalize_path(p) end
  end

  local cand = {
    reaper.GetResourcePath() .. "/Scripts/FK_UlanziD100H_Bridge_AutoLifecycle.lua",
    reaper.GetResourcePath() .. "/Scripts/UlanziD100H/FK_UlanziD100H_Bridge_AutoLifecycle.lua"
  }
  for _, c in ipairs(cand) do
    if file_exists(c) then return normalize_path(c) end
  end
  return normalize_path(reaper.GetResourcePath() .. "/Scripts/FK_UlanziD100H_Bridge_AutoLifecycle.lua")
end

local function check_autostart_status()
  local startup_path = reaper.GetResourcePath() .. "/Scripts/__startup.lua"
  local f = io.open(startup_path, "r")
  if f then
    local content = f:read("*a")
    f:close()
    state.autostart_enabled = content:find("Ulanzi D100H OSC Bridge Auto-Lifecycle", 1, true) ~= nil
  else
    state.autostart_enabled = false
  end
end

local function set_autostart_enabled(enable)
  local startup_path = reaper.GetResourcePath() .. "/Scripts/__startup.lua"
  local content = ""
  local f = io.open(startup_path, "r")
  if f then
    content = f:read("*a")
    f:close()
  end

  local start_tag = "-- >>> Ulanzi D100H OSC Bridge Auto-Lifecycle (Start) >>>"
  local end_tag = "-- <<< Ulanzi D100H OSC Bridge Auto-Lifecycle (End) <<<"

  -- Bestehenden Block restlos entfernen
  local s_idx = content:find(start_tag, 1, true)
  local e_idx = content:find(end_tag, 1, true)
  while s_idx and e_idx and e_idx > s_idx do
    local before = content:sub(1, s_idx - 1)
    local after = content:sub(e_idx + #end_tag)
    content = before .. after
    s_idx = content:find(start_tag, 1, true)
    e_idx = content:find(end_tag, 1, true)
  end

  -- Auch einzelne Rogue-Zeilen mit Lifecycle-Skript-Pfad bereinigen
  local lines = {}
  for line in content:gmatch("[^\r\n]+") do
    if not line:find("FK_UlanziD100H_Bridge_AutoLifecycle.lua", 1, true) then
      table.insert(lines, line)
    end
  end
  content = table.concat(lines, "\n")

  if enable then
    local actual_script = find_lifecycle_script_path()
    local block = "\n" .. start_tag .. "\n" ..
      '-- Automatischer Start der Ulanzi D100H OSC Bridge via Lifecycle-Skript\n' ..
      'local _ulanzi_script = "' .. actual_script .. '"\n' ..
      'if not (reaper.file_exists and reaper.file_exists(_ulanzi_script)) then\n' ..
      '  local _alt = reaper.GetResourcePath() .. "/Scripts/FK_UlanziD100H_Bridge_AutoLifecycle.lua"\n' ..
      '  if reaper.file_exists and reaper.file_exists(_alt) then _ulanzi_script = _alt end\n' ..
      'end\n' ..
      'local _f = io.open(_ulanzi_script, "r")\n' ..
      'if _f then _f:close(); dofile(_ulanzi_script) end\n' ..
      end_tag .. "\n"
    content = content .. block
  end

  content = content:gsub("\n\n\n+", "\n\n")

  local out = io.open(startup_path, "w")
  if out then
    out:write(content)
    out:close()
    state.autostart_enabled = enable
    if enable then
      state.status_msg = T("st_autostart_on")
      state.status_color = 0x55FF55FF
    else
      state.status_msg = T("st_autostart_off")
      state.status_color = 0xFFAA00FF
    end
  else
    state.status_msg = T("st_autostart_err")
    state.status_color = 0xFF5555FF
  end
end

-- Ermittle Action-Namen über REAPER API
local function resolve_action_name(action_id)
  if not action_id then return T("unassigned") end
  local num_id = tonumber(action_id)
  if num_id then
    local name = reaper.kbd_getTextFromCmd(num_id, 0)
    if name and name ~= "" then return name end
    return "Action ID: " .. tostring(num_id)
  else
    local str_id = tostring(action_id)
    local named_num = reaper.NamedCommandLookup(str_id)
    if named_num and named_num > 0 then
      local name = reaper.kbd_getTextFromCmd(named_num, 0)
      if name and name ~= "" then return name end
    end
    return str_id
  end
end

-- Erzeuge Export-Tabelle für Ulanzi Studio (Sprache DE/EN & OS-Modifier Win/Cmd)
local function generate_ulanzi_studio_table_text()
  local lines = {}
  local os_label = IS_WINDOWS and "Windows" or "macOS"
  local dial_modes = get_dial_modes()
  table.insert(lines, "================================================================================")
  table.insert(lines, T("exp_header", os_label))
  table.insert(lines, "================================================================================")
  table.insert(lines, string.format("%-26s | %-24s | %s", T("exp_col_input"), T("exp_col_hotkey"), T("exp_col_func")))
  table.insert(lines, string.rep("-", 80))
  
  local dial_mode_name = dial_modes[(state.config.dial.mode_idx or 0) + 1] or dial_modes[1]
  local shift_mode_name = dial_modes[(state.config.dial_shift.mode_idx or 1) + 1] or dial_modes[2]
  
  -- 1. Dial (5 Aktionen)
  table.insert(lines, T("exp_sec_dial"))
  table.insert(lines, string.format("%-26s | %-24s | %s", T("exp_dial_left"), "Ctrl+Alt+Shift+F13", dial_mode_name .. " [-]"))
  table.insert(lines, string.format("%-26s | %-24s | %s", T("exp_dial_right"), "Ctrl+Alt+Shift+F14", dial_mode_name .. " [+]"))
  table.insert(lines, string.format("%-26s | %-24s | %s", T("exp_dial_press"), "Ctrl+Alt+Shift+F15", resolve_action_name(state.config.dial.press_action)))
  table.insert(lines, string.format("%-26s | %-24s | %s", T("exp_dial_s_left"), "Ctrl+Alt+Shift+F16", shift_mode_name .. " [-]"))
  table.insert(lines, string.format("%-26s | %-24s | %s", T("exp_dial_s_right"), "Ctrl+Alt+Shift+F17", shift_mode_name .. " [+]"))
  table.insert(lines, string.rep("-", 80))
  
  -- 2. Single Press (7 Aktionen)
  table.insert(lines, T("exp_sec_single"))
  for i = 1, 7 do
    local s = state.config.buttons[i] and state.config.buttons[i].single
    local name = s and resolve_action_name(s.action) or T("unassigned")
    table.insert(lines, string.format("%-26s | %-24s | %s", T("btn_name_fmt", i) .. " (Single)", "Ctrl+Alt+Shift+F" .. (17 + i), name))
  end
  table.insert(lines, string.rep("-", 80))

  -- 3. Double Press (7 Aktionen)
  table.insert(lines, T("exp_sec_double"))
  for i = 1, 7 do
    local d = state.config.buttons[i] and state.config.buttons[i].double
    local name = d and resolve_action_name(d.action) or T("unassigned")
    table.insert(lines, string.format("%-26s | %-24s | %s", T("btn_name_fmt", i) .. " (Double)", "Ctrl+Shift+" .. SUPER_MOD .. "+F" .. (12 + i), name))
  end
  table.insert(lines, string.rep("-", 80))

  -- 4. Triple Press (7 Aktionen)
  table.insert(lines, T("exp_sec_triple"))
  for i = 1, 7 do
    local t = state.config.buttons[i] and state.config.buttons[i].triple
    local name = t and resolve_action_name(t.action) or T("unassigned")
    table.insert(lines, string.format("%-26s | %-24s | %s", T("btn_name_fmt", i) .. " (Triple)", "Alt+Shift+" .. SUPER_MOD .. "+F" .. (12 + i), name))
  end

  table.insert(lines, string.rep("=", 80))
  table.insert(lines, T("exp_note_title"))
  table.insert(lines, T("exp_note_1"))
  table.insert(lines, T("exp_note_2"))
  table.insert(lines, IS_WINDOWS and T("exp_note_3_win") or T("exp_note_3_mac"))
  return table.concat(lines, "\n")
end

-- Erzeuge Brücken-JSON für config.json
build_bridge_json_table = function()
  local cfg = deep_copy(state.config)
  if cfg.behavior and cfg.behavior.auto_exit_with_reaper == nil then
    cfg.behavior.auto_exit_with_reaper = true
  end
  local mappings = {}
  
  -- Dial Left / Right
  local dial_mode = cfg.dial.mode_idx or 0
  if dial_mode == 0 then
    mappings["dial_left"] = { hotkey = "ctrl+alt+shift+f13", type = "rotary", osc_address = "/ulanzi/dial/step", base_value = -1.0, mode = "osc_step", desc = "Drehregler links (Timeline Scrub / Step zurück)" }
    mappings["dial_right"] = { hotkey = "ctrl+alt+shift+f14", type = "rotary", osc_address = "/ulanzi/dial/step", base_value = 1.0, mode = "osc_step", desc = "Drehregler rechts (Timeline Scrub / Step vor)" }
  elseif dial_mode == 1 then
    mappings["dial_left"] = { hotkey = "ctrl+alt+shift+f13", type = "rotary", osc_address = "/zoom/x", base_value = -1.0, mode = "osc_step", desc = "Drehregler links (Horizontal Zoom out)" }
    mappings["dial_right"] = { hotkey = "ctrl+alt+shift+f14", type = "rotary", osc_address = "/zoom/x", base_value = 1.0, mode = "osc_step", desc = "Drehregler rechts (Horizontal Zoom in)" }
  elseif dial_mode == 2 then
    mappings["dial_left"] = { hotkey = "ctrl+alt+shift+f13", type = "rotary", osc_address = "/zoom/y", base_value = -1.0, mode = "osc_step", desc = "Drehregler links (Vertikal Zoom out)" }
    mappings["dial_right"] = { hotkey = "ctrl+alt+shift+f14", type = "rotary", osc_address = "/zoom/y", base_value = 1.0, mode = "osc_step", desc = "Drehregler rechts (Vertikal Zoom in)" }
  elseif dial_mode == 3 then
    mappings["dial_left"] = { hotkey = "ctrl+alt+shift+f13", type = "rotary", osc_address = "/track/volume", base_value = -0.02, mode = "osc_step", desc = "Drehregler links (Selected Track Volume -)" }
    mappings["dial_right"] = { hotkey = "ctrl+alt+shift+f14", type = "rotary", osc_address = "/track/volume", base_value = 0.02, mode = "osc_step", desc = "Drehregler rechts (Selected Track Volume +)" }
  elseif dial_mode == 4 then
    mappings["dial_left"] = { hotkey = "ctrl+alt+shift+f13", type = "rotary", osc_address = "/track/pan", base_value = -0.02, mode = "osc_step", desc = "Drehregler links (Selected Track Pan L)" }
    mappings["dial_right"] = { hotkey = "ctrl+alt+shift+f14", type = "rotary", osc_address = "/track/pan", base_value = 0.02, mode = "osc_step", desc = "Drehregler rechts (Selected Track Pan R)" }
  elseif dial_mode == 5 then
    mappings["dial_left"] = { hotkey = "ctrl+alt+shift+f13", type = "rotary", osc_address = "/scroll/x", base_value = -1.0, mode = "osc_step", desc = "Drehregler links (Horizontal Scroll links)" }
    mappings["dial_right"] = { hotkey = "ctrl+alt+shift+f14", type = "rotary", osc_address = "/scroll/x", base_value = 1.0, mode = "osc_step", desc = "Drehregler rechts (Horizontal Scroll rechts)" }
  else
    mappings["dial_left"] = { hotkey = "ctrl+alt+shift+f13", type = "rotary", mode = "action", reaper_action_slow = cfg.dial.action_left_slow, reaper_action_fast = cfg.dial.action_left_fast }
    mappings["dial_right"] = { hotkey = "ctrl+alt+shift+f14", type = "rotary", mode = "action", reaper_action_slow = cfg.dial.action_right_slow, reaper_action_fast = cfg.dial.action_right_fast }
  end

  -- Dial Press
  mappings["dial_press"] = {
    hotkey = "ctrl+alt+shift+f15",
    type = "button",
    osc_address = "/action/" .. tostring(cfg.dial.press_action or 40297),
    osc_arg = 1.0,
    reaper_action = cfg.dial.press_action or 40297,
    desc = resolve_action_name(cfg.dial.press_action)
  }

  -- Dial Shift Left / Right (Press + Rotate)
  local shift_mode = cfg.dial_shift.mode_idx or 1
  if shift_mode == 0 then
    mappings["dial_shift_left"] = { hotkey = "ctrl+alt+shift+f16", type = "rotary", osc_address = "/ulanzi/dial/step", base_value = -1.0, mode = "osc_step", desc = "Dial Shift links (Timeline Scrub zurück)" }
    mappings["dial_shift_right"] = { hotkey = "ctrl+alt+shift+f17", type = "rotary", osc_address = "/ulanzi/dial/step", base_value = 1.0, mode = "osc_step", desc = "Dial Shift rechts (Timeline Scrub vor)" }
  elseif shift_mode == 1 then
    mappings["dial_shift_left"] = { hotkey = "ctrl+alt+shift+f16", type = "rotary", osc_address = "/zoom/x", base_value = -1.0, mode = "osc_step", desc = "Dial Shift links (Horizontal Zoom out)" }
    mappings["dial_shift_right"] = { hotkey = "ctrl+alt+shift+f17", type = "rotary", osc_address = "/zoom/x", base_value = 1.0, mode = "osc_step", desc = "Dial Shift rechts (Horizontal Zoom in)" }
  elseif shift_mode == 2 then
    mappings["dial_shift_left"] = { hotkey = "ctrl+alt+shift+f16", type = "rotary", osc_address = "/zoom/y", base_value = -1.0, mode = "osc_step", desc = "Dial Shift links (Vertikal Zoom out)" }
    mappings["dial_shift_right"] = { hotkey = "ctrl+alt+shift+f17", type = "rotary", osc_address = "/zoom/y", base_value = 1.0, mode = "osc_step", desc = "Dial Shift rechts (Vertikal Zoom in)" }
  elseif shift_mode == 3 then
    mappings["dial_shift_left"] = { hotkey = "ctrl+alt+shift+f16", type = "rotary", osc_address = "/track/volume", base_value = -0.02, mode = "osc_step", desc = "Dial Shift links (Track Volume -)" }
    mappings["dial_shift_right"] = { hotkey = "ctrl+alt+shift+f17", type = "rotary", osc_address = "/track/volume", base_value = 0.02, mode = "osc_step", desc = "Dial Shift rechts (Track Volume +)" }
  elseif shift_mode == 4 then
    mappings["dial_shift_left"] = { hotkey = "ctrl+alt+shift+f16", type = "rotary", osc_address = "/track/pan", base_value = -0.02, mode = "osc_step", desc = "Dial Shift links (Track Pan L)" }
    mappings["dial_shift_right"] = { hotkey = "ctrl+alt+shift+f17", type = "rotary", osc_address = "/track/pan", base_value = 0.02, mode = "osc_step", desc = "Dial Shift rechts (Track Pan R)" }
  elseif shift_mode == 5 then
    mappings["dial_shift_left"] = { hotkey = "ctrl+alt+shift+f16", type = "rotary", osc_address = "/scroll/x", base_value = -1.0, mode = "osc_step", desc = "Dial Shift links (Horizontal Scroll links)" }
    mappings["dial_shift_right"] = { hotkey = "ctrl+alt+shift+f17", type = "rotary", osc_address = "/scroll/x", base_value = 1.0, mode = "osc_step", desc = "Dial Shift rechts (Horizontal Scroll rechts)" }
  else
    mappings["dial_shift_left"] = { hotkey = "ctrl+alt+shift+f16", type = "rotary", mode = "action", reaper_action_slow = cfg.dial_shift.action_left_slow, reaper_action_fast = cfg.dial_shift.action_left_fast }
    mappings["dial_shift_right"] = { hotkey = "ctrl+alt+shift+f17", type = "rotary", mode = "action", reaper_action_slow = cfg.dial_shift.action_right_slow, reaper_action_fast = cfg.dial_shift.action_right_fast }
  end

  -- Buttons 1 bis 7 (Single, Double, Triple = 21 Tasten-Eingänge)
  for i = 1, 7 do
    local b = cfg.buttons[i]
    local s_act = b.single and b.single.action or 1007
    mappings["button_" .. i .. "_single"] = {
      hotkey = "ctrl+alt+shift+f" .. (17 + i),
      type = "button",
      osc_address = "/ulanzi/button/single/" .. i,
      osc_arg = 1.0,
      reaper_action = s_act,
      desc = "Taste " .. i .. " (Single): " .. resolve_action_name(s_act)
    }

    local d_act = b.double and b.double.action or 40042
    mappings["button_" .. i .. "_double"] = {
      hotkey = "ctrl+shift+win+f" .. (12 + i),
      type = "button",
      osc_address = "/ulanzi/button/double/" .. i,
      osc_arg = 1.0,
      reaper_action = d_act,
      desc = "Taste " .. i .. " (Double): " .. resolve_action_name(d_act)
    }

    local t_act = b.triple and b.triple.action or 6
    mappings["button_" .. i .. "_triple"] = {
      hotkey = "alt+shift+win+f" .. (12 + i),
      type = "button",
      osc_address = "/ulanzi/button/triple/" .. i,
      osc_arg = 1.0,
      reaper_action = t_act,
      desc = "Taste " .. i .. " (Triple): " .. resolve_action_name(t_act)
    }
  end

  return {
    network = cfg.network,
    behavior = cfg.behavior,
    acceleration = cfg.acceleration,
    mappings = mappings
  }
end

-- Schreibt die vollständige effektive Belegung (inkl. Links-/Rechtshänder-Spiegelung) in bridge/config.json
sync_full_bridge_config = function()
  local b_dir = state.bridge_script_path and get_directory(state.bridge_script_path) or ""
  if b_dir == "" then
    auto_detect_bridge_path()
    b_dir = state.bridge_script_path and get_directory(state.bridge_script_path) or ""
  end
  if b_dir == "" then return false end
  local cfg_path = b_dir .. "/config.json"

  -- Bestehende IP/Ports aus config.json erhalten, falls im State noch Default steht
  local existing_ip = nil
  local existing_client_port = nil
  if file_exists(cfg_path) then
    local rf = io.open(cfg_path, "r")
    if rf then
      local parsed = JSON.parse(rf:read("*a"))
      rf:close()
      if parsed and parsed.network then
        existing_ip = parsed.network.reaper_ip
        existing_client_port = parsed.network.client_port
      end
    end
  end

  local full_cfg = build_bridge_json_table()
  if existing_ip and (not full_cfg.network.reaper_ip or full_cfg.network.reaper_ip == "127.0.0.1") then
    full_cfg.network.reaper_ip = existing_ip
    state.config.network.reaper_ip = existing_ip
  end
  if existing_client_port then
    full_cfg.network.client_port = existing_client_port
  end
  full_cfg.network.reaper_port = state.osc_port or full_cfg.network.reaper_port or 8000

  local wf = io.open(cfg_path, "w")
  if wf then
    wf:write(JSON.stringify(full_cfg, ""))
    wf:close()
    return true
  end
  return false
end

-- ------------------------------------------------------------------------------
-- 5. ReaImGui GUI Render-Schleife
-- ------------------------------------------------------------------------------
local ctx = reaper.ImGui_CreateContext("Ulanzi D100H OSC Manager")
auto_detect_bridge_path()
load_configuration()
check_osc_file_status()
check_bridge_status()
check_autostart_status()

local function apply_preset(idx)
  local preset = PRESETS[idx + 1]
  if not preset then return end
  state.preset_selected = idx
  state.config.dial.mode_idx = preset.dial_mode
  state.config.dial_shift.mode_idx = preset.shift_mode
  state.config.dial.press_action = preset.dial_press
  for i = 1, 7 do
    if preset.buttons[i] then
      state.config.buttons[i] = {
        single = deep_copy(preset.buttons[i].single),
        double = deep_copy(preset.buttons[i].double),
        triple = deep_copy(preset.buttons[i].triple)
      }
    end
  end
  -- Linkshänder-Spiegelung anwenden, falls aktiv (1<->7, 2<->6, 3<->5; 4 bleibt Mitte)
  if state.left_handed then
    mirror_buttons(state.config.buttons)
  end
  save_configuration()
  local mode_label = state.left_handed and T("lh_mode_label") or T("rh_mode_label")
  state.status_msg = T("st_preset_applied", get_preset_display_name(idx + 1), mode_label)
  state.status_color = 0x55FF55FF
end

local function reset_to_default_presets()
  local keep_ip = state.config and state.config.network and state.config.network.reaper_ip or "127.0.0.1"
  local keep_port = state.osc_port or 8000
  state.config = deep_copy(DEFAULT_CONFIG)
  state.config.network.reaper_ip = keep_ip
  state.config.network.reaper_port = keep_port
  state.preset_selected = 0
  if state.left_handed then
    mirror_buttons(state.config.buttons)
  end
  save_configuration()
  state.status_msg = T("st_reset_done")
  state.status_color = 0x55FF55FF
end

local function draw_action_binding_banner()
  if not state.reaper_csurf_found then
    reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_ChildBg(), 0x3D2800FF)
    reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Border(), 0xFFA500FF)
    if reaper.ImGui_BeginChild(ctx, "csurf_not_found_banner", 0, 84, true) then
      reaper.ImGui_TextColored(ctx, 0xFFA500FF, T("banner_csurf_title"))
      reaper.ImGui_TextWrapped(ctx, T("banner_csurf_body"))
      reaper.ImGui_Spacing(ctx)
      if reaper.ImGui_Button(ctx, T("btn_open_osc_prefs") .. "##b1", 250, 22) then
        open_reaper_control_prefs()
      end
      reaper.ImGui_SameLine(ctx)
      if reaper.ImGui_Button(ctx, T("btn_reload_reaper_cfg") .. "##b1", 230, 22) then
        sync_from_reaper_ini(true)
      end
      reaper.ImGui_EndChild(ctx)
    end
    reaper.ImGui_PopStyleColor(ctx, 2)
    reaper.ImGui_Spacing(ctx)
  elseif not state.reaper_allow_binding then
    reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_ChildBg(), 0x4A1212FF)
    reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Border(), 0xFF4444FF)
    if reaper.ImGui_BeginChild(ctx, "action_binding_warning_banner", 0, 126, true) then
      reaper.ImGui_TextColored(ctx, 0xFF4444FF, T("banner_bind_title"))
      reaper.ImGui_TextWrapped(ctx, T("banner_bind_body"))
      reaper.ImGui_Spacing(ctx)
      reaper.ImGui_TextColored(ctx, 0xCCCCCCFF, T("banner_bind_why"))
      reaper.ImGui_Spacing(ctx)
      if reaper.ImGui_Button(ctx, T("btn_open_osc_prefs") .. "##b2", 250, 22) then
        open_reaper_control_prefs()
      end
      reaper.ImGui_SameLine(ctx)
      if reaper.ImGui_Button(ctx, T("btn_reload_reaper_cfg") .. "##b2", 230, 22) then
        sync_from_reaper_ini(true)
      end
      reaper.ImGui_EndChild(ctx)
    end
    reaper.ImGui_PopStyleColor(ctx, 2)
    reaper.ImGui_Spacing(ctx)
  end
end

local function loop()
  -- Zyklisches, blockierungsfreies Polling der bridge.pid (~alle 2.0s, ohne tasklist/Subprozesse)
  check_bridge_status(false)

  reaper.ImGui_SetNextWindowSize(ctx, 760, 640, reaper.ImGui_Cond_FirstUseEver())
  local visible, open = reaper.ImGui_Begin(ctx, T("window_title") .. "###UlanziD100HMainWindow", true)
  
  if visible then
    -- Header & Sprachumschalter (Deutsch | English) oben rechts
    reaper.ImGui_TextColored(ctx, 0x4DA6FFFF, T("header_title"))
    local avail_w = reaper.ImGui_GetWindowWidth(ctx)
    local switcher_w = 148
    if avail_w and avail_w > 340 then
      reaper.ImGui_SameLine(ctx, avail_w - switcher_w - 16)
    else
      reaper.ImGui_SameLine(ctx)
    end
    if ui_lang == "DE" then
      reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Button(), 0x2B6CB0FF)
    else
      reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Button(), 0x333333FF)
    end
    if reaper.ImGui_Button(ctx, "Deutsch##lang_de", 70, 22) then
      set_ui_lang("DE")
      state.status_msg = T("st_lang_changed")
      state.status_color = 0x55FF55FF
    end
    reaper.ImGui_PopStyleColor(ctx, 1)
    reaper.ImGui_SameLine(ctx)
    if ui_lang == "EN" then
      reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Button(), 0x2B6CB0FF)
    else
      reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Button(), 0x333333FF)
    end
    if reaper.ImGui_Button(ctx, "English##lang_en", 70, 22) then
      set_ui_lang("EN")
      state.status_msg = T("st_lang_changed")
      state.status_color = 0x55FF55FF
    end
    reaper.ImGui_PopStyleColor(ctx, 1)

    reaper.ImGui_Text(ctx, T("header_subtitle"))
    reaper.ImGui_Separator(ctx)

    -- Prominentes Warn-Banner (in allen Tabs sichtbar)
    draw_action_binding_banner()

    if reaper.ImGui_BeginTabBar(ctx, "MainTabs") then
      -- TAB 1: Hardware-Mapping
      if reaper.ImGui_BeginTabItem(ctx, T("tab_mapping") .. "###TabMapping") then
        -- Ergonomische Workflow-Presets & Links-/Rechtshänder-Modus (v1.6.0)
        reaper.ImGui_Spacing(ctx)
        reaper.ImGui_TextColored(ctx, 0xFFAA00FF, T("presets_section"))
        local preset_names = ""
        for i = 1, #PRESETS do
          preset_names = preset_names .. get_preset_display_name(i) .. "\0"
        end
        preset_names = preset_names .. "\0"
        
        local p_changed, p_new = reaper.ImGui_Combo(ctx, T("preset_combo"), state.preset_selected, preset_names)
        if p_changed then
          state.preset_selected = p_new
        end

        if reaper.ImGui_Button(ctx, T("btn_apply_preset"), 210, 26) then
          apply_preset(state.preset_selected)
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, T("btn_reset_presets"), 200, 26) then
          reset_to_default_presets()
        end

        reaper.ImGui_Spacing(ctx)
        local lh_changed, lh_new = reaper.ImGui_Checkbox(ctx, T("chk_left_handed"), state.left_handed)
        if lh_changed then
          state.left_handed = lh_new
          mirror_buttons(state.config.buttons)
          save_configuration()
        end
        if state.left_handed then
          reaper.ImGui_SameLine(ctx)
          reaper.ImGui_TextColored(ctx, 0x00FFCCFF, T("lh_active_badge"))
        end
        
        reaper.ImGui_Separator(ctx)
        reaper.ImGui_Spacing(ctx)

        -- 1. Drehregler-Sektion
        reaper.ImGui_TextColored(ctx, 0x00FFCCFF, T("dial_section"))
        
        -- Normal Dial Mode
        local dial_modes = get_dial_modes()
        local modes_str = table.concat(dial_modes, "\0") .. "\0"
        local d_changed, d_new = reaper.ImGui_Combo(ctx, T("dial_rotate"), state.config.dial.mode_idx or 0, modes_str)
        if d_changed then state.config.dial.mode_idx = d_new end

        if state.config.dial.mode_idx == 6 then
          local l_changed, l_val = reaper.ImGui_InputText(ctx, T("dial_left_action"), tostring(state.config.dial.action_left_slow or 40140))
          if l_changed then state.config.dial.action_left_slow = l_val end
          reaper.ImGui_SameLine(ctx)
          reaper.ImGui_TextDisabled(ctx, resolve_action_name(state.config.dial.action_left_slow))

          local r_changed, r_val = reaper.ImGui_InputText(ctx, T("dial_right_action"), tostring(state.config.dial.action_right_slow or 40141))
          if r_changed then state.config.dial.action_right_slow = r_val end
          reaper.ImGui_SameLine(ctx)
          reaper.ImGui_TextDisabled(ctx, resolve_action_name(state.config.dial.action_right_slow))
        end

        -- Dial Shift Mode (Press + Turn)
        local s_changed, s_new = reaper.ImGui_Combo(ctx, T("dial_shift_rotate"), state.config.dial_shift.mode_idx or 1, modes_str)
        if s_changed then state.config.dial_shift.mode_idx = s_new end

        -- Dial Press Action
        local p_changed2, p_val2 = reaper.ImGui_InputText(ctx, T("dial_press"), tostring(state.config.dial.press_action or 40297))
        if p_changed2 then state.config.dial.press_action = p_val2 end
        reaper.ImGui_SameLine(ctx)
        reaper.ImGui_TextDisabled(ctx, resolve_action_name(state.config.dial.press_action))

        reaper.ImGui_Separator(ctx)
        reaper.ImGui_Spacing(ctx)

        -- 2. Tasten-Sektion (Button 1 bis 7: Single, Double, Triple Press)
        reaper.ImGui_TextColored(ctx, 0x00FFCCFF, T("buttons_section"))
        reaper.ImGui_TextColored(ctx, 0xBBBBBBFF, T("buttons_orient_prefix") .. (state.left_handed and T("buttons_orient_lh") or T("buttons_orient_rh")))
        
        if reaper.ImGui_BeginTabBar(ctx, "ButtonPressSubTabs") then
          local press_modes = {
            { key = "single", name = T("subtab_single"), prefix = "Ctrl+Alt+Shift+F", offset = 17, id_base = 100 },
            { key = "double", name = T("subtab_double"), prefix = "Ctrl+Shift+" .. SUPER_MOD .. "+F", offset = 12, id_base = 200 },
            { key = "triple", name = T("subtab_triple"), prefix = "Alt+Shift+" .. SUPER_MOD .. "+F", offset = 12, id_base = 300 }
          }

          for _, pm in ipairs(press_modes) do
            if reaper.ImGui_BeginTabItem(ctx, pm.name .. "###SubTab_" .. pm.key) then
              reaper.ImGui_Spacing(ctx)
              local t_flags = reaper.ImGui_TableFlags_Borders() | reaper.ImGui_TableFlags_RowBg()
              if reaper.ImGui_BeginTable(ctx, "ButtonsTable_" .. pm.key, 5, t_flags) then
                reaper.ImGui_TableSetupColumn(ctx, T("col_button"), reaper.ImGui_TableColumnFlags_WidthFixed(), 75)
                reaper.ImGui_TableSetupColumn(ctx, T("col_shortcut"), reaper.ImGui_TableColumnFlags_WidthFixed(), 155)
                reaper.ImGui_TableSetupColumn(ctx, T("col_cmd_id"), reaper.ImGui_TableColumnFlags_WidthFixed(), 120)
                reaper.ImGui_TableSetupColumn(ctx, T("col_action_desc"), reaper.ImGui_TableColumnFlags_WidthStretch())
                reaper.ImGui_TableSetupColumn(ctx, T("col_test"), reaper.ImGui_TableColumnFlags_WidthFixed(), 50)
                reaper.ImGui_TableHeadersRow(ctx)

                for i = 1, 7 do
                  local btn_entry = state.config.buttons[i] and state.config.buttons[i][pm.key]
                  if not btn_entry then
                    state.config.buttons[i][pm.key] = { action = 1007, desc = "" }
                    btn_entry = state.config.buttons[i][pm.key]
                  end

                  reaper.ImGui_TableNextRow(ctx)
                  
                  reaper.ImGui_TableSetColumnIndex(ctx, 0)
                  reaper.ImGui_Text(ctx, i == 4 and T("btn_name_anchor") or T("btn_name_fmt", i))

                  reaper.ImGui_TableSetColumnIndex(ctx, 1)
                  reaper.ImGui_TextColored(ctx, 0xFFAA00FF, pm.prefix .. (pm.offset + i))

                  reaper.ImGui_TableSetColumnIndex(ctx, 2)
                  reaper.ImGui_PushID(ctx, pm.id_base + i)
                  local changed, new_id = reaper.ImGui_InputText(ctx, "##id", tostring(btn_entry.action or ""))
                  if changed then
                    btn_entry.action = tonumber(new_id) or new_id
                    btn_entry.desc = resolve_action_name(btn_entry.action)
                  end
                  reaper.ImGui_PopID(ctx)

                  reaper.ImGui_TableSetColumnIndex(ctx, 3)
                  reaper.ImGui_Text(ctx, resolve_action_name(btn_entry.action))

                  reaper.ImGui_TableSetColumnIndex(ctx, 4)
                  reaper.ImGui_PushID(ctx, pm.id_base + 500 + i)
                  if reaper.ImGui_Button(ctx, ">") then
                    local num = tonumber(btn_entry.action)
                    if num then
                      reaper.Main_OnCommand(num, 0)
                    else
                      local str_num = reaper.NamedCommandLookup(tostring(btn_entry.action))
                      if str_num > 0 then reaper.Main_OnCommand(str_num, 0) end
                    end
                  end
                  reaper.ImGui_PopID(ctx)
                end
                reaper.ImGui_EndTable(ctx)
              end
              reaper.ImGui_EndTabItem(ctx)
            end
          end
          reaper.ImGui_EndTabBar(ctx)
        end

        reaper.ImGui_Spacing(ctx)
        if reaper.ImGui_Button(ctx, T("btn_save_cfg"), 180, 28) then
          save_configuration()
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, T("btn_export_table"), 230, 28) then
          state.export_modal_open = true
        end

        reaper.ImGui_EndTabItem(ctx)
      end

      -- TAB 2: OSC-Setup & Bridge-Sync
      if reaper.ImGui_BeginTabItem(ctx, T("tab_osc") .. "###TabOSC") then
        reaper.ImGui_Spacing(ctx)
        reaper.ImGui_TextColored(ctx, 0x00FFCCFF, T("sec_reaper_osc"))

        local pattern_disp = (state.reaper_pattern_file and state.reaper_pattern_file ~= "") and state.reaper_pattern_file or "UlanziD100H"
        local bind_str = state.reaper_allow_binding and T("bind_active") or T("bind_inactive")
        local bind_col = state.reaper_allow_binding and 0x55FF55FF or 0xFF4444FF

        reaper.ImGui_Text(ctx, T("osc_source_fmt", pattern_disp, state.osc_port or 8000))
        reaper.ImGui_SameLine(ctx)
        reaper.ImGui_TextColored(ctx, bind_col, bind_str)

        if state.reaper_allow_binding then
          reaper.ImGui_TextColored(ctx, 0x55FF55FF, T("bind_ok_info"))
        end

        reaper.ImGui_Spacing(ctx)
        if reaper.ImGui_Button(ctx, T("btn_open_osc_prefs") .. "##tab2_main", 260, 26) then
          open_reaper_control_prefs()
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, T("btn_reload_reaper_cfg") .. "##tab2_main", 240, 26) then
          sync_from_reaper_ini(true)
        end

        reaper.ImGui_Separator(ctx)
        reaper.ImGui_Spacing(ctx)

        reaper.ImGui_TextColored(ctx, 0x00FFCCFF, T("sec_osc_pattern"))
        
        if state.osc_file_exists then
          reaper.ImGui_TextColored(ctx, 0x55FF55FF, T("osc_file_ok"))
        else
          reaper.ImGui_TextColored(ctx, 0xFF5555FF, T("osc_file_missing"))
        end
        reaper.ImGui_TextDisabled(ctx, T("path_label") .. state.osc_file_path)

        reaper.ImGui_Spacing(ctx)
        if reaper.ImGui_Button(ctx, T("btn_install_osc"), 340, 28) then
          install_osc_pattern_file()
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, T("btn_open_reaper_prefs"), 220, 28) then
          reaper.Main_OnCommand(40016, 0) -- Preferences
        end

        reaper.ImGui_Separator(ctx)
        reaper.ImGui_Spacing(ctx)

        reaper.ImGui_TextColored(ctx, 0x00FFCCFF, T("sec_net_acc"))
        local ip_changed, ip_new = reaper.ImGui_InputText(ctx, T("lbl_reaper_ip"), state.config.network.reaper_ip or "127.0.0.1")
        if ip_changed then state.config.network.reaper_ip = ip_new end

        local port_changed, port_new = reaper.ImGui_InputInt(ctx, T("lbl_osc_port"), state.osc_port or 8000)
        if port_changed then
          if port_new < 1024 then port_new = 1024 end
          if port_new > 65535 then port_new = 65535 end
          state.osc_port = port_new
          if state.config and state.config.network then
            state.config.network.reaper_port = port_new
          end
        end

        reaper.ImGui_TextColored(ctx, 0xFFAA00FF, T("port_hint"))
        reaper.ImGui_Spacing(ctx)
        if reaper.ImGui_Button(ctx, T("btn_save_port_restart"), 260, 26) then
          save_osc_port_and_sync(state.osc_port)
          start_bridge_manual(true)
        end
        reaper.ImGui_Spacing(ctx)

        local focus_changed, focus_new = reaper.ImGui_Checkbox(ctx, T("chk_focus"), state.config.behavior.require_reaper_focus)
        if focus_changed then state.config.behavior.require_reaper_focus = focus_new end

        local supp_changed, supp_new = reaper.ImGui_Checkbox(ctx, T("chk_suppress"), state.config.behavior.suppress_hotkeys)
        if supp_changed then state.config.behavior.suppress_hotkeys = supp_new end

        reaper.ImGui_Spacing(ctx)
        reaper.ImGui_TextColored(ctx, 0xFFAA00FF, T("lbl_accel_curve"))
        local acc = state.config.acceleration
        local SliderDouble = reaper.ImGui_SliderDouble or reaper.ImGui_SliderFloat
        local f_chg, f_val = SliderDouble(ctx, T("lbl_fast_mult"), acc.fast_multiplier or 5.0, 1.0, 10.0, "%.1fx")
        if f_chg then acc.fast_multiplier = f_val end
        local m_chg, m_val = SliderDouble(ctx, T("lbl_med_mult"), acc.medium_multiplier or 2.5, 1.0, 5.0, "%.1fx")
        if m_chg then acc.medium_multiplier = m_val end

        reaper.ImGui_Spacing(ctx)
        if reaper.ImGui_Button(ctx, T("btn_copy_config_json"), 280, 28) then
          local bridge_cfg = build_bridge_json_table()
          reaper.ImGui_SetClipboardText(ctx, JSON.stringify(bridge_cfg, ""))
          state.status_msg = T("st_config_copied")
          state.status_color = 0x55FF55FF
        end

        reaper.ImGui_Separator(ctx)
        reaper.ImGui_Spacing(ctx)

        reaper.ImGui_TextColored(ctx, 0x00FFCCFF, T("sec_bridge_proc"))

        -- Bridge Pfad Eingabe, nativer Dateidialog & Auto-Detect Button
        local path_changed, path_new = reaper.ImGui_InputText(ctx, T("lbl_bridge_path"), state.bridge_script_path or "")
        if path_changed then
          state.bridge_script_path = path_new
          reaper.SetExtState("UlanziD100H_OSC", "BridgeScriptPath", path_new, true)
          check_bridge_status(true)
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, T("btn_find_path"), 100, 24) then
          local scripts_fallback = reaper.GetResourcePath() .. (IS_WINDOWS and "\\Scripts" or "/Scripts")
          local chosen = browse_file_dialog(T("dlg_select_bridge"), state.bridge_script_path, "py", scripts_fallback)
          if chosen then
            state.bridge_script_path = chosen
            reaper.SetExtState("UlanziD100H_OSC", "BridgeScriptPath", chosen, true)
            state.status_msg = T("st_bridge_found", chosen)
            state.status_color = 0x55FF55FF
            check_bridge_status(true)
          end
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, T("btn_auto_detect") .. "##bridge", 95, 24) then
          local found = auto_detect_bridge_path(true)
          if found then
            state.status_msg = T("st_bridge_found", found)
            state.status_color = 0x55FF55FF
            check_bridge_status(true)
          else
            state.status_msg = T("st_bridge_auto_fail")
            state.status_color = 0xFF5555FF
          end
        end

        -- Python Pfad Eingabe, nativer Dateidialog & Auto-Detect Button (Windows: pythonw.exe, macOS: python3)
        local py_lbl = IS_WINDOWS and T("lbl_python_path_win") or T("lbl_python_path_mac")
        local py_changed, py_new = reaper.ImGui_InputText(ctx, py_lbl, state.python_path or "")
        if py_changed then
          state.python_path = py_new
          reaper.SetExtState("UlanziD100H_OSC", "PythonPath", py_new, true)
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, T("btn_find_python"), 100, 24) then
          local py_fallback = IS_WINDOWS and "C:\\" or "/usr/local/bin"
          local py_dlg_title = IS_WINDOWS and T("dlg_select_python_win") or T("dlg_select_python_mac")
          local chosen_py = browse_file_dialog(py_dlg_title, state.python_path, IS_WINDOWS and "exe" or "", py_fallback)
          if chosen_py then
            state.python_path = chosen_py
            reaper.SetExtState("UlanziD100H_OSC", "PythonPath", chosen_py, true)
            state.status_msg = T("st_python_found", chosen_py)
            state.status_color = 0x55FF55FF
          end
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, T("btn_auto_detect") .. "##python", 95, 24) then
          local b_dir = state.bridge_script_path and get_directory(state.bridge_script_path) or ""
          local found_py = find_pythonw_executable(b_dir, true)
          if found_py then
            state.python_path = found_py
            reaper.SetExtState("UlanziD100H_OSC", "PythonPath", found_py, true)
            state.status_msg = T("st_python_found", found_py)
            state.status_color = 0x55FF55FF
          end
        end

        -- Bridge Statusanzeige
        if state.bridge_running then
          reaper.ImGui_TextColored(ctx, 0x55FF55FF, T("bridge_running_fmt", state.bridge_pid or 0))
        else
          reaper.ImGui_TextColored(ctx, 0xFF8888FF, T("bridge_stopped"))
        end

        -- Steuerungs-Buttons
        if reaper.ImGui_Button(ctx, T("btn_start_bridge"), 250, 28) then
          start_bridge_manual(true)
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, T("btn_stop_bridge"), 160, 28) then
          stop_bridge_manual()
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, T("btn_check_status"), 110, 28) then
          check_bridge_status(true)
        end

        reaper.ImGui_Spacing(ctx)
        if reaper.ImGui_Button(ctx, T("btn_live_monitor"), 360, 28) then
          open_live_monitor()
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, T("btn_osc_monitor"), 250, 28) then
          reaper.Main_OnCommand(40016, 0) -- Preferences
        end

        -- Diagnose-Anzeige
        reaper.ImGui_Spacing(ctx)
        reaper.ImGui_TextColored(ctx, 0xBBBBBBFF, T("lbl_diag"))
        local cmd_display = (state.bridge_last_cmd and state.bridge_last_cmd ~= "") and state.bridge_last_cmd or T("no_cmd_yet")
        reaper.ImGui_InputText(ctx, "##last_cmd", cmd_display, reaper.ImGui_InputTextFlags_ReadOnly())
        local diag_msg = (state.bridge_last_log and state.bridge_last_log ~= "") and state.bridge_last_log or (state.bridge_last_status or T("no_msg"))
        reaper.ImGui_TextDisabled(ctx, T("status_prefix") .. diag_msg)
        if not state.bridge_running and state.bridge_last_crash and state.bridge_last_crash ~= "" then
          reaper.ImGui_TextColored(ctx, 0xFF5555FF, T("last_crash_prefix") .. state.bridge_last_crash)
        end

        reaper.ImGui_Spacing(ctx)
        -- Autostart Checkbox
        local auto_chg, auto_val = reaper.ImGui_Checkbox(ctx, T("chk_autostart"), state.autostart_enabled)
        if auto_chg then
          set_autostart_enabled(auto_val)
        end
        if state.autostart_enabled then
          reaper.ImGui_TextDisabled(ctx, T("autostart_on_hint"))
        else
          reaper.ImGui_TextDisabled(ctx, T("autostart_off_hint"))
        end

        reaper.ImGui_EndTabItem(ctx)
      end

      -- TAB 3: Anleitung & Hilfe
      if reaper.ImGui_BeginTabItem(ctx, T("tab_help") .. "###TabHelp") then
        reaper.ImGui_Spacing(ctx)
        reaper.ImGui_TextColored(ctx, 0xFFAA00FF, T("help_title"))
        reaper.ImGui_BulletText(ctx, T("help_step_1"))
        reaper.ImGui_BulletText(ctx, T("help_step_2"))
        reaper.ImGui_BulletText(ctx, T("help_step_3"))
        reaper.ImGui_BulletText(ctx, T("help_step_4"))
        reaper.ImGui_BulletText(ctx, T("help_step_5"))
        reaper.ImGui_BulletText(ctx, IS_WINDOWS and T("help_step_6_win") or T("help_step_6_mac"))
        reaper.ImGui_EndTabItem(ctx)
      end

      reaper.ImGui_EndTabBar(ctx)
    end

    -- Statusleiste am unteren Fensterrand
    reaper.ImGui_Separator(ctx)
    if state.status_msg ~= "" then
      reaper.ImGui_TextColored(ctx, state.status_color, state.status_msg)
    else
      reaper.ImGui_TextDisabled(ctx, T("ready_msg"))
    end

    -- Modal: Export-Tabelle
    if state.export_modal_open then
      reaper.ImGui_OpenPopup(ctx, T("modal_export_title") .. "###ExportModal")
      state.export_modal_open = false
    end

    if reaper.ImGui_BeginPopupModal(ctx, T("modal_export_title") .. "###ExportModal", nil, reaper.ImGui_WindowFlags_AlwaysAutoResize()) then
      reaper.ImGui_Text(ctx, T("modal_export_desc"))
      reaper.ImGui_Separator(ctx)
      local export_text = generate_ulanzi_studio_table_text()
      reaper.ImGui_InputTextMultiline(ctx, "##export_text", export_text, 680, 320, reaper.ImGui_InputTextFlags_ReadOnly())
      
      reaper.ImGui_Spacing(ctx)
      if reaper.ImGui_Button(ctx, T("btn_copy_clipboard"), 200, 28) then
        reaper.ImGui_SetClipboardText(ctx, export_text)
        state.status_msg = T("st_table_copied")
        state.status_color = 0x55FF55FF
        reaper.ImGui_CloseCurrentPopup(ctx)
      end
      reaper.ImGui_SameLine(ctx)
      if reaper.ImGui_Button(ctx, T("btn_close"), 100, 28) then
        reaper.ImGui_CloseCurrentPopup(ctx)
      end
      reaper.ImGui_EndPopup(ctx)
    end

    reaper.ImGui_End(ctx)
  end

  if open then
    reaper.defer(loop)
  end
end

reaper.defer(loop)
