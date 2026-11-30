#!/usr/bin/env python3
# ==============================================================================
# Dateipfad: reapack/build_local_index.py
# Zweck:     GitHub-ReaPack-Index-Generator für ./index.xml (Raw-GitHub-URLs)
# Version:   1.6.1
# Stand:     2026-11-30 18:17:00
# Autor:     Frank Kuempel (FK)
# Lizenz:    MIT
# ==============================================================================
"""
ReaPack GitHub Index Generator (v1.6.1)
=======================================
Erstellt die ReaPack-Repository-Datei `./index.xml` direkt im Root-Verzeichnis
des Repositories mit allen `<source>`-URLs auf:
  https://raw.githubusercontent.com/MakeMeBetterInProgramming/ULANZI_D100H_REAPER_BRIDGE/main/

Verhalten:
- Parst die ReaPack-Metadatenheader (@description, @author, @version, @changelog, @provides)
  aus `reapack/Scripts/FK_UlanziD100H_OSC_Manager.lua` (und ggf. weiteren eigenständigen Skripten).
- Löst alle `@provides`-Einträge (inkl. Lua-Hilfsskripte, `UlanziD100H.ReaperOSC` und Bridge-Dateien
  `bridge/bridge.py`, `bridge/config.json`, `bridge/requirements.txt`) konfliktfrei auf.
- Schreibt `./index.xml` direkt in das Projekt-Root-Verzeichnis.
"""

import os
import re
from pathlib import Path
from datetime import datetime, timezone
import xml.etree.ElementTree as ET
import xml.dom.minidom as minidom

GITHUB_RAW_BASE = "https://raw.githubusercontent.com/MakeMeBetterInProgramming/ULANZI_D100H_REAPER_BRIDGE/main/"
REPO_NAME = "Ulanzi D100H OSC Bridge"


def parse_reapack_header(file_path: str) -> dict:
    """Parst die ReaPack-Metadaten inklusive mehrzeiligem @provides-Block aus einer Lua-Datei."""
    metadata = {
        "description": "",
        "author": "Frank Kuempel (FK)",
        "version": "1.6.0",
        "changelog": "v1.6.0: macOS-Support, GitHub-ReaPack-Migration & zweisprachige Benutzeroberfläche (DE/EN)",
        "provides": []
    }

    if not os.path.exists(file_path):
        return metadata

    with open(file_path, "r", encoding="utf-8", errors="ignore") as f:
        lines = f.read().splitlines()

    content = "\n".join(lines)

    desc_match = re.search(r"--\s*@description\s+(.+)", content)
    if desc_match:
        metadata["description"] = desc_match.group(1).strip()

    author_match = re.search(r"--\s*@author\s+(.+)", content)
    if author_match:
        metadata["author"] = author_match.group(1).strip()

    ver_match = re.search(r"--\s*@version\s+([0-9a-zA-Z\.\-]+)", content)
    if ver_match:
        metadata["version"] = ver_match.group(1).strip()

    changelog_match = re.search(r"--\s*@changelog\s+(.+)", content)
    if changelog_match:
        metadata["changelog"] = changelog_match.group(1).strip()

    in_provides = False
    for line in lines:
        if re.match(r"^--\s*@provides\s*(.*)$", line):
            in_provides = True
            inline = re.match(r"^--\s*@provides\s+(.+)$", line)
            if inline:
                metadata["provides"].append(inline.group(1).strip())
            continue
        if in_provides:
            if re.match(r"^--\s*@\w+", line) or not line.startswith("--"):
                in_provides = False
                continue
            entry = line[2:].strip()
            if entry:
                metadata["provides"].append(entry)

    return metadata


def parse_provide_entry(entry: str, script_path: Path, project_root: Path):
    """Löst einen einzelnen @provides-Eintrag in (kind, target_file, raw_url, abs_path) auf."""
    kind = "nomain"
    rest = entry.strip()
    m = re.match(r"^\[([^\]]+)\]\s+(.+)$", rest)
    if m:
        kind = m.group(1).strip().lower()
        rest = m.group(2).strip()

    # Optionales Ziel hinter '>' unterstützen
    if ">" in rest:
        src_part, dst_part = [p.strip() for p in rest.split(">", 1)]
    else:
        src_part, dst_part = rest, None

    if src_part == ".":
        abs_path = script_path.resolve()
        target_file = dst_part or script_path.name
    else:
        abs_path = (script_path.parent / src_part).resolve()
        if dst_part:
            target_file = dst_part
        else:
            rel_from_root = abs_path.relative_to(project_root.resolve()).as_posix()
            if rel_from_root.startswith("reapack/Scripts/"):
                target_file = rel_from_root[len("reapack/Scripts/"):]
            elif rel_from_root.startswith("reapack/"):
                target_file = rel_from_root[len("reapack/"):]
            else:
                target_file = rel_from_root

    repo_rel = abs_path.relative_to(project_root.resolve()).as_posix()
    raw_url = GITHUB_RAW_BASE + repo_rel
    return kind, target_file, raw_url, abs_path


