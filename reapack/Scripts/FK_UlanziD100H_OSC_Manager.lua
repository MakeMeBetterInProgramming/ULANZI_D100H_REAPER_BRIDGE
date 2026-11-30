-- ==============================================================================
-- Dateipfad: reapack/Scripts/FK_UlanziD100H_OSC_Manager.lua
-- Zweck:     ReaImGui Konfigurations-Manager & Profil-Generator für Ulanzi D100H
-- Version:   1.0.5
-- Stand:     2026-11-28 15:51:20
-- Autor:     Frank Kuempel (FK)
-- Lizenz:    MIT
-- ==============================================================================
-- @description Ulanzi D100H OSC Manager
-- @author Frank Kuempel (FK)
-- @version 1.0.5
-- @changelog v1.0.5: Automatischer Start & Stopp der Python-OSC-Bridge mit REAPER (Autostart in __startup.lua, Live-Status, Prozess-Steuerung)
-- @about
--   # Ulanzi D100H OSC Manager
--   Interaktives ReaImGui-Konfigurationsfenster zur perfekten Integration des
--   Ulanzi D100H Hardware-Controllers (Drehregler mit Push + 7 Tasten) in REAPER.
--   
--   ### Hauptmerkmale:
--   - Visuelle Zuweisung aller 12 Eingänge (Dial Left/Right, Dial Press, Shift+Dial, Button 1-7)
--   - Unterstützung für native REAPER-Befehle, SWS-Actions und Custom Scripts
--   - Drehregler-Modi: Timeline-Scrubbing, Horizontal/Vertikal-Zoom, Track-Volume/Pan oder Custom Actions
--   - 1-Klick-Installation der passenden `.ReaperOSC`-Patterndatei im REAPER OSC-Verzeichnis
--   - 1-Klick-Export der Tastaturbelegungstabelle für Ulanzi Studio (Ctrl+Alt+Shift+F13 bis F24)
--   - Synchronisation mit der Python HID-zu-OSC Bridge (`config.json`)
--   - Automatischer Start & Stopp der Python-OSC-Bridge via REAPER __startup.lua & Lifecycle-Skript
--   - Vordefinierte Presets für Transport, Navigation, Mixing und Audio-Editing
-- @provides
--   [main] .
--   [data] OSC/UlanziD100H.ReaperOSC

-- ------------------------------------------------------------------------------
-- 1. ReaImGui Abhängigkeitsprüfung mit detailliertem Fallback
-- ------------------------------------------------------------------------------
if not reaper.ImGui_CreateContext then
  local msg = "ReaImGui ist nicht installiert oder nicht aktiviert!\n\n" ..
              "Der Ulanzi D100H OSC Manager benötigt die Erweiterung 'ReaImGui'.\n\n" ..
              "Installation in 3 einfachen Schritten über ReaPack:\n" ..
              "1. Öffne im REAPER-Menü: Extensions > ReaPack > Browse packages\n" ..
              "2. Suche im Suchfeld nach 'ReaImGui'\n" ..
              "3. Klicke mit der rechten Maustaste auf 'ReaImGui: Dear ImGui for Cockos REAPER' > Install\n" ..
              "4. Klicke unten rechts auf 'Apply'\n" ..
              "5. Starte dieses Skript danach erneut.\n\n" ..
              "Möchtest du das REAPER-Ressourcenverzeichnis öffnen?"
  local ret = reaper.MB(msg, "Ulanzi D100H OSC Manager - ReaImGui erforderlich", 4)
  if ret == 6 then
    local res_path = reaper.GetResourcePath()
    if reaper.GetOS():match("Win") then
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
        local v = val[k] or val[tonumber(k)]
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
-- 3. Preset-Datenbank & Standardkonfiguration
-- ------------------------------------------------------------------------------
local DIAL_MODES = {
  "Timeline Scrubbing (/scrub)",
  "Horizontaler Zoom (/zoom/x)",
  "Vertikaler Zoom (/zoom/y)",
  "Lautstärke gewählter Track (/track/volume)",
  "Panorama gewählter Track (/track/pan)",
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
    use_native_windows_hook = true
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
    mode_idx = 0, -- 0: Scrub, 1: Zoom X, 2: Zoom Y, 3: Vol, 4: Pan, 5: Actions
    action_left_slow = 40140,  -- View: Scroll view left
    action_left_fast = 40142,  -- View: Scroll view left (fast)
    action_right_slow = 40141, -- View: Scroll view right
    action_right_fast = 40143, -- View: Scroll view right (fast)
    press_action = 40297,      -- Unselect all tracks/items/env points
    press_desc = "Unselect all tracks/items/envelope points"
  },
  dial_shift = {
    mode_idx = 1, -- Default: Zoom X bei gedrücktem Dial
    action_left_slow = 1011,   -- View: Zoom out horizontal
    action_left_fast = 1011,
    action_right_slow = 1012,  -- View: Zoom in horizontal
    action_right_fast = 1012
  },
  buttons = {
    { id = "button_1", key = "F18", action = 1007, desc = "Transport: Play", osc = "/action/1007" },
    { id = "button_2", key = "F19", action = 1016, desc = "Transport: Stop", osc = "/action/1016" },
    { id = "button_3", key = "F20", action = 1013, desc = "Transport: Record", osc = "/action/1013" },
    { id = "button_4", key = "F21", action = 40364, desc = "Options: Toggle metronome", osc = "/action/40364" },
    { id = "button_5", key = "F22", action = 40757, desc = "Item: Split items at edit cursor", osc = "/action/40757" },
    { id = "button_6", key = "F23", action = 40029, desc = "Edit: Undo", osc = "/action/40029" },
    { id = "button_7", key = "F24", action = 40030, desc = "Edit: Redo", osc = "/action/40030" }
  }
}

