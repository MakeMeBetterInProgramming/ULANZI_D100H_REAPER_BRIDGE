-- ==============================================================================
-- Dateipfad: reapack/Scripts/FK_UlanziD100H_ConfigSync.lua
-- Zweck:     Autoritativer Sync der REAPER OSC-Konfiguration (reaper.ini)
-- Version:   1.6.0
-- Stand:     2026-11-30 17:22:00
-- Autor:     Frank Kuempel (FK)
-- Lizenz:    MIT
-- ==============================================================================
-- @description Ulanzi D100H REAPER Configuration Sync (reaper.ini Single Source of Truth)
-- @author Frank Kuempel (FK)
-- @version 1.6.0
-- @changelog v1.6.0: macOS- & Windows-Bereinigung, GitHub-ReaPack-Migration
-- @about
--   # Ulanzi D100H REAPER Configuration Sync (v1.6.0)
--   Liest die autoritative OSC-Konfiguration für das Ulanzi D100H direkt aus der
--   aktiven REAPER-Initialisierungsdatei (reaper.ini) unter Windows und macOS aus.
--
--   Besonderheiten:
--   - Single Source of Truth: REAPERs "Local listen port" hat immer Vorrang vor ExtState und config.json
--   - Erkennt automatisch die Checkbox "Allow binding messages to REAPER actions and FX learn" (Bit 2 / Maske 0x04)
--   - Synchronisiert geänderte Ports automatisch mit bridge/config.json und REAPER ExtState
-- @provides
--   [nomain] .

local SECTION_NAME = "UlanziD100H_OSC"

local ConfigSync = {}

-- ------------------------------------------------------------------------------
-- Hilfsfunktionen: Dateisystem & Parsing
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

-- Zerlegt eine INI-/Config-Zeile in Tokens (berücksichtigt Anführungszeichen)
function ConfigSync.tokenize_line(str)
  local tokens = {}
  if not str then return tokens end
  local p = 1
  local len = #str
  while p <= len do
    local c = str:sub(p, p)
    if c == '"' then
      local closing = str:find('"', p + 1)
      if closing then
        table.insert(tokens, str:sub(p + 1, closing - 1))
        p = closing + 1
      else
        table.insert(tokens, str:sub(p + 1))
        break
      end
    elseif c:match("%s") or c == "=" then
      p = p + 1
    else
      local next_delim = str:find('[%s=]', p) or (len + 1)
      table.insert(tokens, str:sub(p, next_delim - 1))
      p = next_delim
    end
  end
  return tokens
end

