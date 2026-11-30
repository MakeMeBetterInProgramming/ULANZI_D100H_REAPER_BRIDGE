-- ==============================================================================
-- Dateipfad: reapack/Scripts/FK_UlanziD100H_Bridge_AutoLifecycle.lua
-- Zweck:     Automatischer Hintergrund-Start & -Stopp der Ulanzi Python OSC Bridge
-- Version:   1.1.1
-- Stand:     2026-11-28 17:15:00
-- Autor:     Frank Kuempel (FK)
-- Lizenz:    MIT
-- ==============================================================================
-- @description Ulanzi D100H OSC Bridge Background Auto-Lifecycle (Auto-Start / Auto-Stop)
-- @author Frank Kuempel (FK)
-- @version 1.1.1
-- @changelog v1.1.1: Robuster Prozessstart mit explizitem cwd, absoluter pythonw-Erkennung, verwaisten PID-Bereinigung & Diagnose-Logging
-- @about
--   # Ulanzi D100H OSC Bridge Auto-Lifecycle (v1.1.1)
--   Startet die Python-OSC-Bridge beim Öffnen von REAPER automatisch und ohne sichtbares
--   Konsolenfenster im Hintergrund und beendet sie beim Schließen von REAPER sauber via reaper.atexit.
--   
--   Besonderheiten (v1.1.1):
--   - Expliziter Arbeitsverzeichnis-Wechsel (cwd) vor dem Start, damit config.json immer gefunden wird
--   - Automatische Erkennung des absoluten Pfads zu pythonw.exe mit konfigurierbarem ExtState-Override
--   - Verwaiste PID-/Lockdateien werden vor dem Start automatisch geprüft und bereinigt
--   - Detailliertes Diagnose-Logging in ExtState und bridge_autostart.log
--   - Kann direkt über REAPERs __startup.lua oder als Hintergrund-Action gestartet werden
-- @provides
--   [main] .

local SECTION_NAME = "UlanziD100H_OSC"
local KEY_BRIDGE_PATH = "BridgeScriptPath"
local KEY_PYTHON_PATH = "PythonPath"
local KEY_LAST_CMD = "BridgeLastCmd"
local KEY_LAST_STATUS = "BridgeLastStatus"
local KEY_LAST_LOG = "BridgeLastLog"
local KEY_PID = "BridgePid"
local is_windows = (reaper.GetOS():match("Win") ~= nil)

-- ------------------------------------------------------------------------------
-- Hilfsfunktionen: Dateisystem & Prozesse
-- ------------------------------------------------------------------------------
local function file_exists(path)
  if not path or path == "" then return false end
  local f = io.open(path, "r")
  if f then
    f:close()
    return true
  end
  return false
end

local function normalize_path(path)
  if not path then return "" end
  return path:gsub("\\", "/")
end

local function get_directory(path)
  if not path then return "" end
  return path:match("^(.*)[/\\].*") or ""
end

-- ------------------------------------------------------------------------------
-- Bridge-Skript-Pfad lokalisieren (ExtState -> Auto-Detect -> Defaults)
-- ------------------------------------------------------------------------------
local function locate_bridge_script()
  -- 1. Gespeicherter Pfad aus ExtState
  local saved_path = reaper.GetExtState(SECTION_NAME, KEY_BRIDGE_PATH)
  if saved_path and saved_path ~= "" and file_exists(saved_path) then
    return normalize_path(saved_path)
  end

  -- 2. Pfad relativ zu diesem Lua-Skript ermitteln
  local script_source = debug.getinfo(1, "S").source
  if script_source and script_source:sub(1, 1) == "@" then
    local this_file = script_source:sub(2)
    local this_dir = get_directory(this_file)
    
    local candidates_rel = {
      this_dir .. "/../../bridge/bridge.py",
      this_dir .. "/../bridge/bridge.py",
      this_dir .. "/bridge/bridge.py",
      this_dir .. "/bridge.py"
    }
    for _, cand in ipairs(candidates_rel) do
      if file_exists(cand) then
        local found = normalize_path(cand)
        reaper.SetExtState(SECTION_NAME, KEY_BRIDGE_PATH, found, true)
        return found
      end
    end
  end

  -- 3. Feste Workspace- & REAPER-Standardpfade prüfen
  local standard_candidates = {
    "f:/MAKER/ANTIGRAVITY/ULANZI_DH100_REAPER/bridge/bridge.py",
    "F:/MAKER/ANTIGRAVITY/ULANZI_DH100_REAPER/bridge/bridge.py",
    reaper.GetResourcePath() .. "/Scripts/bridge/bridge.py",
    reaper.GetResourcePath() .. "/Scripts/UlanziD100H/bridge/bridge.py"
  }
  for _, cand in ipairs(standard_candidates) do
    if file_exists(cand) then
      local found = normalize_path(cand)
      reaper.SetExtState(SECTION_NAME, KEY_BRIDGE_PATH, found, true)
      return found
    end
  end

  return nil
end

local bridge_script = locate_bridge_script()
local bridge_dir = bridge_script and get_directory(bridge_script) or ""
local pid_file = bridge_dir ~= "" and (bridge_dir .. "/bridge.pid") or nil

