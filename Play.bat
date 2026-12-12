@echo off
setlocal
cd /d "%~dp0"
if not defined GODOT set "GODOT=godot"
"%GODOT%" --headless --path . --import
if errorlevel 1 (
    echo Install Godot 4.7.2 and set GODOT to its executable path.
    pause
    exit /b 1
)
"%GODOT%" --path . %*
