@echo off
setlocal
cd /d "%~dp0.."

:: Elevate to Administrator if not already elevated
net session >nul 2>&1
if %ERRORLEVEL% neq 0 (
    echo [ELEVATION] Requesting Administrator privileges to update services...
    powershell -Command "Start-Process '%~0' -Verb RunAs"
    exit /b
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0update.ps1"
if %ERRORLEVEL% neq 0 (
    echo.
    echo [ERROR] Update process encountered an error.
    pause
)
