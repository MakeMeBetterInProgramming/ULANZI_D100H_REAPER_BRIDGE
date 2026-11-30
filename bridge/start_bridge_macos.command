#!/usr/bin/env bash
# ==============================================================================
# Dateipfad: bridge/start_bridge_macos.command
# Zweck:     Start-Skript für die Ulanzi D100H OSC Bridge unter macOS
# Version:   1.0.3
# Stand:     2026-11-28 13:49:03
# Autor:     Frank Kuempel (FK)
# ==============================================================================

# Zum Skript-Verzeichnis wechseln
cd "$(dirname "$0")" || exit 1

echo "==============================================================================="
echo " Ulanzi D100H OSC Bridge für REAPER DAW (macOS)"
echo "==============================================================================="

# 1. Python 3 prüfen
if ! command -v python3 &> /dev/null; then
    echo "[FEHLER] python3 konnte nicht gefunden werden!"
    echo "Bitte installiere Python 3 (z.B. über brew install python oder python.org)."
    read -p "Drücke Enter zum Beenden..."
    exit 1
fi

# 2. Virtuelle Umgebung (.venv) prüfen/erstellen
PYTHON_BIN="python3"
if [ -d ".venv" ]; then
    echo "[INFO] Nutze bestehende virtuelle Umgebung (.venv)..."
    PYTHON_BIN=".venv/bin/python3"
else
    echo "[INFO] Erstelle isolierte virtuelle Umgebung (.venv)..."
    python3 -m venv .venv
    PYTHON_BIN=".venv/bin/python3"
    echo "[INFO] Installiere Abhängigkeiten..."
    "$PYTHON_BIN" -m pip install -r requirements.txt
fi

# 3. Pakete verifizieren
"$PYTHON_BIN" -c "import pythonosc, pynput" &> /dev/null
if [ $? -ne 0 ]; then
    echo "[INFO] Installiere erforderliche Pakete..."
    "$PYTHON_BIN" -m pip install -r requirements.txt
fi

echo ""
echo "[START] Starte Ulanzi D100H Bridge..."
echo "Hinweis: macOS verlangt eventuell die Berechtigung für 'Bedienungshilfen' (Accessibility)"
echo "für Terminal/Python in den Systemeinstellungen > Datenschutz & Sicherheit."
echo "Beenden mit Strg+C."
echo ""

"$PYTHON_BIN" bridge.py "$@"
