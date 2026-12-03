@echo off
setlocal EnableExtensions
title Let's Buy It POS - Automated Windows Setup

echo ======================================================================
echo       Let's Buy It POS - One-Click Windows Setup Bootstrapper
echo ======================================================================
echo.

:: 1. Self-elevate to Administrator if not already elevated
net session >nul 2>&1
if %ERRORLEVEL% neq 0 (
    echo [ELEVATION] Requesting Administrator privileges...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

set "REPO_URL=https://github.com/QamarSandhu/local_POS.git"
set "TARGET_DIR="

:: 2. Detect if setup-pos.bat is already running from inside a cloned local_POS directory
if exist "%~dp0api\dist\src\main.js" (
    for %%I in ("%~dp0.") do set "TARGET_DIR=%%~fI"
) else if exist "%~dp0..\api\dist\src\main.js" (
    for %%I in ("%~dp0..") do set "TARGET_DIR=%%~fI"
) else (
    if defined POS_INSTALL_DIR (
        set "TARGET_DIR=%POS_INSTALL_DIR%"
    ) else (
        set "TARGET_DIR=%SystemDrive%\LetsBuyItPOS"
    )
)

echo Target Installation Folder: %TARGET_DIR%
echo.

:: 3. Ensure Git is installed and clone/update the repository via PowerShell
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ErrorActionPreference = 'Stop';" ^
  "$repoUrl = $env:REPO_URL;" ^
  "$targetDir = $env:TARGET_DIR;" ^
  "function Find-Git {" ^
  "  $cmd = Get-Command 'git.exe' -ErrorAction SilentlyContinue;" ^
  "  if ($cmd) { return $cmd.Source };" ^
  "  foreach ($p in @('C:\Program Files\Git\cmd\git.exe','C:\Program Files\Git\bin\git.exe','C:\Program Files (x86)\Git\cmd\git.exe',\"$env:LOCALAPPDATA\Programs\Git\cmd\git.exe\")) {" ^
  "    if (Test-Path $p) { $env:Path = (Split-Path -Parent $p) + ';' + $env:Path; return $p }" ^
  "  };" ^
  "  return $null" ^
  "};" ^
  "$gitExe = Find-Git;" ^
  "if (-not $gitExe) {" ^
  "  Write-Host '[1/2] Git not found. Installing latest Git for Windows...' -ForegroundColor Yellow;" ^
  "  $installed = $false;" ^
  "  if (Get-Command 'winget.exe' -ErrorAction SilentlyContinue) {" ^
  "    try {" ^
  "      & winget install --id Git.Git -e --source winget --silent --accept-package-agreements --accept-source-agreements;" ^
  "      $env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User');" ^
  "      $gitExe = Find-Git;" ^
  "      if ($gitExe) { $installed = $true }" ^
  "    } catch {}" ^
  "  };" ^
  "  if (-not $installed) {" ^
  "    $url = 'https://github.com/git-for-windows/git/releases/download/v2.47.1.windows.1/Git-2.47.1-64-bit.exe';" ^
  "    $tmp = Join-Path $env:TEMP 'Git-Installer-64-bit.exe';" ^
  "    Write-Host '  -> Downloading Git installer...' -ForegroundColor White;" ^
  "    Invoke-WebRequest -Uri $url -OutFile $tmp;" ^
  "    Write-Host '  -> Installing Git silently...' -ForegroundColor White;" ^
  "    Start-Process -FilePath $tmp -Wait -ArgumentList '/VERYSILENT /NORESTART /NOCANCEL /SP- /CLOSEAPPLICATIONS /RESTARTAPPLICATIONS';" ^
  "    Remove-Item -Force $tmp -ErrorAction SilentlyContinue;" ^
  "    $env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User');" ^
  "    $gitExe = Find-Git;" ^
  "    if (-not $gitExe) { Write-Host '[ERROR] Failed to install Git automatically.' -ForegroundColor Red; exit 1 }" ^
  "  };" ^
  "  Write-Host ('  [OK] Git installed: ' + (& $gitExe --version)) -ForegroundColor Green" ^
  "} else {" ^
  "  Write-Host ('[1/2] Git detected: ' + (& $gitExe --version)) -ForegroundColor Green" ^
  "};" ^
  "Write-Host '[2/2] Syncing Let''s Buy It POS release repository...' -ForegroundColor White;" ^
  "if (-not (Test-Path (Join-Path $targetDir '.git'))) {" ^
  "  if (Test-Path (Join-Path $targetDir 'api\dist\src\main.js')) {" ^
  "    Write-Host '  [OK] Local deployment files found.' -ForegroundColor Green" ^
  "  } else {" ^
  "    if (-not (Test-Path $targetDir)) { New-Item -ItemType Directory -Path $targetDir -Force | Out-Null };" ^
  "    & $gitExe clone --branch main $repoUrl $targetDir;" ^
  "    if ($LASTEXITCODE -ne 0) { throw 'git clone failed.' };" ^
  "    Write-Host '  [OK] Repository cloned successfully.' -ForegroundColor Green" ^
  "  }" ^
  "} else {" ^
  "  Push-Location $targetDir;" ^
  "  try {" ^
  "    & $gitExe fetch origin main --tags --force;" ^
  "    & $gitExe reset --hard origin/main;" ^
  "    Write-Host '  [OK] Repository updated to latest main (local .env and storage preserved).' -ForegroundColor Green" ^
  "  } finally { Pop-Location }" ^
  "}"

if %ERRORLEVEL% neq 0 (
    echo.
    echo [ERROR] Bootstrap step failed.
    pause
    exit /b 1
)

:: 4. Launch full Windows installer inside target directory
if not exist "%TARGET_DIR%\scripts\install.ps1" (
    echo [ERROR] Installer script not found at "%TARGET_DIR%\scripts\install.ps1"
    pause
    exit /b 1
)

echo.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%TARGET_DIR%\scripts\install.ps1"
if %ERRORLEVEL% neq 0 (
    echo.
    echo [ERROR] Installation failed or was aborted.
    pause
    exit /b 1
)