-- ------------------------------------------------------------------------------
-- Diagnose-Logging
-- ------------------------------------------------------------------------------
local function log_bridge_action(msg)
  local time_str = os.date("%Y-%m-%d %H:%M:%S")
  local line = string.format("[%s] %s", time_str, msg)
  reaper.SetExtState(SECTION_NAME, KEY_LAST_LOG, line, true)
  if bridge_dir and bridge_dir ~= "" then
    local log_path = bridge_dir .. "/bridge_autostart.log"
    local f = io.open(log_path, "a")
    if f then
      f:write(line .. "\n")
      f:close()
    end
  end
end

-- ------------------------------------------------------------------------------
-- PythonW Executable lokalisieren (ExtState -> Venv -> System-PATH -> Fallback)
-- ------------------------------------------------------------------------------
local function find_pythonw_executable()
  -- 1. Benutzerdefinierter Pfad aus ExtState
  local custom = reaper.GetExtState(SECTION_NAME, KEY_PYTHON_PATH)
  if custom and custom ~= "" and file_exists(custom) then
    return normalize_path(custom)
  end

  if not is_windows then
    -- macOS / Linux
    local venv_py = bridge_dir .. "/.venv/bin/python3"
    if file_exists(venv_py) then return normalize_path(venv_py) end
    return "python3"
  end

  -- Windows:
  -- 2. Virtuelle Umgebung .venv im bridge-Ordner
  local venv_py = bridge_dir .. "/.venv/Scripts/pythonw.exe"
  if file_exists(venv_py) then return normalize_path(venv_py) end

  -- 3. where pythonw.exe über Shell prüfen
  local handle = io.popen('where pythonw.exe 2>nul')
  if handle then
    local out = handle:read("*l")
    handle:close()
    if out and out ~= "" and file_exists(out) then
      local norm = normalize_path(out)
      reaper.SetExtState(SECTION_NAME, KEY_PYTHON_PATH, norm, true)
      return norm
    end
  end

  -- 4. where pyw.exe prüfen
  local handle_pyw = io.popen('where pyw.exe 2>nul')
  if handle_pyw then
    local out = handle_pyw:read("*l")
    handle_pyw:close()
    if out and out ~= "" and file_exists(out) then
      local norm = normalize_path(out)
      reaper.SetExtState(SECTION_NAME, KEY_PYTHON_PATH, norm, true)
      return norm
    end
  end

  -- 5. Standard-Installationspfade auf Windows prüfen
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
      reaper.SetExtState(SECTION_NAME, KEY_PYTHON_PATH, p, true)
      return p
    end
  end

  -- 6. Fallback auf Namen im PATH
  return "pythonw"
end

-- ------------------------------------------------------------------------------
-- PID- & Prozessprüfungen
-- ------------------------------------------------------------------------------
local function read_bridge_pid()
  if not pid_file or not file_exists(pid_file) then return nil end
  local f = io.open(pid_file, "r")
  if not f then return nil end
  local content = f:read("*a")
  f:close()
  local pid = tonumber(content:match("%d+"))
  return pid
end

local function is_process_alive(pid)
  if not pid or pid <= 0 then return false end
  if is_windows then
    -- tasklist Prüfung mit Exit-Code
    local cmd = 'tasklist /FI "PID eq ' .. tostring(pid) .. '" 2>nul | findstr /I "' .. tostring(pid) .. '" >nul'
    local res = os.execute(cmd)
    return (res == 0 or res == true)
  else
    local cmd = 'kill -0 ' .. tostring(pid) .. ' 2>/dev/null'
    local res = os.execute(cmd)
    return (res == 0 or res == true)
  end
end

-- ------------------------------------------------------------------------------
-- Bridge beenden (atexit & Cleanup)
-- ------------------------------------------------------------------------------
local function stop_bridge_process()
  local pid = read_bridge_pid()
  if not pid then
    local ext_pid = tonumber(reaper.GetExtState(SECTION_NAME, KEY_PID))
    if ext_pid and ext_pid > 0 then pid = ext_pid end
  end

  if pid and is_process_alive(pid) then
    if is_windows then
      os.execute('taskkill /F /PID ' .. tostring(pid) .. ' >nul 2>&1')
    else
      os.execute('kill -9 ' .. tostring(pid) .. ' >/dev/null 2>&1')
    end
    log_bridge_action(string.format("Bridge-Prozess (PID %d) erfolgreich beendet.", pid))
  end

  if pid_file and file_exists(pid_file) then
    os.remove(pid_file)
  end
  reaper.SetExtState(SECTION_NAME, KEY_PID, "", true)
  reaper.SetExtState(SECTION_NAME, KEY_LAST_STATUS, "Gestoppt", true)
end

