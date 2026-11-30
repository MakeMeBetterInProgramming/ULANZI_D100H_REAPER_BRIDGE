# ==============================================================================
# Dateipfad: tests/verify_project.py
# Zweck:     Projektweite Verifikationssuite für XML, JSON, Python, Lua & v1.6.1-Invarianten
# Version:   1.6.1
# Stand:     2026-11-30 18:17:00
# Autor:     Frank Kuempel (FK)
# Lizenz:    MIT
# ==============================================================================
import xml.etree.ElementTree as ET
import json
import py_compile
import sys
import os

GITHUB_RAW_BASE = "https://raw.githubusercontent.com/MakeMeBetterInProgramming/ULANZI_D100H_REAPER_BRIDGE/main/"

print("=== 1. XML-VALIDIERUNG (./index.xml) ===")
xml_file = "index.xml"
try:
    tree = ET.parse(xml_file)
    root = tree.getroot()
    name = root.attrib.get("name")
    version = root.attrib.get("version")
    categories = list(root.findall("category"))
    print(f"[OK] {xml_file}: Gültiges XML. Root: <{root.tag}> name='{name}', version='{version}', Kategorien: {len(categories)}")
    found_files = set()
    for cat in categories:
        cat_name = cat.attrib.get("name")
        packages = list(cat.findall("reapack"))
        print(f"  -> Kategorie '{cat_name}': {len(packages)} Paket(e)")
        for pkg in packages:
            pkg_name = pkg.attrib.get("name")
            pkg_type = pkg.attrib.get("type")
            versions = list(pkg.findall("version"))
            print(f"     -> Paket: '{pkg_name}' (Typ: {pkg_type}), Versionen: {len(versions)}")
            for ver in versions:
                assert ver.attrib.get("name") == "1.6.1", f"Erwartet Version 1.6.1, gefunden {ver.attrib.get('name')}"
                sources = list(ver.findall("source"))
                print(f"        -> Version {ver.attrib.get('name')}: {len(sources)} Source-Dateien")
                for src in sources:
                    url = (src.text or "").strip()
                    assert url.startswith(GITHUB_RAW_BASE), f"Source URL {url} startet nicht mit {GITHUB_RAW_BASE}!"
                    assert "file:///" not in url.lower(), f"Lokale file:/// URI gefunden: {url}"
                    found_files.add(src.attrib.get("file"))
                    print(f"           - Source ({src.attrib.get('file')}): {url}")

    required_sources = {
        "FK_UlanziD100H_OSC_Manager.lua",
        "FK_UlanziD100H_Bridge_AutoLifecycle.lua",
        "FK_UlanziD100H_ConfigSync.lua",
        "OSC/UlanziD100H.ReaperOSC",
        "bridge/bridge.py",
        "bridge/config.json",
        "bridge/requirements.txt",
    }
    missing = required_sources - found_files
    assert not missing, f"Fehlende @provides Sources in index.xml: {missing}"
    print(f"[OK] Alle {len(required_sources)} erwarteten Paket-Sources sind in ./index.xml enthalten.")
except Exception as e:
    print(f"[FEHLER] {xml_file}: {e}")
    sys.exit(1)

print("\n=== 2. JSON- & PROFIL-VALIDIERUNG ===")
for json_file in ["bridge/config.json", "ulanzi_profile/REAPER_D100H_Profile.json"]:
    try:
        with open(json_file, "r", encoding="utf-8") as f:
            data = json.load(f)
        if "mappings" in data:
            mappings = data.get("mappings", {})
            assert len(mappings) == 26, f"Erwartet 26 Mappings, aber {len(mappings)} gefunden!"
            print(f"[OK] {json_file}: Gültiges JSON mit allen 26 Mappings konfiguriert.")
        elif "profileInfo" in data:
            actions = data.get("actions", [])
            assert len(actions) == 26, f"Erwartet 26 Aktionen im Ulanzi Profil, aber {len(actions)} gefunden!"
            print(f"[OK] {json_file}: Gültiges Ulanzi-Studio-Profil mit {len(actions)} Aktionen.")
    except Exception as e:
        print(f"[FEHLER] {json_file}: {e}")
        sys.exit(1)

