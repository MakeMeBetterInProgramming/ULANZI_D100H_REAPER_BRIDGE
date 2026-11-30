-- ==============================================================================
-- Dateipfad: reapack/Scripts/FK_UlanziD100H_Bridge_AutoLifecycle.lua
-- Zweck:     Automatischer Hintergrund-Start & -Stopp der Ulanzi Python OSC Bridge
-- Version:   1.1.0
-- Stand:     2026-11-28 16:15:00
-- Autor:     Frank Kuempel (FK)
-- Lizenz:    MIT
-- ==============================================================================
-- @description Ulanzi D100H OSC Bridge Background Auto-Lifecycle (Auto-Start / Auto-Stop)
-- @author Frank Kuempel (FK)
-- @version 1.1.0
-- @changelog v1.1.0: Unterstützung für 26 Eingänge (Single/Double/Triple Press Matrix), fensterloser Start via pythonw & REAPER atexit-Cleanup
-- @about
--   # Ulanzi D100H OSC Bridge Auto-Lifecycle
--   Startet die Python-OSC-Bridge beim Öffnen von REAPER automatisch und ohne sichtbares
--   Konsolenfenster im Hintergrund und beendet sie beim Schließen von REAPER sauber via reaper.atexit.
--   
--   Kann entweder direkt über REAPERs __startup.lua eingebunden oder als persistent
--   laufendes Hintergrund-Skript in der Action-Liste gestartet werden.
-- @provides
--   [main] .

local SECTION_NAME = "UlanziD100H_OSC"
local KEY_BRIDGE_PATH = "BridgeScriptPath"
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
-- Bridge starten (fensterlos via pythonw unter Windows bzw. daemon unter macOS/Linux)
-- ------------------------------------------------------------------------------
local function start_bridge_process()
  if not bridge_script or not file_exists(bridge_script) then
    reaper.ShowConsoleMsg("[Ulanzi D100H Lifecycle] FEHLER: bridge.py wurde nicht gefunden!\n")
    return false
  end

  local existing_pid = read_bridge_pid()
  if existing_pid and is_process_alive(existing_pid) then
    -- Bridge läuft bereits, kein Doppelstart nötig
    return true
  end

  -- Lösche veraltete PID-Datei falls Prozess tot ist
  if pid_file and file_exists(pid_file) then
    os.remove(pid_file)
  end

  local py_exe = "pythonw.exe"
  if is_windows then
    -- Prüfe ob virtuelle Umgebung .venv existiert
    local venv_py = bridge_dir .. "/.venv/Scripts/pythonw.exe"
    if file_exists(venv_py) then
      py_exe = '"' .. venv_py .. '"'
    else
      py_exe = "pythonw"
    end
    -- Windows: start "" /b startet den Prozess komplett ohne CMD-Fenster
    local launch_cmd = string.format('start "" /b %s "%s" --auto-exit-with-reaper', py_exe, bridge_script)
    os.execute(launch_cmd)
  else
    local venv_py = bridge_dir .. "/.venv/bin/python3"
    if file_exists(venv_py) then
      py_exe = '"' .. venv_py .. '"'
    else
      py_exe = "python3"
    end
    local launch_cmd = string.format('%s "%s" --auto-exit-with-reaper >/dev/null 2>&1 &', py_exe, bridge_script)
    os.execute(launch_cmd)
  end

  return true
end

-- ------------------------------------------------------------------------------
-- Bridge beenden (atexit-Cleanup)
-- ------------------------------------------------------------------------------
local function stop_bridge_process()
  local pid = read_bridge_pid()
  if pid and is_process_alive(pid) then
    if is_windows then
      os.execute('taskkill /F /PID ' .. tostring(pid) .. ' >nul 2>&1')
    else
      os.execute('kill -9 ' .. tostring(pid) .. ' >/dev/null 2>&1')
    end
  end
  if pid_file and file_exists(pid_file) then
    os.remove(pid_file)
  end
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
start_bridge_process()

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
      -- Versuche automatischen Neustart falls REAPER noch geöffnet ist
      start_bridge_process()
    end
  end

  reaper.defer(main_loop)
end

-- Defer starten
reaper.defer(main_loop)