local PRESETS = {
  {
    name = "Preset 1: Standard Transport & Timeline Scrub",
    dial_mode = 0,
    shift_mode = 1,
    dial_press = 40297,
    buttons = {
      { action = 1007, desc = "Transport: Play" },
      { action = 1016, desc = "Transport: Stop" },
      { action = 1013, desc = "Transport: Record" },
      { action = 40364, desc = "Options: Toggle metronome" },
      { action = 40757, desc = "Item: Split items at edit cursor" },
      { action = 40029, desc = "Edit: Undo" },
      { action = 40030, desc = "Edit: Redo" }
    }
  },
  {
    name = "Preset 2: Navigation & Zooming",
    dial_mode = 1, -- Zoom X
    shift_mode = 2, -- Zoom Y
    dial_press = 40031, -- Zoom time selection
    buttons = {
      { action = 40042, desc = "Go to start of project" },
      { action = 40043, desc = "Go to end of project" },
      { action = 40172, desc = "Markers: Go to previous marker/project start" },
      { action = 40173, desc = "Markers: Go to next marker/project end" },
      { action = 40157, desc = "Insert marker at current position" },
      { action = 40029, desc = "Edit: Undo" },
      { action = 40030, desc = "Edit: Redo" }
    }
  },
  {
    name = "Preset 3: Mixer & Ausgewählter Track",
    dial_mode = 3, -- Track Volume
    shift_mode = 4, -- Track Pan
    dial_press = 6, -- Track: Toggle mute for selected tracks
    buttons = {
      { action = 7, desc = "Track: Toggle solo for selected tracks" },
      { action = 9, desc = "Track: Toggle record arm for selected tracks" },
      { action = 40285, desc = "Track: Go to next track" },
      { action = 40286, desc = "Track: Go to previous track" },
      { action = 40293, desc = "Track: View FX chain for current/last touched track" },
      { action = 40029, desc = "Edit: Undo" },
      { action = 40030, desc = "Edit: Redo" }
    }
  },
  {
    name = "Preset 4: Audio- & Item-Editing",
    dial_mode = 0, -- Scrub
    shift_mode = 1, -- Zoom X
    dial_press = 40757, -- Split at edit cursor
    buttons = {
      { action = 40035, desc = "Item: Select all items in current time selection" },
      { action = 40153, desc = "Item: Open in built-in MIDI editor" },
      { action = 40006, desc = "Item: Remove items" },
      { action = 40612, desc = "Item: Set item start to edit cursor (trim left)" },
      { action = 40613, desc = "Item: Set item end to edit cursor (trim right)" },
      { action = 40029, desc = "Edit: Undo" },
      { action = 40030, desc = "Edit: Redo" }
    }
  }
}

-- ------------------------------------------------------------------------------
-- 4. Statusvariablen & Dateipfade
-- ------------------------------------------------------------------------------
local state = {
  config = nil,
  status_msg = "",
  status_color = 0x55FF55FF,
  osc_file_exists = false,
  osc_file_path = "",
  osc_file_time = "",
  search_filter = "",
  selected_button_for_assign = 1,
  export_modal_open = false,
  preset_selected = 0,
  bridge_script_path = "",
  bridge_running = false,
  bridge_pid = nil,
  autostart_enabled = false
}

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

-- Lade gespeicherte Konfiguration aus REAPER ExtState oder Default
local function load_configuration()
  local ext = reaper.GetExtState("UlanziD100H_OSC", "MappingConfig")
  if ext and ext ~= "" then
    local parsed = JSON.parse(ext)
    if parsed and parsed.buttons then
      state.config = parsed
      return
    end
  end
  state.config = deep_copy(DEFAULT_CONFIG)
end

local function save_configuration()
  local json_str = JSON.stringify(state.config, "")
  reaper.SetExtState("UlanziD100H_OSC", "MappingConfig", json_str, true)
  state.status_msg = "Konfiguration erfolgreich in REAPER gespeichert!"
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
  local f = io.open(target_path, "w")
  if not f then
    state.status_msg = "Fehler beim Schreiben der Datei: " .. target_path
    state.status_color = 0xFF5555FF
    return false
  end

  local content = [[# ==============================================================================
# Dateipfad: OSC/UlanziD100H.ReaperOSC
# Zweck:     REAPER OSC Pattern-Konfigurationsdatei für Ulanzi D100H Controller
# Version:   1.0.5
# Generiert: ]] .. os.date("%Y-%m-%d %H:%M:%S") .. [[
# ==============================================================================

DEVICE_TRACK_COUNT 0
DEVICE_SEND_COUNT 0
DEVICE_RECEIVE_COUNT 0
DEVICE_FX_COUNT 0
DEVICE_FX_PARAM_COUNT 0
DEVICE_MARKER_COUNT 0
DEVICE_REGION_COUNT 0

# Transport-Steuerung
PLAY            t/play          b/play          t/ulanzi/button/play
STOP            t/stop          b/stop          t/ulanzi/button/stop
RECORD          t/record        b/record        t/ulanzi/button/record
PAUSE           t/pause         b/pause         t/ulanzi/button/pause
REPEAT          t/repeat        b/repeat        t/ulanzi/button/repeat

# Timeline-Scrubbing & Navigation (Rotary mit Beschleunigung)
SCRUB           r/scrub         r/ulanzi/dial/step      r/ulanzi/dial/scrub     r/ulanzi/dial/jog       r/jog

# Zoom-Steuerung (Horizontal & Vertikal)
ZOOM_X          r/zoom/x        r/ulanzi/dial/zoom_x
ZOOM_Y          r/zoom/y        r/ulanzi/dial/zoom_y

# Timeline-Scrollen
SCROLL_X        r/scroll/x      r/ulanzi/dial/scroll_x
SCROLL_Y        r/scroll/y      r/ulanzi/dial/scroll_y

# Ausgewählter Track (Volume, Pan, Mute, Solo, Rec-Arm)
TRACK_VOLUME    n/track/volume  r/track/volume  r/ulanzi/dial/volume
TRACK_PAN       n/track/pan     r/track/pan     r/ulanzi/dial/pan
TRACK_MUTE      t/track/mute    b/track/mute
TRACK_SOLO      t/track/solo    b/track/solo
TRACK_REC_ARM   t/track/recarm  b/track/recarm

# Universelle REAPER Action-Trigger
ACTION          t/action/@      s/action/str    t/ulanzi/action/@       t/ulanzi/button/@
]]

  f:write(content)
  f:close()
  check_osc_file_status()
  state.status_msg = "UlanziD100H.ReaperOSC erfolgreich in OSC/ installiert!"
  state.status_color = 0x55FF55FF
  return true