-- ------------------------------------------------------------------------------
-- Bridge starten (mit erzwungenem cwd, absolutem pythonw-Pfad & PID-Tracking)
-- ------------------------------------------------------------------------------
local function start_bridge_process(force_restart)
  if not bridge_script or not file_exists(bridge_script) then
    local err = "[FEHLER] bridge.py wurde nicht gefunden!"
    reaper.ShowConsoleMsg("[Ulanzi D100H Lifecycle] " .. err .. "\n")
    reaper.SetExtState(SECTION_NAME, KEY_LAST_STATUS, err, true)
    log_bridge_action(err)
    return false
  end

  local existing_pid = read_bridge_pid()
  if existing_pid then
    if is_process_alive(existing_pid) then
      if not force_restart then
        -- Läuft bereits aktiv
        reaper.SetExtState(SECTION_NAME, KEY_PID, tostring(existing_pid), true)
        reaper.SetExtState(SECTION_NAME, KEY_LAST_STATUS, string.format("Läuft aktiv (PID %d)", existing_pid), true)
        return true
      else
        -- Gezielter Neustart gewünscht
        stop_bridge_process()
      end
    else
      -- Verwaiste PID bereinigen!
      log_bridge_action(string.format("Verwaiste PID %d bereinigt (Prozess war inaktiv).", existing_pid))
      if pid_file and file_exists(pid_file) then
        os.remove(pid_file)
      end
    end
  end

  local py_exe = find_pythonw_executable()
  local launch_cmd = ""

  if is_windows then
    local win_bridge_dir = bridge_dir:gsub("/", "\\")
    local win_bridge_script = bridge_script:gsub("/", "\\")
    local win_py = py_exe:gsub("/", "\\")
    
    -- Erzwungener Wechsel in das Bridge-Verzeichnis (cwd) und fensterloser Start via start "" /B
    if win_py:find(" ") then
      launch_cmd = string.format('cmd.exe /c "cd /d "%s" && start "" /B "%s" "%s" --auto-exit-with-reaper"', win_bridge_dir, win_py, win_bridge_script)
    else
      launch_cmd = string.format('cmd.exe /c "cd /d "%s" && start "" /B %s "%s" --auto-exit-with-reaper"', win_bridge_dir, win_py, win_bridge_script)
    end
  else
    launch_cmd = string.format('cd "%s" && %s "%s" --auto-exit-with-reaper >/dev/null 2>&1 &', bridge_dir, py_exe, bridge_script)
  end

  reaper.SetExtState(SECTION_NAME, KEY_LAST_CMD, launch_cmd, true)
  log_bridge_action("Startbefehl ausgeführt: " .. launch_cmd)

  os.execute(launch_cmd)

  -- Kurze Pause für PID-Erstellung
  local start_time = os.clock()
  local new_pid = nil
  while (os.clock() - start_time) < 0.8 do
    new_pid = read_bridge_pid()
    if new_pid and is_process_alive(new_pid) then break end
  end

  if new_pid and is_process_alive(new_pid) then
    reaper.SetExtState(SECTION_NAME, KEY_PID, tostring(new_pid), true)
    reaper.SetExtState(SECTION_NAME, KEY_LAST_STATUS, string.format("Erfolgreich gestartet (PID %d)", new_pid), true)
    log_bridge_action(string.format("Bridge erfolgreich aktiv mit PID %d.", new_pid))
  else
    reaper.SetExtState(SECTION_NAME, KEY_LAST_STATUS, "Startbefehl abgesetzt (Prüfung ausstehend)", true)
    log_bridge_action("Startbefehl gesendet. PID-Erstellung wird im nächsten Defer-Zyklus verifiziert.")
  end

  return true
end

-- ------------------------------------------------------------------------------
-- Action Toolbar State & Lifecycle Registrierung
-- ------------------------------------------------------------------------------
local _, _, sec, cmd = reaper.get_action_context()
local has_cmd = (sec and cmd and sec >= 0 and cmd > 0)

if has_cmd then
  reaper.SetToggleCommandState(sec, cmd, 1)
  reaper.RefreshToolbar2(sec, cmd)
end

-- Beim Beenden von REAPER oder Skript-Stopp die Bridge sauber beenden
reaper.atexit(function()
  stop_bridge_process()
  if has_cmd then
    reaper.SetToggleCommandState(sec, cmd, 0)
    reaper.RefreshToolbar2(sec, cmd)
  end
end)

-- Starte Bridge beim Laden dieses Skripts
start_bridge_process(false)

-- ------------------------------------------------------------------------------
-- Schlanke Defer-Schleife (hält das Skript aktiv und überwacht die Bridge)
-- ------------------------------------------------------------------------------
local tick_count = 0
local function main_loop()
  tick_count = tick_count + 1

  -- Alle ~180 Ticks (ca. 6 Sekunden bei 30Hz) prüfen ob Bridge noch lebt
  if tick_count % 180 == 0 then
    local current_pid = read_bridge_pid()
    if not (current_pid and is_process_alive(current_pid)) then
      -- Automatische Bereinigung und Neustart falls REAPER noch geöffnet ist
      start_bridge_process(false)
    else
      reaper.SetExtState(SECTION_NAME, KEY_PID, tostring(current_pid), true)
      reaper.SetExtState(SECTION_NAME, KEY_LAST_STATUS, string.format("Läuft aktiv (PID %d)", current_pid), true)
    end
  end

  reaper.defer(main_loop)
end

-- Defer starten
reaper.defer(main_loop)
