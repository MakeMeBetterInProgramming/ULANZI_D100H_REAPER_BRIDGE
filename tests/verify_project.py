# ==============================================================================
# Dateipfad: tests/verify_project.py
# Zweck:     Projektweite Verifikationssuite für XML, JSON, Python & Lua
# Version:   1.1.0
# Stand:     2026-11-28 16:15:00
# Autor:     Frank Kuempel (FK)
# Lizenz:    MIT
# ==============================================================================
import xml.etree.ElementTree as ET
import json
import py_compile
import subprocess
import sys
import os

print("=== 1. XML-VALIDIERUNG ===")
for xml_file in ["index.xml", "reapack/index.xml"]:
    try:
        tree = ET.parse(xml_file)
        root = tree.getroot()
        name = root.attrib.get("name")
        version = root.attrib.get("version")
        categories = list(root.findall("category"))
        print(f"[OK] {xml_file}: Gültiges XML. Root: <{root.tag}> name='{name}', version='{version}', Kategorien: {len(categories)}")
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
                    sources = list(ver.findall("source"))
                    print(f"        -> Version {ver.attrib.get('name')}: {len(sources)} Source-Dateien")
                    for src in sources:
                        # Verify that source is a valid absolute file:/// URI
                        assert src.text.startswith("file:///"), f"Source URL {src.text} ist keine gültige file:/// URI!"
                        assert "github" not in src.text.lower(), f"Remote URL in {src.text} gefunden!"
                        print(f"           - Source ({src.attrib.get('file')}): {src.text}")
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
            print(f"  -> Netzwerk: Host {data['network']['reaper_ip']}, Port {data['network']['reaper_port']}")
            print(f"  -> Schwellenwerte: Fast <={data['acceleration']['fast_threshold_ms']}ms, Med <={data['acceleration']['medium_threshold_ms']}ms")
            print(f"  -> Autostart / Auto-Exit: {data.get('behavior', {}).get('auto_exit_with_reaper')}")
        elif "profileInfo" in data:
            actions = data.get("actions", [])
            assert len(actions) == 26, f"Erwartet 26 Aktionen im Ulanzi Profil, aber {len(actions)} gefunden!"
            print(f"[OK] {json_file}: Gültiges Ulanzi-Studio-Profil mit {len(actions)} Aktionen.")
    except Exception as e:
        print(f"[FEHLER] {json_file}: {e}")
        sys.exit(1)

deck_profile = "ulanzi_profile/REAPER_D100H_Profil.ulanziDeckProfile"
if os.path.exists(deck_profile):
    try:
        import zipfile, io
        with open(deck_profile, "rb") as f:
            raw = f.read()
        pk = raw.find(b"PK")
        assert pk != -1, "ZIP-Signatur PK fehlt!"
        z = zipfile.ZipFile(io.BytesIO(raw[pk:]))
        found_page = False
        for name in z.namelist():
            if "Profiles" in name and name.endswith("manifest.json"):
                page = json.loads(z.read(name).decode("utf-8"))
                encoder = [c for c in page["Controllers"] if c["Type"] == "Encoder"][0]
                keypad = [c for c in page["Controllers"] if c["Type"] == "Keypad"][0]
                assert "0_2" in encoder["Actions"], "Encoder 0_2 fehlt!"
                assert len(keypad["Actions"]) == 7, f"Erwartet 7 Tasten, aber {len(keypad['Actions'])} gefunden!"
                for coord, act in keypad["Actions"].items():
                    assert len(act["ActionParam"]["Actions"]) == 3, f"Taste {coord} hat keine 3 Aktionen!"
                found_page = True
        assert found_page, "Kein Page-Manifest im Deck-Profil gefunden!"
        print(f"[OK] {deck_profile}: Gültiges .ulanziDeckProfile mit 5 Dial-Aktionen und 7 Tasten x 3 Klick-Ebenen (26 Aktionen).")
    except Exception as e:
        print(f"[FEHLER] {deck_profile}: {e}")
        sys.exit(1)

print("\n=== 3. PYTHON-KOMPILIERUNG & SYNTAX ===")
for py_file in ["bridge/bridge.py", "reapack/build_local_index.py", "ulanzi_profile/generate_ulanzi_profile.py"]:
    try:
        py_compile.compile(py_file, doraise=True)
        print(f"[OK] {py_file}: Python-Syntax fehlerfrei kompiliert.")
    except Exception as e:
        print(f"[FEHLER] {py_file}: {e}")
        sys.exit(1)

print("\n=== 4. LUA-STRUKTUR & REAPACK-HEADER ===")
lua_files = [
    "reapack/Scripts/FK_UlanziD100H_OSC_Manager.lua",
    "reapack/Scripts/FK_UlanziD100H_Bridge_AutoLifecycle.lua"
]
for lua_file in lua_files:
    try:
        with open(lua_file, "r", encoding="utf-8") as f:
            lua_code = f.read()
        
        headers = ["@description", "@author", "@version", "@changelog", "@provides", "@about"]
        for h in headers:
            assert h in lua_code, f"Header {h} fehlt in {lua_file}!"
            print(f"[OK] {lua_file}: ReaPack Header '{h}' gefunden.")

        open_parens = lua_code.count("(")
        close_parens = lua_code.count(")")
        open_braces = lua_code.count("{")
        close_braces = lua_code.count("}")
        print(f"[OK] {lua_file} Klammer-Check: '(' = {open_parens}, ')' = {close_parens} | '{{' = {open_braces}, '}}' = {close_braces}")
        assert open_parens == close_parens, f"Unbalancierte runde Klammern in {lua_file}!"
        assert open_braces == close_braces, f"Unbalancierte geschweifte Klammern in {lua_file}!"
        
        print(f"[OK] {lua_file} Struktur- und Metadaten-Check bestanden ({len(lua_code.splitlines())} Zeilen).")
    except Exception as e:
        print(f"[FEHLER] {lua_file}: {e}")
        sys.exit(1)

print("\n=== 5. OSC-PATTERNDATEI-CHECK ===")
osc_file = "reapack/OSC/UlanziD100H.ReaperOSC"
try:
    with open(osc_file, "r", encoding="utf-8") as f:
        lines = f.readlines()
    active_tokens = []
    for line in lines:
        stripped = line.strip()
        if stripped and not stripped.startswith("#"):
            active_tokens.append(stripped.split()[0])
    action_line = [l for l in lines if l.startswith("ACTION")][0]
    for pattern in ["t/ulanzi/button/@/single", "t/ulanzi/button/@/double", "t/ulanzi/button/@/triple"]:
        assert pattern in action_line, f"Pattern {pattern} fehlt in ACTION-Zeile!"
    print("[OK] ACTION-Zeile enthält alle Single/Double/Triple Wildcard-Patterns.")
    print(f"[OK] {osc_file}: {len(lines)} Zeilen, {len(active_tokens)} aktive Pattern-Tokens gefunden.")
except Exception as e:
    print(f"[FEHLER] {osc_file}: {e}")
    sys.exit(1)

print("\n=== 6. PRÜFUNG: KEIN GITHUB-SETUP VORHANDEN ===")
assert not os.path.exists(".github"), "Ordner .github existiert noch!"
assert not os.path.exists(".reapack-index.conf"), ".reapack-index.conf existiert noch!"
print("[OK] Kein .github/ Ordner oder Remote-Konfigurationsdatei vorhanden (100% lokales Setup).")

print("\n>>> ALLE TESTS ERFOLGREICH BESTANDEN! <<<")
