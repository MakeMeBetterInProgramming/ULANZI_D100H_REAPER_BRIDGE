<#
.SYNOPSIS
    Dateipfad: bridge/start_bridge_windows.ps1
    Zweck:     PowerShell Management- & Startskript für Ulanzi D100H OSC Bridge
    Version:   1.1.0
    Stand:     2026-11-28 16:15:00
    Autor:     Frank Kuempel (FK)
.DESCRIPTION
    Unterstützt interaktiven Start, Hintergrund-Modus (-Background),
    Diagnose-Testmodus (-Test) und das Beenden laufender Instanzen (-Stop).
#>

param(
    [switch]$Background,
    [switch]$Test,
    [switch]$Stop,
    [switch]$VerboseOutput,
    [string]$HostOverride,
    [int]$PortOverride
)

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $ScriptDir

# 1. Beenden laufender Instanzen
if ($Stop) {
    Write-Host "[STOP] Suche laufende bridge.py Instanzen..." -ForegroundColor Yellow
    $procs = Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -like "*bridge.py*" }
    if ($procs) {
        foreach ($p in $procs) {
            Stop-Process -Id $p.ProcessId -Force
            Write-Host "  -> Beendet: Prozess $($p.ProcessId)" -ForegroundColor Green
        }
        Write-Host "[OK] Alle laufenden Bridge-Prozesse wurden beendet." -ForegroundColor Green
    } else {
        Write-Host "[INFO] Keine laufende Bridge-Instanz gefunden." -ForegroundColor Cyan
    }
    return
}

# 2. Python prüfen
$pythonCmd = Get-Command "python" -ErrorAction SilentlyContinue
if (-not $pythonCmd) {
    Write-Error "[FEHLER] Python wurde nicht gefunden! Bitte Python 3 installieren und zu PATH hinzufügen."
    return
}

# 3. Virtual Environment prüfen
$pythonExe = "python"
if (Test-Path "$ScriptDir\.venv\Scripts\python.exe") {
    $pythonExe = "$ScriptDir\.venv\Scripts\python.exe"
}

# 4. Abhängigkeiten prüfen
& $pythonExe -c "import pythonosc, pynput" 2>$null
if ($LASTEXITCODE -ne 0) {
    Write-Host "[SETUP] Installiere erforderliche Python-Pakete (requirements.txt)..." -ForegroundColor Cyan
    & $pythonExe -m pip install -r "$ScriptDir\requirements.txt"
}

# 5. Argumente zusammenstellen
$argList = @("$ScriptDir\bridge.py")
if ($Test) { $argList += "-t" }
if ($VerboseOutput) { $argList += "-v" }
if ($HostOverride) { $argList += "--host", $HostOverride }
if ($PortOverride) { $argList += "--port", $PortOverride }

# 6. Starten im gewünschten Modus
if ($Background) {
    $pythonwExe = "pythonw.exe"
    if (Test-Path "$ScriptDir\.venv\Scripts\pythonw.exe") {
        $pythonwExe = "$ScriptDir\.venv\Scripts\pythonw.exe"
    }
    Write-Host "[START] Starte Ulanzi D100H OSC Bridge lautlos im Hintergrund..." -ForegroundColor Green
    Start-Process -FilePath $pythonwExe -ArgumentList $argList -WindowStyle Hidden -WorkingDirectory $ScriptDir
    Write-Host "[OK] Bridge läuft im Hintergrund. Logs werden bei Bedarf in bridge.log geschrieben." -ForegroundColor Cyan
} else {
    Write-Host "[START] Starte Ulanzi D100H OSC Bridge im Konsolenmodus..." -ForegroundColor Green
    & $pythonExe @argList
}