end

-- ------------------------------------------------------------------------------
-- Bridge-Prozess, PID-Tracking & Autostart Management
-- ------------------------------------------------------------------------------
local function auto_detect_bridge_path()
  local saved_path = reaper.GetExtState("UlanziD100H_OSC", "BridgeScriptPath")
  local function file_exists(p)
    if not p or p == "" then return false end
    local f = io.open(p, "r")
    if f then f:close() return true end
    return false
  end

  if saved_path and saved_path ~= "" and file_exists(saved_path) then
    state.bridge_script_path = saved_path:gsub("\\", "/")
    return state.bridge_script_path
  end

  local candidates = {
    "f:/MAKER/ANTIGRAVITY/ULANZI_DH100_REAPER/bridge/bridge.py",
    "F:/MAKER/ANTIGRAVITY/ULANZI_DH100_REAPER/bridge/bridge.py",
    reaper.GetResourcePath() .. "/Scripts/bridge/bridge.py",
    reaper.GetResourcePath() .. "/Scripts/UlanziD100H/bridge/bridge.py"
  }
  local script_source = debug.getinfo(1, "S").source
  if script_source and script_source:sub(1, 1) == "@" then
    local this_dir = script_source:sub(2):match("^(.*)[/\\].*") or ""
    table.insert(candidates, 1, this_dir .. "/../../bridge/bridge.py")
    table.insert(candidates, 2, this_dir .. "/../bridge/bridge.py")
    table.insert(candidates, 3, this_dir .. "/bridge/bridge.py")
  end

  for _, c in ipairs(candidates) do
    if file_exists(c) then
      local normalized = c:gsub("\\", "/")
      state.bridge_script_path = normalized
      reaper.SetExtState("UlanziD100H_OSC", "BridgeScriptPath", normalized, true)
      return normalized
    end
  end

  return nil
end

local function check_bridge_status()
  state.bridge_running = false
  state.bridge_pid = nil
  if not state.bridge_script_path or state.bridge_script_path == "" then
    return
  end
  local b_dir = state.bridge_script_path:match("^(.*)[/\\].*") or ""
  local pid_file = b_dir ~= "" and (b_dir .. "/bridge.pid") or nil
  if pid_file then
    local f = io.open(pid_file, "r")
    if f then
      local txt = f:read("*a")
      f:close()
      local pid = tonumber(txt:match("%d+"))
      if pid and pid > 0 then
        local is_alive = false
        if reaper.GetOS():match("Win") then
          local res = os.execute('tasklist /FI "PID eq ' .. tostring(pid) .. '" 2>nul | findstr /I "' .. tostring(pid) .. '" >nul')
          is_alive = (res == 0 or res == true)
        else
          local res = os.execute('kill -0 ' .. tostring(pid) .. ' 2>/dev/null')
          is_alive = (res == 0 or res == true)
        end
        if is_alive then
          state.bridge_running = true
          state.bridge_pid = pid
        end
      end
    end
  end
end

local function start_bridge_manual()
  if not state.bridge_script_path or state.bridge_script_path == "" then
    auto_detect_bridge_path()
  end
  if not state.bridge_script_path or state.bridge_script_path == "" then
    state.status_msg = "FEHLER: bridge.py Pfad nicht gefunden! Bitte manuell eintragen."
    state.status_color = 0xFF5555FF
    return
  end

  local is_win = (reaper.GetOS():match("Win") ~= nil)
  local b_dir = state.bridge_script_path:match("^(.*)[/\\].*") or ""
  local venv_py = is_win and (b_dir .. "/.venv/Scripts/pythonw.exe") or (b_dir .. "/.venv/bin/python3")
  local f_test = io.open(venv_py, "r")
  local py_exe
  if f_test then
    f_test:close()
    py_exe = '"' .. venv_py .. '"'
  else
    py_exe = is_win and "pythonw" or "python3"
  end

  if is_win then
    os.execute(string.format('start "" /b %s "%s" --auto-exit-with-reaper', py_exe, state.bridge_script_path))
  else
    os.execute(string.format('%s "%s" --auto-exit-with-reaper >/dev/null 2>&1 &', py_exe, state.bridge_script_path))
  end
  state.status_msg = "Bridge-Startbefehl gesendet. Prüfe Prozess-Status..."
  state.status_color = 0x55FF55FF
  check_bridge_status()
end

