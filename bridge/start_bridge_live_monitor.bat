@echo off
:: ==============================================================================
:: Dateipfad: bridge/start_bridge_live_monitor.bat
:: Zweck:     Live-Monitor & Testmodus für Ulanzi Eingangssignale & OSC Messages
:: Version:   1.5 pre-stable
:: Stand:     2026-11-29 18:37:00
:: Autor:     Frank Kuempel (FK)
:: ==============================================================================
title Ulanzi D100H Live OSC ^& Signal Monitor
cd /d "%~dp0"

:: Eventuell laufende Hintergrund-Bridge sauber beenden, um Doppel-Events zu verhindern
if exist "bridge.pid" (
    set /p OLD_PID=<bridge.pid
    if defined OLD_PID (
        echo [INFO] Beende aktive Hintergrund-Bridge ^(PID %OLD_PID%^) fuer exklusiven Live-Monitor...
        taskkill /F /PID %OLD_PID% >nul 2>&1
    )
    del /f /q "bridge.pid" >nul 2>&1
)

echo ===============================================================================
echo  ULANZI D100H - LIVE OSC ^& SIGNAL MONITOR (v1.5 pre-stable)
echo ===============================================================================
echo.
echo Dieser Testmodus zeigt alle eingehenden Ulanzi-Tastendruecke sowie die
echo daraus generierten OSC-Nachrichten 1:1 in Echtzeit an.
echo.
echo - Fokus-Pruefung: Deaktiviert (reagiert auch bei Fokus auf anderen Fenstern)
echo - Beenden: Fenster schliessen oder Strg+C druecken.
echo ===============================================================================
echo.

set "PYTHON_EXE=python"
if exist ".venv\Scripts\python.exe" set "PYTHON_EXE=.venv\Scripts\python.exe"

%PYTHON_EXE% bridge.py -t -v %*

if %ERRORLEVEL% neq 0 (
    echo.
    echo [HINWEIS] Monitor beendet mit Code %ERRORLEVEL%.
    pause
)
