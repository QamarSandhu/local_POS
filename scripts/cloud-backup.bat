@echo off
setlocal
cd /d "%~dp0.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0cloud-backup.ps1" -Force
if %ERRORLEVEL% neq 0 (
    echo.
    echo [ERROR] Cloud backup failed. Check logs\cloud-backup.log for details.
    pause
)
