-- ==============================================================================
-- Dateipfad: reapack/Scripts/FK_UlanziD100H_Bridge_AutoLifecycle.lua
-- Zweck:     Einmaliger Hintergrund-Start der Ulanzi Python OSC Bridge beim REAPER-Start (Windows & macOS)
-- Version:   1.6.0
-- Stand:     2026-11-30 17:22:00
-- Autor:     Frank Kuempel (FK)
-- Lizenz:    MIT
-- ==============================================================================
-- @description Ulanzi D100H OSC Bridge Background Auto-Start (Linear Single-Shot)
-- @author Frank Kuempel (FK)
-- @version 1.6.0
-- @changelog v1.6.0: macOS- & Windows-Unterstützung, Entfernung lokaler Entwicklungspfade, linearer Single-Shot-Start
-- @about
--   # Ulanzi D100H OSC Bridge Auto-Start (v1.6.0)
--   Synchronisiert beim Öffnen von REAPER (Windows & macOS) einmalig die Konfiguration (reaper.ini),
--   startet die Python-OSC-Bridge genau einmal ohne sichtbares Konsolenfenster im
--   Hintergrund via reaper.ExecProcess(cmd, -2) und beendet sich sofort selbst.
--   
--   Besonderheiten (v1.6.0):
--   - Unterstützt ausschließlich Windows (pythonw.exe / reaper.exe) und macOS (.venv/bin/python3 / python3 / REAPER)
--   - Single Source of Truth: Liest den autoritativen Listen-Port direkt aus reaper.ini
--   - Linearer Einmal-Start ohne defer()-Schleife und ohne Subprozess-Pumpen (kein tasklist, kein io.popen, kein os.execute)
--   - Auto-Exit der Python-Bridge beim Schließen von REAPER via --auto-exit-with-reaper Watchdog
-- @provides
--   [main] .

local SECTION_NAME = "UlanziD100H_OSC"
local KEY_BRIDGE_PATH = "BridgeScriptPath"
local KEY_PYTHON_PATH = "PythonPath"
local KEY_LAST_CMD = "BridgeLastCmd"
local KEY_LAST_STATUS = "BridgeLastStatus"
local KEY_LAST_LOG = "BridgeLastLog"
local KEY_PID = "BridgePid"
local KEY_LAST_PORT = "BridgeLastPort"
local is_windows = (reaper.GetOS():match("Win") ~= nil)

