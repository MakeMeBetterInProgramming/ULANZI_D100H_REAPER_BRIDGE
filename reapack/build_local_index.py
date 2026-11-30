#!/usr/bin/env python3
# ==============================================================================
# Dateipfad: reapack/build_local_index.py
# Zweck:     Offline-Indexer zur lokalen Generierung der ReaPack index.xml (file:/// URIs)
# Version:   1.1.1
# Stand:     2026-11-28 17:15:00
# Autor:     Frank Kuempel (FK)
# Lizenz:    MIT
# ==============================================================================
"""
ReaPack Local Index Generator
==============================
Erstellt oder aktualisiert eine 100% offline- und dateisystem-kompatible index.xml
für ReaPack ohne externe Abhängigkeiten (nur Python Standardbibliothek).

Verhalten:
- Durchsucht das Verzeichnis `Scripts/` nach Lua-Dateien.
- Parst die ReaPack-Metadatenheader (@description, @author, @version, @changelog, @provides, @about).
- Generiert für alle <source>-Tags vollständige file:///-URIs mit absoluten Vorwärts-Slashes,
  damit ReaPacks interne libcurl-Engine lokale Dateien direkt und fehlerfrei laden kann
  (behebt libcurl Error 6 'Could not resolve host').
- Aktualisiert sowohl `reapack/index.xml` als auch den Root-Mirror `index.xml`.
"""

import os
import re
import sys
from pathlib import Path
from datetime import datetime, timezone
import xml.etree.ElementTree as ET
import xml.dom.minidom as minidom


def parse_reapack_header(file_path: str) -> dict:
    """Parst die ReaPack-Metadaten aus den Kopfzeilen einer Datei."""
    metadata = {
        "description": "",
        "author": "Frank Kuempel (FK)",
        "version": "1.1.1",
        "changelog": "v1.1.1: Robuster Prozessstart mit explizitem cwd, absoluter pythonw-Erkennung, verwaister PID-Bereinigung & Unterfenster-Fokus-Erkennung",
        "about": "",
        "provides": []
    }

    if not os.path.exists(file_path):
        return metadata

    with open(file_path, "r", encoding="utf-8", errors="ignore") as f:
        content = f.read()

    # Regex für Standardheader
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

    # Provides extrahieren
    for line in content.splitlines():
        prov_match = re.match(r"--\s*@provides\s+(.+)", line)
        if prov_match:
            metadata["provides"].append(prov_match.group(1).strip())

    return metadata