-- ------------------------------------------------------------------------------
-- Parsen einer csurf_X OSC Zeile aus reaper.ini
-- Format in REAPER:
-- csurf_X=OSC "<Device_Name>" <Flags> <Local_Listen_Port> "<Device_IP>" <Device_Port> <Max_Packet_Size> <Wait_Between_Packets> "<Pattern_Config>"
-- ------------------------------------------------------------------------------
function ConfigSync.parse_csurf_osc_line(line)
  if not line or line == "" then return nil end
  local tokens = ConfigSync.tokenize_line(line)
  if #tokens < 4 then return nil end
  if tokens[2] ~= "OSC" then return nil end

  -- Prüfen, ob dieser Eintrag dem Ulanzi D100H zugeordnet ist
  local is_ulanzi = false
  for _, t in ipairs(tokens) do
    local tl = t:lower()
    if tl:find("ulanzid100h") or tl:find("ulanzi") then
      is_ulanzi = true
      break
    end
  end
  if not is_ulanzi then return nil end

  local key = tokens[1] or ""
  local device_name = tokens[3] or ""
  local flags = tonumber(tokens[4]) or 0
  local listen_port = tonumber(tokens[5])
  local device_ip = tokens[6] or ""
  local device_port = tonumber(tokens[7])
  local max_packet = tonumber(tokens[8])
  local wait_packet = tonumber(tokens[9])
  local pattern_file = tokens[10] or tokens[#tokens] or ""

  -- Bit 2 (Wert 4 / 0x04) in REAPER:
  -- "Allow binding messages to REAPER actions and FX learn"
  local allow_binding = ((flags % 8) >= 4)

  return {
    found = true,
    key = key,
    device_name = device_name,
    flags = flags,
    listen_port = listen_port,
    device_ip = device_ip,
    device_port = device_port,
    max_packet = max_packet,
    wait_packet = wait_packet,
    pattern_file = pattern_file,
    allow_binding = allow_binding,
    raw_line = line
  }
end

-- ------------------------------------------------------------------------------
-- reaper.ini direkt einlesen und Ulanzi OSC-Konfiguration ermitteln
-- ------------------------------------------------------------------------------
function ConfigSync.read_reaper_ini()
  local ini_path = reaper.get_ini_file()
  if not ini_path or ini_path == "" or not file_exists(ini_path) then
    return {
      found = false,
      error = "reaper.ini konnte nicht geöffnet werden: " .. tostring(ini_path)
    }
  end

  local f = io.open(ini_path, "r")
  if not f then
    return {
      found = false,
      error = "reaper.ini konnte nicht zum Lesen geöffnet werden: " .. tostring(ini_path)
    }
  end

  local in_reaper_section = false
  local ulanzi_entry = nil

  for line in f:lines() do
    local trimmed = line:match("^%s*(.-)%s*$")
    if trimmed:sub(1, 1) == "[" then
      if trimmed:lower() == "[reaper]" then
        in_reaper_section = true
      else
        in_reaper_section = false
      end
    elseif in_reaper_section then
      if trimmed:lower():sub(1, 6) == "csurf_" then
        local parsed = ConfigSync.parse_csurf_osc_line(trimmed)
        if parsed and parsed.found then
          ulanzi_entry = parsed
          break
        end
      end
    end
  end
  f:close()

  if ulanzi_entry then
    return ulanzi_entry
  end

  return {
    found = false,
    ini_path = ini_path,
    error = "Kein OSC Control Surface Eintrag für UlanziD100H in reaper.ini gefunden."
  }
end

-- ------------------------------------------------------------------------------
-- JSON-Hilfsfunktionen für config.json Port-Sync
-- ------------------------------------------------------------------------------
local function sync_config_json_port(bridge_script_path, target_port)
  if not bridge_script_path or bridge_script_path == "" then return false end
  local b_dir = get_directory(bridge_script_path)
  if b_dir == "" then return false end
  local cfg_file = b_dir .. "/config.json"
  if not file_exists(cfg_file) then return false end

  local f = io.open(cfg_file, "r")
  if not f then return false end
  local content = f:read("*a")
  f:close()

  -- Schnelle und sichere Port-Aktualisierung im JSON
  local updated_content, count = content:gsub('("reaper_port"%s*:%s*)%d+', '%1' .. tostring(target_port))
  if count and count > 0 and updated_content ~= content then
    local wf = io.open(cfg_file, "w")
    if wf then
      wf:write(updated_content)
      wf:close()
      return true
    end
  end
  return false
end

-- ------------------------------------------------------------------------------
-- Vollständiger Synchronisationsabgleich
-- ------------------------------------------------------------------------------
function ConfigSync.sync_configuration(bridge_script_path)
  local ini_info = ConfigSync.read_reaper_ini()
  local effective_port = 8000
  local port_source = "Fallback (8000)"

  if ini_info.found and ini_info.listen_port and ini_info.listen_port >= 1024 and ini_info.listen_port <= 65535 then
    effective_port = ini_info.listen_port
    port_source = string.format("reaper.ini (%s, Port %d)", ini_info.key, effective_port)
    reaper.SetExtState(SECTION_NAME, "reaper_csurf_found", "1", true)
    reaper.SetExtState(SECTION_NAME, "reaper_allow_binding", ini_info.allow_binding and "1" or "0", true)
    reaper.SetExtState(SECTION_NAME, "reaper_listen_port", tostring(effective_port), true)
    reaper.SetExtState(SECTION_NAME, "reaper_device_name", ini_info.device_name, true)
    reaper.SetExtState(SECTION_NAME, "reaper_pattern_file", ini_info.pattern_file, true)
    reaper.SetExtState(SECTION_NAME, "reaper_device_ip", ini_info.device_ip, true)
    reaper.SetExtState(SECTION_NAME, "reaper_device_port", tostring(ini_info.device_port or 0), true)
  else
    reaper.SetExtState(SECTION_NAME, "reaper_csurf_found", "0", true)
    reaper.SetExtState(SECTION_NAME, "reaper_allow_binding", "0", true)
    local saved_ext = tonumber(reaper.GetExtState(SECTION_NAME, "osc_port"))
    if saved_ext and saved_ext >= 1024 and saved_ext <= 65535 then
      effective_port = saved_ext
      port_source = string.format("REAPER ExtState (Port %d)", effective_port)
    else
      -- Fallback aus bridge/config.json lesen
      if bridge_script_path and bridge_script_path ~= "" then
        local b_dir = get_directory(bridge_script_path)
        local cfg_file = b_dir ~= "" and (b_dir .. "/config.json") or nil
        if cfg_file and file_exists(cfg_file) then
          local f = io.open(cfg_file, "r")
          if f then
            local c = f:read("*a")
            f:close()
            local p = tonumber(c:match('"reaper_port"%s*:%s*(%d+)'))
            if p and p >= 1024 and p <= 65535 then
              effective_port = p
              port_source = string.format("bridge/config.json (Port %d)", effective_port)
            end
          end
        end
      end
    end
  end

  -- ExtState osc_port immer synchron halten
  reaper.SetExtState(SECTION_NAME, "osc_port", tostring(effective_port), true)
  reaper.SetExtState(SECTION_NAME, "osc_port_source", port_source, true)

  -- bridge/config.json synchronisieren
  if bridge_script_path and bridge_script_path ~= "" then
    sync_config_json_port(bridge_script_path, effective_port)
  end

  return {
    ini_info = ini_info,
    effective_port = effective_port,
    port_source = port_source
  }
end

return ConfigSync
