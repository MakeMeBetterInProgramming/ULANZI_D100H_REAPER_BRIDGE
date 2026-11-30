@echo off
:: ==============================================================================
:: Dateipfad: bridge/start_bridge_windows.bat
:: Zweck:     Interaktiver Starter für Ulanzi D100H OSC Bridge unter Windows
:: Version:   1.0.2
:: Stand:     2026-11-28 13:42:15
:: Autor:     Frank Kuempel (FK)
:: ==============================================================================
title Ulanzi D100H OSC Bridge
cd /d "%~dp0"

echo ===============================================================================
echo  Ulanzi D100H OSC Bridge fuer REAPER DAW
echo ===============================================================================

:: 1. Pruefe Python Installation
where python >nul 2>&1
if %ERRORLEVEL% neq 0 (
    echo [FEHLER] Python 3 wurde nicht im Systempfad gefunden!
    echo Bitte installiere Python 3 von https://python.org und setze das Haekchen bei:
    echo "Add python.exe to PATH"
    echo.
    pause
    exit /b 1
)

:: 2. Virtuelle Umgebung (.venv) pruefen/nutzen
if exist ".venv\Scripts\python.exe" (
    echo [INFO] Verwende bestehende virtuelle Python-Umgebung (.venv)...
    set "PYTHON_EXE=.venv\Scripts\python.exe"
) else (
    echo [INFO] Pruefe Abhaengigkeiten im System-Python...
    set "PYTHON_EXE=python"
)

:: 3. Abhaengigkeiten pruefen / installieren
%PYTHON_EXE% -c "import pythonosc, pynput" >nul 2>&1
if %ERRORLEVEL% neq 0 (
    echo [INFO] Erforderliche Pakete fehlen. Installiere requirements.txt...
    %PYTHON_EXE% -m pip install -r requirements.txt
    if %ERRORLEVEL% neq 0 (
        echo [FEHLER] Installation der Anforderungen fehlgeschlagen.
        pause
        exit /b 1
    )
)

echo.
echo [START] Starte Ulanzi D100H OSC Bridge...
echo Fenster geoeffnet lassen oder 'start_bridge_windows_hidden.vbs' fuer lautlosen
echo Hintergrundbetrieb nutzen. Beenden mit Strg+C.
echo.
%PYTHON_EXE% bridge.py %*

if %ERRORLEVEL% neq 0 (
    echo.
    echo [HINWEIS] Die Bridge wurde mit Fehlercode %ERRORLEVEL% beendet.
    pause
)