def build_index_xml(reapack_dir: str, repo_name: str = "Ulanzi D100H OSC Bridge (Local)") -> str:
    """Erstellt den XML-Inhalt für die ReaPack index.xml mit absoluten file:/// URIs."""
    scripts_dir = os.path.join(reapack_dir, "Scripts")
    osc_dir = os.path.join(reapack_dir, "OSC")

    # Erstelle Root-Element
    index_elem = ET.Element("index")
    index_elem.set("version", "1")
    index_elem.set("name", repo_name)
    index_elem.set("commit", datetime.now(timezone.utc).strftime("%Y%m%d%H%M%S"))

    category_elem = ET.SubElement(index_elem, "category")
    category_elem.set("name", "Scripts")

    # Finde alle .lua Skripte in Scripts/
    if os.path.exists(scripts_dir):
        for file_name in sorted(os.listdir(scripts_dir)):
            if file_name.endswith(".lua"):
                full_path = os.path.join(scripts_dir, file_name)
                meta = parse_reapack_header(full_path)

                reapack_elem = ET.SubElement(category_elem, "reapack")
                reapack_elem.set("name", file_name)
                reapack_elem.set("type", "script")
                reapack_elem.set("desc", meta["description"] or file_name)

                # Metadata Tag
                meta_elem = ET.SubElement(reapack_elem, "metadata")
                desc_elem = ET.SubElement(meta_elem, "description")
                desc_elem.text = meta["description"] or file_name

                # Version Tag mit aktuellem Zeitstempel
                ver_elem = ET.SubElement(reapack_elem, "version")
                ver_elem.set("name", meta["version"])
                ver_elem.set("author", meta["author"])
                ver_elem.set("time", datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"))

                # Changelog
                change_elem = ET.SubElement(ver_elem, "changelog")
                change_elem.text = meta["changelog"]

                # Main Lua Skript Source (Absolute file:/// URI für libcurl)
                main_src = ET.SubElement(ver_elem, "source")
                main_src.set("main", "main")
                main_src.set("file", file_name)
                main_src.text = Path(full_path).resolve().as_uri()

                # Zusätzliche Dateien (z.B. OSC-Patterndatei nur für Packages die sie deklarieren)
                provides_osc = any("[data]" in p or "OSC" in p for p in meta.get("provides", [])) or file_name == "FK_UlanziD100H_OSC_Manager.lua"
                if provides_osc:
                    osc_file = "UlanziD100H.ReaperOSC"
                    osc_full_path = os.path.join(osc_dir, osc_file)
                    if os.path.exists(osc_full_path):
                        data_src = ET.SubElement(ver_elem, "source")
                        data_src.set("file", f"OSC/{osc_file}")
                        data_src.set("type", "data")
                        data_src.text = Path(osc_full_path).resolve().as_uri()

    # Pretty-Print XML mit minidom
    raw_xml = ET.tostring(index_elem, encoding="utf-8")
    parsed = minidom.parseString(raw_xml)
    pretty_xml = parsed.toprettyxml(indent="  ", encoding="utf-8").decode("utf-8")

    # Sauberen XML-Header sicherstellen
    lines = pretty_xml.splitlines()
    if lines and lines[0].startswith("<?xml"):
        header = lines[0]
        body = "\n".join(lines[1:])
    else:
        header = '<?xml version="1.0" encoding="utf-8"?>'
        body = pretty_xml

    comment_header = f"""<!-- ==============================================================================
     Dateipfad: reapack/index.xml
     Zweck:     Lokaler ReaPack Offline-Repository-Index mit file:/// URIs
     Generiert: {datetime.now().strftime("%Y-%m-%d %H:%M:%S")}
     ============================================================================== -->\n"""

    return header + "\n" + comment_header + body + "\n"


def main():
    script_dir = os.path.dirname(os.path.abspath(__file__))
    project_root = os.path.dirname(script_dir) if os.path.basename(script_dir) == "reapack" else script_dir
    reapack_dir = os.path.join(project_root, "reapack") if os.path.basename(script_dir) != "reapack" else script_dir

    print("=" * 70)
    print(" ReaPack Offline Index Generator (file:/// URIs)")
    print(f" Ziel-Verzeichnis: {reapack_dir}")
    print("=" * 70)

    xml_content = build_index_xml(reapack_dir)

    # 1. Schreibe reapack/index.xml
    target_reapack_xml = os.path.join(reapack_dir, "index.xml")
    with open(target_reapack_xml, "w", encoding="utf-8") as f:
        f.write(xml_content)
    print(f"[OK] index.xml erfolgreich erstellt: {target_reapack_xml}")

    # 2. Schreibe Root Mirror index.xml
    target_root_xml = os.path.join(project_root, "index.xml")
    with open(target_root_xml, "w", encoding="utf-8") as f:
        f.write(xml_content)
    print(f"[OK] Root-Mirror index.xml erfolgreich aktualisiert: {target_root_xml}")

    print("\n[FERTIG] Lokale ReaPack index.xml mit file:/// URIs ist bereit!")
    print("Du kannst das Repository in REAPER nun importieren über:")
    print("  ReaPack > Manage repositories > Import/export > Import repositories...")
    print(f"  URL / Pfad: {Path(target_reapack_xml).resolve().as_uri()}")
    print("=" * 70)


if __name__ == "__main__":
    main()
