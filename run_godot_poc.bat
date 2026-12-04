@echo off
setlocal

set "GODOT_EXE=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe"
set "PROJECT_DIR=%~dp0godot_project"

if exist "%GODOT_EXE%" (
    start "" "%GODOT_EXE%" --path "%PROJECT_DIR%"
    exit /b 0
)

where godot >nul 2>&1
if %errorlevel%==0 (
    start "" godot --path "%PROJECT_DIR%"
    exit /b 0
)

echo [ERROR] Godot 4.7.2 executable not found at:
echo   %GODOT_EXE%
echo Install Godot 4.7.2 or add it to PATH, then try again.
pause
exit /b 1