print("\n=== 3. PYTHON-KOMPILIERUNG & SYNTAX ===")
for py_file in ["bridge/bridge.py", "reapack/build_local_index.py", "ulanzi_profile/generate_ulanzi_profile.py"]:
    try:
        py_compile.compile(py_file, doraise=True)
        print(f"[OK] {py_file}: Python-Syntax fehlerfrei kompiliert.")
    except Exception as e:
        print(f"[FEHLER] {py_file}: {e}")
        sys.exit(1)

print("\n=== 4. LUA-STRUKTUR, REAPACK-HEADER & i18n ===")
lua_files = [
    "reapack/Scripts/FK_UlanziD100H_OSC_Manager.lua",
    "reapack/Scripts/FK_UlanziD100H_Bridge_AutoLifecycle.lua",
    "reapack/Scripts/FK_UlanziD100H_ConfigSync.lua"
]
for lua_file in lua_files:
    try:
        with open(lua_file, "r", encoding="utf-8") as f:
            lua_code = f.read()

        headers = ["@description", "@author", "@version", "@changelog", "@provides", "@about"]
        for h in headers:
            assert h in lua_code, f"Header '{h}' fehlt in {lua_file}!"
        if lua_file.endswith("FK_UlanziD100H_OSC_Manager.lua"):
            assert "@version 1.6.1" in lua_code, "Hauptskript muss @version 1.6.1 tragen!"
            assert "browse_file_dialog" in lua_code and "GetUserFileNameForRead" in lua_code, "Dateidialog-Funktion fehlt!"

        open_parens = lua_code.count("(")
        close_parens = lua_code.count(")")
        open_braces = lua_code.count("{")
        close_braces = lua_code.count("}")
        assert open_parens == close_parens, f"Unbalancierte runde Klammern in {lua_file}: (={open_parens}, )={close_parens}"
        assert open_braces == close_braces, f"Unbalancierte geschweifte Klammern in {lua_file}: {{={open_braces}, }}={close_braces}"

        print(f"[OK] {lua_file}: Header, Klammern und Struktur OK ({len(lua_code.splitlines())} Zeilen).")
    except Exception as e:
        print(f"[FEHLER] {lua_file}: {e}")
        sys.exit(1)

print("\n=== 5. PLATTFORM- & PFAD-INVARIANTEN (KEIN LINUX, KEINE LOKALEN PFADE) ===")
checked_files = [
    "bridge/bridge.py",
    "reapack/build_local_index.py",
    "reapack/Scripts/FK_UlanziD100H_OSC_Manager.lua",
    "reapack/Scripts/FK_UlanziD100H_Bridge_AutoLifecycle.lua",
    "reapack/Scripts/FK_UlanziD100H_ConfigSync.lua",
    "index.xml",
]
forbidden_tokens = ["xdotool", "/proc", "evdev", "xdg-open", "is_linux", "f:/maker", "file:///"]
for path in checked_files:
    with open(path, "r", encoding="utf-8") as f:
        text_lower = f.read().lower()
    for tok in forbidden_tokens:
        assert tok not in text_lower, f"Verbotenes Token '{tok}' in {path} gefunden!"
    print(f"[OK] {path}: frei von Linux-Resten und lokalen Entwicklungspfaden.")

with open("reapack/Scripts/FK_UlanziD100H_Bridge_AutoLifecycle.lua", "r", encoding="utf-8") as f:
    al_code = f.read()
assert "reaper.defer(" not in al_code, "AutoLifecycle.lua darf keine defer()-Schleife enthalten!"
print("[OK] AutoLifecycle.lua: keine defer()-Schleife vorhanden.")

with open("reapack/Scripts/FK_UlanziD100H_OSC_Manager.lua", "r", encoding="utf-8") as f:
    mgr_code = f.read()
assert 'SetExtState("UlanziD100H_OSC", "ui_lang"' in mgr_code, "ui_lang ExtState Persistenz fehlt!"
assert "Deutsch##lang_de" in mgr_code and "English##lang_en" in mgr_code, "DE/EN Sprachumschalter fehlt!"
print("[OK] OSC Manager: DE/EN Sprachumschalter & ui_lang Persistenz validiert.")

print("\n>>> ALLE v1.6.0 TESTS ERFOLGREICH BESTANDEN! <<<")
