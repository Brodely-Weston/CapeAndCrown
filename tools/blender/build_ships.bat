@echo off
rem Rebuilds godot\assets\models\ships\*.glb from tools\blender\build_ships.py using Blender.
rem If your Steam library is on another drive, edit the BLENDER path below.
setlocal
set "BLENDER=C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe"
if not exist "%BLENDER%" (
  echo Blender was not found at:
  echo   %BLENDER%
  echo Edit this file and set BLENDER to your blender.exe path.
  pause
  exit /b 1
)
cd /d "%~dp0..\.."
"%BLENDER%" --background --python tools\blender\build_ships.py -- --outdir godot\assets\models\ships
echo.
echo Done. Switch to Godot - it re-imports the models automatically.
pause