local function stop_bridge_manual()
  check_bridge_status()
  if state.bridge_running and state.bridge_pid then
    if reaper.GetOS():match("Win") then
      os.execute('taskkill /F /PID ' .. tostring(state.bridge_pid) .. ' >nul 2>&1')
    else
      os.execute('kill -9 ' .. tostring(state.bridge_pid) .. ' >/dev/null 2>&1')
    end
    state.status_msg = "Bridge (PID " .. tostring(state.bridge_pid) .. ") erfolgreich beendet."
    state.status_color = 0xFFAA00FF
  else
    state.status_msg = "Keine aktive Bridge gefunden."
    state.status_color = 0x888888FF
  end
  local b_dir = state.bridge_script_path and state.bridge_script_path:match("^(.*)[/\\].*") or ""
  local pid_file = b_dir ~= "" and (b_dir .. "/bridge.pid") or nil
  if pid_file then os.remove(pid_file) end
  check_bridge_status()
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

  local s_idx = content:find(start_tag, 1, true)
  local e_idx = content:find(end_tag, 1, true)
  if s_idx and e_idx and e_idx > s_idx then
    local before = content:sub(1, s_idx - 1)
    local after = content:sub(e_idx + #end_tag)
    content = before .. after
  end

  if enable then
    local block = "\n" .. start_tag .. "\n" ..
      '-- Automatischer Start der Ulanzi D100H OSC Bridge via Lifecycle-Skript\n' ..
      'local _ulanzi_script = reaper.GetResourcePath() .. "/Scripts/FK_UlanziD100H_Bridge_AutoLifecycle.lua"\n' ..
      'if reaper.file_exists and reaper.file_exists(_ulanzi_script) then\n' ..
      '  dofile(_ulanzi_script)\n' ..
      'elseif io.open(_ulanzi_script, "r") then\n' ..
      '  local _f = io.open(_ulanzi_script, "r"); _f:close(); dofile(_ulanzi_script)\n' ..
      'end\n' ..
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
      state.status_msg = "Autostart in __startup.lua aktiviert!"
      state.status_color = 0x55FF55FF
    else
      state.status_msg = "Autostart in __startup.lua deaktiviert."
      state.status_color = 0xFFAA00FF
    end
  else
    state.status_msg = "FEHLER: Konnte __startup.lua nicht schreiben!"
    state.status_color = 0xFF5555FF
  end
end

-- Ermittle Action-Namen über REAPER API
local function resolve_action_name(action_id)
  if not action_id then return "(Nicht zugewiesen)" end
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

-- Erzeuge Export-Tabelle für Ulanzi Studio
local function generate_ulanzi_studio_table_text()
  local lines = {}
  table.insert(lines, "================================================================================")
  table.insert(lines, " ULANZI STUDIO HOTKEY-MAPPING FÜR ULANZI D100H (REAPER OSC BRIDGE)")
  table.insert(lines, "================================================================================")
  table.insert(lines, string.format("%-26s | %-24s | %s", "D100H Hardware-Eingang", "Tastatur-Shortcut", "REAPER Funktion / OSC"))
  table.insert(lines, string.rep("-", 80))
  
  local dial_mode_name = DIAL_MODES[(state.config.dial.mode_idx or 0) + 1]
  local shift_mode_name = DIAL_MODES[(state.config.dial_shift.mode_idx or 1) + 1]
  
  table.insert(lines, string.format("%-26s | %-24s | %s", "Dial Left (Drehen links)", "Ctrl+Alt+Shift+F13", dial_mode_name .. " [-]"))
  table.insert(lines, string.format("%-26s | %-24s | %s", "Dial Right (Drehen rechts)", "Ctrl+Alt+Shift+F14", dial_mode_name .. " [+]"))
  table.insert(lines, string.format("%-26s | %-24s | %s", "Dial Press (Klick)", "Ctrl+Alt+Shift+F15", resolve_action_name(state.config.dial.press_action)))
  table.insert(lines, string.format("%-26s | %-24s | %s", "Dial Press + Rotate Left", "Ctrl+Alt+Shift+F16", shift_mode_name .. " [-]"))
  table.insert(lines, string.format("%-26s | %-24s | %s", "Dial Press + Rotate Right", "Ctrl+Alt+Shift+F17", shift_mode_name .. " [+]"))
  
  for i = 1, 7 do
    local btn = state.config.buttons[i]
    local name = btn and resolve_action_name(btn.action) or "(Nicht zugewiesen)"
    table.insert(lines, string.format("%-26s | %-24s | %s", "Button " .. i, "Ctrl+Alt+Shift+F" .. (17 + i), name))
  end
  table.insert(lines, string.rep("=", 80))
  table.insert(lines, "\nHinweis für Ulanzi Studio:")
  table.insert(lines, "1. Wähle im Ulanzi Studio für jede Taste den Typ 'Hotkey' / 'Shortcut'.")
  table.insert(lines, "2. Drücke Strg + Alt + Umschalt + die jeweilige Taste F13 bis F24.")
  table.insert(lines, "3. Starte die Python Bridge im Hintergrund (start_bridge_windows.bat).")
  return table.concat(lines, "\n")
end

-- Erzeuge Brücken-JSON für config.json
local function build_bridge_json_table()
  local cfg = deep_copy(state.config)
  -- Erstelle vollständiges mapping-Dictionary für bridge.py
  local mappings = {}
  
  -- Dial Left / Right
  local dial_mode = cfg.dial.mode_idx or 0
  if dial_mode == 0 then
    mappings["dial_left"] = { hotkey = "ctrl+alt+shift+f13", type = "rotary", osc_address = "/ulanzi/dial/step", base_value = -1.0, mode = "osc_step" }
    mappings["dial_right"] = { hotkey = "ctrl+alt+shift+f14", type = "rotary", osc_address = "/ulanzi/dial/step", base_value = 1.0, mode = "osc_step" }
  elseif dial_mode == 1 then
    mappings["dial_left"] = { hotkey = "ctrl+alt+shift+f13", type = "rotary", osc_address = "/zoom/x", base_value = -1.0, mode = "osc_step" }
    mappings["dial_right"] = { hotkey = "ctrl+alt+shift+f14", type = "rotary", osc_address = "/zoom/x", base_value = 1.0, mode = "osc_step" }
  elseif dial_mode == 2 then
    mappings["dial_left"] = { hotkey = "ctrl+alt+shift+f13", type = "rotary", osc_address = "/zoom/y", base_value = -1.0, mode = "osc_step" }
    mappings["dial_right"] = { hotkey = "ctrl+alt+shift+f14", type = "rotary", osc_address = "/zoom/y", base_value = 1.0, mode = "osc_step" }
  elseif dial_mode == 3 then
    mappings["dial_left"] = { hotkey = "ctrl+alt+shift+f13", type = "rotary", osc_address = "/track/volume", base_value = -0.02, mode = "osc_step" }
    mappings["dial_right"] = { hotkey = "ctrl+alt+shift+f14", type = "rotary", osc_address = "/track/volume", base_value = 0.02, mode = "osc_step" }
  elseif dial_mode == 4 then
    mappings["dial_left"] = { hotkey = "ctrl+alt+shift+f13", type = "rotary", osc_address = "/track/pan", base_value = -0.02, mode = "osc_step" }
    mappings["dial_right"] = { hotkey = "ctrl+alt+shift+f14", type = "rotary", osc_address = "/track/pan", base_value = 0.02, mode = "osc_step" }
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
    desc = resolve_action_name(cfg.dial.press_action)
  }

  -- Dial Shift Left / Right (Press + Rotate)
  local shift_mode = cfg.dial_shift.mode_idx or 1
  if shift_mode == 0 then
    mappings["dial_shift_left"] = { hotkey = "ctrl+alt+shift+f16", type = "rotary", osc_address = "/ulanzi/dial/step", base_value = -1.0, mode = "osc_step" }
    mappings["dial_shift_right"] = { hotkey = "ctrl+alt+shift+f17", type = "rotary", osc_address = "/ulanzi/dial/step", base_value = 1.0, mode = "osc_step" }
  elseif shift_mode == 1 then
    mappings["dial_shift_left"] = { hotkey = "ctrl+alt+shift+f16", type = "rotary", osc_address = "/zoom/x", base_value = -1.0, mode = "osc_step" }
    mappings["dial_shift_right"] = { hotkey = "ctrl+alt+shift+f17", type = "rotary", osc_address = "/zoom/x", base_value = 1.0, mode = "osc_step" }
  elseif shift_mode == 2 then
    mappings["dial_shift_left"] = { hotkey = "ctrl+alt+shift+f16", type = "rotary", osc_address = "/zoom/y", base_value = -1.0, mode = "osc_step" }
    mappings["dial_shift_right"] = { hotkey = "ctrl+alt+shift+f17", type = "rotary", osc_address = "/zoom/y", base_value = 1.0, mode = "osc_step" }
  elseif shift_mode == 3 then
    mappings["dial_shift_left"] = { hotkey = "ctrl+alt+shift+f16", type = "rotary", osc_address = "/track/volume", base_value = -0.02, mode = "osc_step" }
    mappings["dial_shift_right"] = { hotkey = "ctrl+alt+shift+f17", type = "rotary", osc_address = "/track/volume", base_value = 0.02, mode = "osc_step" }
  elseif shift_mode == 4 then
    mappings["dial_shift_left"] = { hotkey = "ctrl+alt+shift+f16", type = "rotary", osc_address = "/track/pan", base_value = -0.02, mode = "osc_step" }
    mappings["dial_shift_right"] = { hotkey = "ctrl+alt+shift+f17", type = "rotary", osc_address = "/track/pan", base_value = 0.02, mode = "osc_step" }
  else
    mappings["dial_shift_left"] = { hotkey = "ctrl+alt+shift+f16", type = "rotary", mode = "action", reaper_action_slow = cfg.dial_shift.action_left_slow, reaper_action_fast = cfg.dial_shift.action_left_fast }
    mappings["dial_shift_right"] = { hotkey = "ctrl+alt+shift+f17", type = "rotary", mode = "action", reaper_action_slow = cfg.dial_shift.action_right_slow, reaper_action_fast = cfg.dial_shift.action_right_fast }
  end

  -- Buttons 1 bis 7
  for i = 1, 7 do
    local btn = cfg.buttons[i]
    mappings["button_" .. i] = {
      hotkey = "ctrl+alt+shift+f" .. (17 + i),
      type = "button",
      osc_address = "/action/" .. tostring(btn.action or 1007),
      osc_arg = 1.0,
      desc = resolve_action_name(btn.action)
    }
  end

  return {
    network = cfg.network,
    behavior = cfg.behavior,
    acceleration = cfg.acceleration,
    mappings = mappings
  }