def build_index_xml(project_root: Path, repo_name: str = REPO_NAME) -> str:
    """Erstellt den XML-Inhalt für ./index.xml mit GitHub-Raw-URLs."""
    scripts_dir = project_root / "reapack" / "Scripts"

    index_elem = ET.Element("index")
    index_elem.set("version", "1")
    index_elem.set("name", repo_name)
    index_elem.set("commit", datetime.now(timezone.utc).strftime("%Y%m%d%H%M%S"))

    category_elem = ET.SubElement(index_elem, "category")
    category_elem.set("name", "Scripts")

    if scripts_dir.exists():
        lua_files = sorted(scripts_dir.glob("*.lua"))
        # Hauptskript zuerst verarbeiten, damit von ihm bereitgestellte Hilfsskripte nicht doppelt erscheinen
        main_first = sorted(lua_files, key=lambda p: (0 if p.name == "FK_UlanziD100H_OSC_Manager.lua" else 1, p.name))
        claimed_scripts = set()

        for script_path in main_first:
            if script_path.resolve() in claimed_scripts:
                continue

            meta = parse_reapack_header(str(script_path))
            reapack_elem = ET.SubElement(category_elem, "reapack")
            reapack_elem.set("name", script_path.name)
            reapack_elem.set("type", "script")
            reapack_elem.set("desc", meta["description"] or script_path.name)

            meta_elem = ET.SubElement(reapack_elem, "metadata")
            desc_elem = ET.SubElement(meta_elem, "description")
            desc_elem.text = meta["description"] or script_path.name

            ver_elem = ET.SubElement(reapack_elem, "version")
            ver_elem.set("name", meta["version"])
            ver_elem.set("author", meta["author"])
            ver_elem.set("time", datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"))

            change_elem = ET.SubElement(ver_elem, "changelog")
            change_elem.text = meta["changelog"]

            provides = meta.get("provides") or ["[main] ."]
            for entry in provides:
                kind, target_file, raw_url, abs_path = parse_provide_entry(entry, script_path, project_root)
                if not abs_path.exists():
                    raise FileNotFoundError(f"In @provides referenzierte Datei fehlt: {abs_path}")

                src_elem = ET.SubElement(ver_elem, "source")
                if kind == "main":
                    src_elem.set("main", "main")
                elif kind == "data":
                    src_elem.set("type", "data")
                src_elem.set("file", target_file)
                src_elem.text = raw_url

                if abs_path.suffix.lower() == ".lua":
                    claimed_scripts.add(abs_path)

    raw_xml = ET.tostring(index_elem, encoding="utf-8")
    parsed = minidom.parseString(raw_xml)
    pretty_xml = parsed.toprettyxml(indent="  ", encoding="utf-8").decode("utf-8")

    lines = pretty_xml.splitlines()
    if lines and lines[0].startswith("<?xml"):
        header = lines[0]
        body = "\n".join(lines[1:])
    else:
        header = '<?xml version="1.0" encoding="utf-8"?>'
        body = pretty_xml

    comment_header = f"""<!-- ==============================================================================
     Dateipfad: index.xml
     Zweck:     Offizieller GitHub-ReaPack-Repository-Index für Ulanzi D100H OSC Bridge
     Version:   1.6.1
     Stand:     2026-11-30 18:17:00
     Autor:     Frank Kuempel (FK)
     Generiert: {datetime.now().strftime("%Y-%m-%d %H:%M:%S")}
     ============================================================================== -->\n"""

    return header + "\n" + comment_header + body + "\n"


def main():
    script_dir = Path(__file__).resolve().parent
    project_root = script_dir.parent if script_dir.name == "reapack" else script_dir

    print("=" * 72)
    print(" ReaPack GitHub Index Generator (v1.6.1)")
    print(f" Projekt-Root: {project_root}")
    print(f" Raw-Basis-URL: {GITHUB_RAW_BASE}")
    print("=" * 72)

    xml_content = build_index_xml(project_root)

    target_root_xml = project_root / "index.xml"
    with open(target_root_xml, "w", encoding="utf-8", newline="\n") as f:
        f.write(xml_content)
    print(f"[OK] Root index.xml erfolgreich erstellt: {target_root_xml}")
    print("\nReaPack Import-URL:")
    print(f"  {GITHUB_RAW_BASE}index.xml")
    print("=" * 72)


if __name__ == "__main__":
    main()
