@echo off
rem Moves ship textures that are no longer used into "to be deleted" (see clean_old_ship_files.ps1). Close Godot first.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0clean_old_ship_files.ps1"
pause