end

-- ------------------------------------------------------------------------------
-- 5. ReaImGui GUI Render-Schleife
-- ------------------------------------------------------------------------------
local ctx = reaper.ImGui_CreateContext("Ulanzi D100H OSC Manager")
load_configuration()
check_osc_file_status()
auto_detect_bridge_path()
check_bridge_status()
check_autostart_status()

local function apply_preset(idx)
  local preset = PRESETS[idx + 1]
  if not preset then return end
  state.config.dial.mode_idx = preset.dial_mode
  state.config.dial_shift.mode_idx = preset.shift_mode
  state.config.dial.press_action = preset.dial_press
  for i = 1, 7 do
    if preset.buttons[i] then
      state.config.buttons[i].action = preset.buttons[i].action
      state.config.buttons[i].desc = preset.buttons[i].desc
    end
  end
  save_configuration()
  state.status_msg = "Preset angewendet: " .. preset.name
  state.status_color = 0x55FF55FF
end

local function loop()
  reaper.ImGui_SetNextWindowSize(ctx, 760, 640, reaper.ImGui_Cond_FirstUseEver())
  local visible, open = reaper.ImGui_Begin(ctx, "Ulanzi D100H OSC Manager v1.0.5", true)
  
  if visible then
    -- Header & Status
    reaper.ImGui_TextColored(ctx, 0x4DA6FFFF, "Ulanzi D100H Hardware-Controller / REAPER OSC Bridge")
    reaper.ImGui_Text(ctx, "Bidirektionale OSC-Integration mit Drehregler-Beschleunigung & Hotkey-Unterdrückung.")
    reaper.ImGui_Separator(ctx)

    if reaper.ImGui_BeginTabBar(ctx, "MainTabs") then
      -- TAB 1: Hardware-Mapping
      if reaper.ImGui_BeginTabItem(ctx, "Hardware-Mapping") then
        -- Preset-Auswahl
        reaper.ImGui_Spacing(ctx)
        reaper.ImGui_TextColored(ctx, 0xFFAA00FF, "Konfigurations-Presets:")
        local preset_names = ""
        for i, p in ipairs(PRESETS) do
          preset_names = preset_names .. p.name .. "\0"
        end
        preset_names = preset_names .. "\0"
        
        local p_changed, p_new = reaper.ImGui_Combo(ctx, "Preset laden", state.preset_selected, preset_names)
        if p_changed then
          state.preset_selected = p_new
          apply_preset(p_new)
        end
        
        reaper.ImGui_Separator(ctx)
        reaper.ImGui_Spacing(ctx)

        -- 1. Drehregler-Sektion
        reaper.ImGui_TextColored(ctx, 0x00FFCCFF, "[Drehregler / Dial Configuration]")
        
        -- Normal Dial Mode
        local modes_str = table.concat(DIAL_MODES, "\0") .. "\0"
        local d_changed, d_new = reaper.ImGui_Combo(ctx, "Drehung (F13/F14)", state.config.dial.mode_idx or 0, modes_str)
        if d_changed then state.config.dial.mode_idx = d_new end

        if state.config.dial.mode_idx == 5 then
          local l_changed, l_val = reaper.ImGui_InputText(ctx, "Links-Aktion (Slow)", tostring(state.config.dial.action_left_slow or 40140))
          if l_changed then state.config.dial.action_left_slow = l_val end
          reaper.ImGui_SameLine(ctx)
          reaper.ImGui_TextDisabled(ctx, resolve_action_name(state.config.dial.action_left_slow))

          local r_changed, r_val = reaper.ImGui_InputText(ctx, "Rechts-Aktion (Slow)", tostring(state.config.dial.action_right_slow or 40141))
          if r_changed then state.config.dial.action_right_slow = r_val end
          reaper.ImGui_SameLine(ctx)
          reaper.ImGui_TextDisabled(ctx, resolve_action_name(state.config.dial.action_right_slow))
        end

        -- Dial Shift Mode (Press + Turn)
        local s_changed, s_new = reaper.ImGui_Combo(ctx, "Klick + Drehung (F16/F17)", state.config.dial_shift.mode_idx or 1, modes_str)
        if s_changed then state.config.dial_shift.mode_idx = s_new end

        -- Dial Press Action
        local p_changed2, p_val2 = reaper.ImGui_InputText(ctx, "Dial Klick (F15)", tostring(state.config.dial.press_action or 40297))
        if p_changed2 then state.config.dial.press_action = p_val2 end
        reaper.ImGui_SameLine(ctx)
        reaper.ImGui_TextDisabled(ctx, resolve_action_name(state.config.dial.press_action))

        reaper.ImGui_Separator(ctx)
        reaper.ImGui_Spacing(ctx)

        -- 2. Tasten-Sektion (Button 1 bis 7)
        reaper.ImGui_TextColored(ctx, 0x00FFCCFF, "[Hardware-Tasten 1 bis 7]")
        
        if reaper.ImGui_BeginTable(ctx, "ButtonsTable", 5, reaper.ImGui_TableFlags_Borders() | reaper.ImGui_TableFlags_RowBg()) then
          reaper.ImGui_TableSetupColumn(ctx, "Taste", reaper.ImGui_TableColumnFlags_WidthFixed(), 70)
          reaper.ImGui_TableSetupColumn(ctx, "Ulanzi Hotkey", reaper.ImGui_TableColumnFlags_WidthFixed(), 150)
          reaper.ImGui_TableSetupColumn(ctx, "Command-ID", reaper.ImGui_TableColumnFlags_WidthFixed(), 120)
          reaper.ImGui_TableSetupColumn(ctx, "Aktions-Bezeichnung", reaper.ImGui_TableColumnFlags_WidthStretch())
          reaper.ImGui_TableSetupColumn(ctx, "Test", reaper.ImGui_TableColumnFlags_WidthFixed(), 50)
          reaper.ImGui_TableHeadersRow(ctx)

          for i = 1, 7 do
            local btn = state.config.buttons[i]
            reaper.ImGui_TableNextRow(ctx)
            
            reaper.ImGui_TableSetColumnIndex(ctx, 0)
            reaper.ImGui_Text(ctx, "Taste " .. i)

            reaper.ImGui_TableSetColumnIndex(ctx, 1)
            reaper.ImGui_TextColored(ctx, 0xFFAA00FF, "Ctrl+Alt+Shift+F" .. (17 + i))

            reaper.ImGui_TableSetColumnIndex(ctx, 2)
            reaper.ImGui_PushID(ctx, i)
            local changed, new_id = reaper.ImGui_InputText(ctx, "##id", tostring(btn.action or ""))
            if changed then
              btn.action = tonumber(new_id) or new_id
              btn.desc = resolve_action_name(btn.action)
            end
            reaper.ImGui_PopID(ctx)

            reaper.ImGui_TableSetColumnIndex(ctx, 3)
            reaper.ImGui_Text(ctx, resolve_action_name(btn.action))

            reaper.ImGui_TableSetColumnIndex(ctx, 4)
            reaper.ImGui_PushID(ctx, 100 + i)
            if reaper.ImGui_Button(ctx, ">") then
              local num = tonumber(btn.action)
              if num then
                reaper.Main_OnCommand(num, 0)
              else
                local str_num = reaper.NamedCommandLookup(tostring(btn.action))
                if str_num > 0 then reaper.Main_OnCommand(str_num, 0) end
              end
            end
            reaper.ImGui_PopID(ctx)
          end
          reaper.ImGui_EndTable(ctx)
        end

        reaper.ImGui_Spacing(ctx)
        if reaper.ImGui_Button(ctx, "Konfiguration speichern", 180, 28) then
          save_configuration()
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, "Ulanzi Studio Tabelle exportieren", 230, 28) then
          state.export_modal_open = true
        end

        reaper.ImGui_EndTabItem(ctx)
      end

      -- TAB 2: OSC-Setup & Bridge-Sync
      if reaper.ImGui_BeginTabItem(ctx, "OSC & Bridge-Status") then
        reaper.ImGui_Spacing(ctx)
        reaper.ImGui_TextColored(ctx, 0x00FFCCFF, "[Status der REAPER OSC-Patterndatei]")
        
        if state.osc_file_exists then
          reaper.ImGui_TextColored(ctx, 0x55FF55FF, "OK: 'OSC/UlanziD100H.ReaperOSC' ist vorhanden!")
        else
          reaper.ImGui_TextColored(ctx, 0xFF5555FF, "FEHLT: 'OSC/UlanziD100H.ReaperOSC' wurde noch nicht in REAPER installiert!")
        end
        reaper.ImGui_TextDisabled(ctx, "Pfad: " .. state.osc_file_path)

        reaper.ImGui_Spacing(ctx)
        if reaper.ImGui_Button(ctx, "UlanziD100H.ReaperOSC jetzt generieren / aktualisieren", 340, 28) then
          install_osc_pattern_file()
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, "REAPER OSC-Einstellungen öffnen", 220, 28) then
          reaper.Main_OnCommand(40016, 0) -- Preferences
        end

        reaper.ImGui_Separator(ctx)
        reaper.ImGui_Spacing(ctx)

        reaper.ImGui_TextColored(ctx, 0x00FFCCFF, "[Netzwerk & Beschleunigungs-Parameter]")
        local ip_changed, ip_new = reaper.ImGui_InputText(ctx, "REAPER Host IP", state.config.network.reaper_ip or "127.0.0.1")
        if ip_changed then state.config.network.reaper_ip = ip_new end

        local port_changed, port_new = reaper.ImGui_InputText(ctx, "REAPER OSC Empfangs-Port", tostring(state.config.network.reaper_port or 8000))
        if port_changed then state.config.network.reaper_port = tonumber(port_new) or 8000 end

        local focus_changed, focus_new = reaper.ImGui_Checkbox(ctx, "Hotkeys nur bei REAPER-Vordergrundfenster ausführen", state.config.behavior.require_reaper_focus)
        if focus_changed then state.config.behavior.require_reaper_focus = focus_new end

        local supp_changed, supp_new = reaper.ImGui_Checkbox(ctx, "Hotkeys im System unterdrücken (verhindert Warntöne)", state.config.behavior.suppress_hotkeys)
        if supp_changed then state.config.behavior.suppress_hotkeys = supp_new end

        reaper.ImGui_Spacing(ctx)
        reaper.ImGui_TextColored(ctx, 0xFFAA00FF, "Drehregler-Beschleunigungskurve:")
        local acc = state.config.acceleration
        local SliderDouble = reaper.ImGui_SliderDouble or reaper.ImGui_SliderFloat
        local f_chg, f_val = SliderDouble(ctx, "Fast Multiplier", acc.fast_multiplier or 5.0, 1.0, 10.0, "%.1fx")
        if f_chg then acc.fast_multiplier = f_val end
        local m_chg, m_val = SliderDouble(ctx, "Medium Multiplier", acc.medium_multiplier or 2.5, 1.0, 5.0, "%.1fx")
        if m_chg then acc.medium_multiplier = m_val end

        reaper.ImGui_Spacing(ctx)
        if reaper.ImGui_Button(ctx, "Bridge config.json in Zwischenablage kopieren", 280, 28) then
          local bridge_cfg = build_bridge_json_table()
          reaper.ImGui_SetClipboardText(ctx, JSON.stringify(bridge_cfg, ""))
          state.status_msg = "config.json Inhalt in Zwischenablage kopiert!"
          state.status_color = 0x55FF55FF
        end

        reaper.ImGui_Separator(ctx)
        reaper.ImGui_Spacing(ctx)

        reaper.ImGui_TextColored(ctx, 0x00FFCCFF, "[Python OSC-Bridge Prozess & Autostart]")

        -- Bridge Pfad Eingabe & Suchen Button
        local path_changed, path_new = reaper.ImGui_InputText(ctx, "Pfad zu bridge.py", state.bridge_script_path or "")
        if path_changed then
          state.bridge_script_path = path_new
          reaper.SetExtState("UlanziD100H_OSC", "BridgeScriptPath", path_new, true)
          check_bridge_status()
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, "Pfad suchen", 100, 24) then
          local found = auto_detect_bridge_path()
          if found then
            state.status_msg = "Bridge-Pfad gefunden: " .. found
            state.status_color = 0x55FF55FF
            check_bridge_status()
          else
            state.status_msg = "bridge.py konnte nicht automatisch gefunden werden."
            state.status_color = 0xFF5555FF
          end
        end

        -- Bridge Statusanzeige
        if state.bridge_running then
          reaper.ImGui_TextColored(ctx, 0x55FF55FF, string.format("● Bridge-Status: LÄUFT AKTIV (PID %d)", state.bridge_pid or 0))
        else
          reaper.ImGui_TextColored(ctx, 0xFF8888FF, "○ Bridge-Status: GESTOPPT (Nicht aktiv)")
        end

        -- Steuerungs-Buttons
        if reaper.ImGui_Button(ctx, "Bridge jetzt starten (Hintergrund)", 240, 28) then
          start_bridge_manual()
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, "Bridge jetzt beenden", 160, 28) then
          stop_bridge_manual()
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, "Status prüfen", 110, 28) then
          check_bridge_status()
        end

        reaper.ImGui_Spacing(ctx)
        -- Autostart Checkbox
        local auto_chg, auto_val = reaper.ImGui_Checkbox(ctx, "Bridge automatisch mit REAPER starten (__startup.lua)", state.autostart_enabled)
        if auto_chg then
          set_autostart_enabled(auto_val)
        end
        if state.autostart_enabled then
          reaper.ImGui_TextDisabled(ctx, "Aktiv: REAPER startet die Bridge beim Öffnen automatisch im Hintergrund.")
        else
          reaper.ImGui_TextDisabled(ctx, "Inaktiv: Bridge muss manuell oder über ein externes Skript gestartet werden.")
        end

        reaper.ImGui_EndTabItem(ctx)
      end

      -- TAB 3: Anleitung & Hilfe
      if reaper.ImGui_BeginTabItem(ctx, "Schnellstart-Anleitung") then
        reaper.ImGui_Spacing(ctx)
        reaper.ImGui_TextColored(ctx, 0xFFAA00FF, "Schritt-für-Schritt Einrichtung:")
        reaper.ImGui_BulletText(ctx, "1. Klicke im Tab 'OSC & Bridge-Status' auf 'UlanziD100H.ReaperOSC generieren'.")
        reaper.ImGui_BulletText(ctx, "2. Öffne Preferences > Control/OSC/web > Add > Modus 'OSC (Open Sound Control)'.")
        reaper.ImGui_BulletText(ctx, "3. Wähle als Pattern-Konfiguration 'UlanziD100H' und stelle Port 8000 ein.")
        reaper.ImGui_BulletText(ctx, "4. Trage im Ulanzi Studio für jede Taste den entsprechenden F13-F24 Shortcut ein.")
        reaper.ImGui_BulletText(ctx, "5. Aktiviere im Tab 'OSC & Bridge-Status' die Option 'Bridge automatisch mit REAPER starten' (oder starte sie manuell).")
        reaper.ImGui_BulletText(ctx, "6. Fertig! Sobald REAPER im Vordergrund ist, reagiert der D100H verzögerungsfrei.")
        reaper.ImGui_EndTabItem(ctx)
      end

      reaper.ImGui_EndTabBar(ctx)
    end

    -- Statusleiste am unteren Fensterrand
    reaper.ImGui_Separator(ctx)
    if state.status_msg ~= "" then
      reaper.ImGui_TextColored(ctx, state.status_color, state.status_msg)
    else
      reaper.ImGui_TextDisabled(ctx, "Bereit. Ändere Mappings nach Wunsch und speichere deine Konfiguration.")
    end

    -- Modal: Export-Tabelle
    if state.export_modal_open then
      reaper.ImGui_OpenPopup(ctx, "Ulanzi Studio Export")
      state.export_modal_open = false
    end

    if reaper.ImGui_BeginPopupModal(ctx, "Ulanzi Studio Export", nil, reaper.ImGui_WindowFlags_AlwaysAutoResize()) then
      reaper.ImGui_Text(ctx, "Übersichtstabelle der Tastatur-Shortcuts für Ulanzi Studio:")
      reaper.ImGui_Separator(ctx)
      local export_text = generate_ulanzi_studio_table_text()
      reaper.ImGui_InputTextMultiline(ctx, "##export_text", export_text, 680, 320, reaper.ImGui_InputTextFlags_ReadOnly())
      
      reaper.ImGui_Spacing(ctx)
      if reaper.ImGui_Button(ctx, "In Zwischenablage kopieren", 200, 28) then
        reaper.ImGui_SetClipboardText(ctx, export_text)
        state.status_msg = "Ulanzi Studio Tabelle in Zwischenablage kopiert!"
        state.status_color = 0x55FF55FF
        reaper.ImGui_CloseCurrentPopup(ctx)
      end
      reaper.ImGui_SameLine(ctx)
      if reaper.ImGui_Button(ctx, "Schließen", 100, 28) then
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
