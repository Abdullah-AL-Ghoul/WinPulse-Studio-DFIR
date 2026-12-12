@echo off
chcp 65001 >nul
setlocal EnableExtensions

title WinPulse Studio v7.0 Sovereign Edition

:: Locale-independent Admin check (fltmc works even when LanmanServer is stopped!)
set "WP_ELEVATED=0"
if /I "%~1"=="--elevated" set "WP_ELEVATED=1"

fltmc >nul 2>&1
if %errorlevel% neq 0 (
    if "%WP_ELEVATED%"=="0" (
        echo Requesting Administrator privileges for WinPulse Studio v7.0...
        set "WP_SELF=%~f0"
        powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath $env:WP_SELF -ArgumentList '--elevated' -Verb RunAs"
        exit /b 0
    ) else (
        echo [WARN] Running in non-Administrator limited mode.
    )
)

echo Starting WinPulse Studio v7.0 Native C# Core Control Center...
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-WinPulseServer.ps1"
if %errorlevel% neq 0 (
    echo.
    echo [ERROR] WinPulse Studio exited with code %errorlevel%.
    pause
)