-- ------------------------------------------------------------------------------
-- Hilfsfunktionen: Dateisystem & Pfade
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

  -- 3. REAPER-Standardpfade & ReaPack-Data-Verzeichnis prüfen
  local res_path = reaper.GetResourcePath()
  local standard_candidates = {
    res_path .. "/Data/bridge/bridge.py",
    res_path .. "/Scripts/bridge/bridge.py",
    res_path .. "/Scripts/UlanziD100H/bridge/bridge.py"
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
-- ConfigSync Modul einbinden (reaper.ini als Single Source of Truth)
-- ------------------------------------------------------------------------------
local function get_config_sync_module()
  local script_source = debug.getinfo(1, "S").source
  if script_source and script_source:sub(1, 1) == "@" then
    local this_dir = get_directory(script_source:sub(2))
    local sync_candidates = {
      this_dir .. "/FK_UlanziD100H_ConfigSync.lua",
      reaper.GetResourcePath() .. "/Scripts/FK_UlanziD100H_ConfigSync.lua"
    }
    for _, sc in ipairs(sync_candidates) do
      if file_exists(sc) then
        local ok, mod = pcall(dofile, sc)
        if ok and type(mod) == "table" and mod.sync_configuration then
          return mod
        end
      end
    end
  end
  return nil
end

-- ------------------------------------------------------------------------------
-- OSC-Port aus reaper.ini ermitteln (mit kaskadierenden Fallbacks)
-- ------------------------------------------------------------------------------
local function resolve_osc_port()
  local ConfigSync = get_config_sync_module()
  if ConfigSync then
    local res = ConfigSync.sync_configuration(bridge_script)
    if res and res.effective_port then
      return res.effective_port
    end
  end

  -- Direkte reaper.ini Abfrage als robuster Fallback
  local ini_file = reaper.get_ini_file()
  if ini_file and file_exists(ini_file) then
    local f = io.open(ini_file, "r")
    if f then
      local in_reaper = false
      for line in f:lines() do
        local trimmed = line:match("^%s*(.-)%s*$")
        if trimmed:sub(1, 1) == "[" then
          in_reaper = (trimmed:lower() == "[reaper]")
        elseif in_reaper and trimmed:lower():sub(1, 6) == "csurf_" then
          if trimmed:lower():find("ulanzi") and trimmed:find("OSC") then
            -- Port ermitteln
            local port_match = trimmed:match('OSC%s+"[^"]+"%s+%d+%s+(%d+)')
            local p = tonumber(port_match)
            if p and p >= 1024 and p <= 65535 then
              f:close()
              reaper.SetExtState(SECTION_NAME, "osc_port", tostring(p), true)
              return p
            end
          end
        end
      end
      f:close()
    end
  end

  -- Fallback auf REAPER ExtState
  local saved_port = tonumber(reaper.GetExtState(SECTION_NAME, "osc_port"))
  if saved_port and saved_port >= 1024 and saved_port <= 65535 then
    return saved_port
  end

  -- Fallback auf bridge/config.json
  if bridge_dir and bridge_dir ~= "" then
    local cfg_file = bridge_dir .. "/config.json"
    if file_exists(cfg_file) then
      local f = io.open(cfg_file, "r")
      if f then
        local c = f:read("*a")
        f:close()
        local p = tonumber(c:match('"reaper_port"%s*:%s*(%d+)'))
        if p and p >= 1024 and p <= 65535 then
          return p
        end
      end
    end
  end

  return 8000
end

-- ------------------------------------------------------------------------------
-- PythonW Executable lokalisieren (ExtState -> Venv -> Standardpfade -> Fallback)
-- ------------------------------------------------------------------------------
local function find_pythonw_executable()
  -- 1. Benutzerdefinierter Pfad aus ExtState
  local custom = reaper.GetExtState(SECTION_NAME, KEY_PYTHON_PATH)
  if custom and custom ~= "" and file_exists(custom) then
    return normalize_path(custom)
  end

  if not is_windows then
    -- macOS: .venv/bin/python3 -> Homebrew / System python3 -> Fallback
    local venv_py = bridge_dir .. "/.venv/bin/python3"
    if file_exists(venv_py) then return normalize_path(venv_py) end
    local mac_py = {
      "/opt/homebrew/bin/python3",
      "/usr/local/bin/python3",
      "/usr/bin/python3"
    }
    for _, p in ipairs(mac_py) do
      if file_exists(p) then
        reaper.SetExtState(SECTION_NAME, KEY_PYTHON_PATH, p, true)
        return p
      end
    end
    return "python3"
  end

  -- Windows:
  -- 2. Virtuelle Umgebung .venv im bridge-Ordner
  local venv_py = bridge_dir .. "/.venv/Scripts/pythonw.exe"
  if file_exists(venv_py) then return normalize_path(venv_py) end

  -- 3. Standard-Installationspfade auf Windows prüfen (ohne io.popen/Shell-Aufruf)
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

  return "pythonw"
end

-- ------------------------------------------------------------------------------
-- PID-Datei rein über Dateisystem lesen (kein tasklist, keine Subprozesse)
-- ------------------------------------------------------------------------------
local function read_bridge_pid()
  if not pid_file or not file_exists(pid_file) then return nil end
  local f = io.open(pid_file, "r")
  if not f then return nil end
  local content = f:read("*a")
  f:close()
  local pid = tonumber(content:match("%d+"))
  if pid and pid > 0 then
    return pid
  end
  return nil
end

-- ------------------------------------------------------------------------------
-- Einmaliger linearer Bridge-Start (ohne defer-Schleife, ohne tasklist)
-- ------------------------------------------------------------------------------
local function start_bridge_once()
  if not bridge_script or not file_exists(bridge_script) then
    local err = "[FEHLER] bridge.py wurde nicht gefunden!"
    reaper.ShowConsoleMsg("[Ulanzi D100H Lifecycle] " .. err .. "\n")
    reaper.SetExtState(SECTION_NAME, KEY_LAST_STATUS, err, true)
    log_bridge_action(err)
    return false
  end

  -- Konfiguration einmalig gegen reaper.ini synchronisieren
  local port = resolve_osc_port()

  -- Einmalig per io.open prüfen, ob bereits eine gültige bridge.pid existiert
  local existing_pid = read_bridge_pid()
  if existing_pid then
    reaper.SetExtState(SECTION_NAME, KEY_PID, tostring(existing_pid), true)
    reaper.SetExtState(SECTION_NAME, KEY_LAST_PORT, tostring(port), true)
    reaper.SetExtState(SECTION_NAME, KEY_LAST_STATUS, string.format("Läuft aktiv (PID %d, Port %d)", existing_pid, port), true)
    log_bridge_action(string.format("Gültige bridge.pid gefunden (PID %d, Port %d). Überspringe Doppelstart.", existing_pid, port))
    return true
  end

  local py_exe = find_pythonw_executable()
  local pythonw_path = is_windows and py_exe:gsub("/", "\\") or py_exe
  local bridge_path = is_windows and bridge_script:gsub("/", "\\") or bridge_script
  local cmd = '"' .. pythonw_path .. '" "' .. bridge_path .. '" --port ' .. tostring(port) .. ' --auto-exit-with-reaper'

  reaper.SetExtState(SECTION_NAME, KEY_LAST_CMD, cmd, true)
  reaper.SetExtState(SECTION_NAME, KEY_LAST_PORT, tostring(port), true)
  reaper.SetExtState(SECTION_NAME, KEY_LAST_STATUS, string.format("Startbefehl gesendet (Port %d)", port), true)
  log_bridge_action(string.format("Einmaliger Hintergrundstart via ExecProcess (Port %d): %s", port, cmd))

  -- Genauer Einmal-Start im Hintergrund; bridge.py beendet sich per --auto-exit-with-reaper selbst
  reaper.ExecProcess(cmd, -2)
  return true
end

-- Linearer Einmal-Durchlauf ohne defer-Schleife und ohne atexit-Cleanup
start_bridge_once()
