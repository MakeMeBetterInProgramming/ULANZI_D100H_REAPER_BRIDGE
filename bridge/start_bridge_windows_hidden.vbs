' ==============================================================================
' Dateipfad: bridge/start_bridge_windows_hidden.vbs
' Zweck:     Startet die Ulanzi D100H OSC Bridge voellig unsichtbar im Hintergrund
' Version:   1.0.4
' Stand:     2026-11-28 15:43:33
' Autor:     Frank Kuempel (FK)
' ==============================================================================
Set WshShell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")

strScriptDir = fso.GetParentFolderName(WScript.ScriptFullName)
strPythonw = "pythonw.exe"

' Pruefe, ob virtuelle Umgebung vorhanden ist
strVenvPythonw = strScriptDir & "\.venv\Scripts\pythonw.exe"
If fso.FileExists(strVenvPythonw) Then
    strPythonw = """" & strVenvPythonw & """"
End If

strCommand = "cmd /c cd /d """ & strScriptDir & """ && " & strPythonw & " bridge.py >> bridge.log 2>&1"

' 0 = Fenster komplett verbergen, False = nicht auf Beendigung warten
WshShell.Run strCommand, 0, False

Set WshShell = Nothing
Set fso = Nothing
