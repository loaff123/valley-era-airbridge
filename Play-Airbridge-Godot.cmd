@echo off
setlocal
set "GAME=%~dp0Play-Airbridge-Godot\AirbridgeGodot.exe"
if not exist "%GAME%" (
  echo AirbridgeGodot.exe is missing. Keep the launcher next to Play-Airbridge-Godot.
  pause
  exit /b 1
)
start "" /D "%~dp0Play-Airbridge-Godot" "%GAME%" --windowed --resolution 1600x900 -- --start-windowed %*
endlocal
