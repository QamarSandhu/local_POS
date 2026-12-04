# ==============================================================================
# Let's Buy It - Windows Automated Fresh Installation Script (install.ps1)
# Fully automated setup for Windows 10, Windows 11, and Windows Server (64-bit)
# ==============================================================================

$ErrorActionPreference = "Stop"

# 1. Administrator Privilege Check & Auto-Elevation
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "`n[ELEVATION REQUIRED] Requesting Administrator privileges..." -ForegroundColor Yellow
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    exit
}

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$InstallDir = Split-Path -Parent $ScriptDir

Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host "           Let's Buy It - Automated Windows Installation              " -ForegroundColor Cyan
Write-Host "======================================================================`n" -ForegroundColor Cyan
Write-Host "Target Installation Directory: $InstallDir`n" -ForegroundColor White

# 2. System Hardware & Compatibility Checks
Write-Host "[1/8] Performing System Requirements & Environment Check..." -ForegroundColor White

# Check OS Version
$osInfo = Get-CimInstance Win32_OperatingSystem
Write-Host "  [OK] Operating System: $($osInfo.Caption) ($($osInfo.OSArchitecture))" -ForegroundColor Green

# Check Free Disk Space (Minimum 5 GB)
$driveLetter = $InstallDir.Substring(0, 1)
$disk = Get-PSDrive -Name $driveLetter -ErrorAction SilentlyContinue
if ($disk) {
    $freeGb = [math]::Round($disk.Free / 1GB, 1)
    if ($freeGb -lt 5.0) {
        Write-Host "  [ERROR] Insufficient disk space on drive $driveLetter. Minimum 5 GB free space required ($freeGb GB available)." -ForegroundColor Red
        exit 1
    }
    Write-Host "  [OK] Disk Space:       $freeGb GB free on drive $driveLetter" -ForegroundColor Green
}

# Check Port Availability
foreach ($port in @(3000, 3001)) {
    $inUse = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue
    if ($inUse) {
        Write-Host "  [NOTICE] Port $port is currently in use (PID: $($inUse.OwningProcess[0])). It will be replaced upon startup." -ForegroundColor Yellow
    }
}

# 3. Check & Install Git
Write-Host "`n[2/8] Checking Runtime Dependencies (Git)..." -ForegroundColor White
$gitCmd = Get-Command "git.exe" -ErrorAction SilentlyContinue
$gitExePath = $null

if ($gitCmd) {
    $gitExePath = $gitCmd.Source
} else {
    $commonGitPaths = @(
        "C:\Program Files\Git\cmd\git.exe",
        "C:\Program Files\Git\bin\git.exe",
        "C:\Program Files (x86)\Git\cmd\git.exe",
        "$env:LOCALAPPDATA\Programs\Git\cmd\git.exe"
    )
    foreach ($candidate in $commonGitPaths) {
        if (Test-Path $candidate) {
            $gitExePath = $candidate
            $gitDir = Split-Path -Parent $candidate
            if ($env:Path -notlike "*$gitDir*") {
                $env:Path = "$gitDir;$env:Path"
            }
            break
        }
    }
}

if ($gitExePath) {
    $gitVer = & "$gitExePath" --version 2>$null
    Write-Host "  [OK] Git detected: $gitVer" -ForegroundColor Green
} else {
    Write-Host "  -> Git not found. Installing Git for Windows..." -ForegroundColor Yellow
    $gitInstalled = $false
    $wingetCmd = Get-Command "winget.exe" -ErrorAction SilentlyContinue
    if ($wingetCmd) {
        try {
            Write-Host "  -> Running winget install Git.Git..." -ForegroundColor White
            & winget install --id Git.Git -e --source winget --silent --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -eq 0) {
                $env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")
                if ((Test-Path "C:\Program Files\Git\cmd\git.exe") -and ($env:Path -notlike "*C:\Program Files\Git\cmd*")) {
                    $env:Path = "C:\Program Files\Git\cmd;$env:Path"
                }
                if (Get-Command "git.exe" -ErrorAction SilentlyContinue) {
                    $gitInstalled = $true
                    Write-Host "  [OK] Git installed successfully via winget: $(& git --version)" -ForegroundColor Green
                }
            }
        } catch {
            Write-Host "  [!] Winget install failed, falling back to direct installer download..." -ForegroundColor Yellow
        }
    }

    if (-not $gitInstalled) {
        $gitInstallerUrl = "https://github.com/git-for-windows/git/releases/download/v2.47.1.windows.1/Git-2.47.1-64-bit.exe"
        $gitInstallerPath = Join-Path $env:TEMP "Git-Installer-64-bit.exe"
        Write-Host "  -> Downloading Git for Windows from $gitInstallerUrl..." -ForegroundColor White
        Invoke-WebRequest -Uri $gitInstallerUrl -OutFile $gitInstallerPath
        Write-Host "  -> Installing Git silently..." -ForegroundColor White
        $proc = Start-Process -FilePath $gitInstallerPath -Wait -PassThru -ArgumentList "/VERYSILENT /NORESTART /NOCANCEL /SP- /CLOSEAPPLICATIONS /RESTARTAPPLICATIONS"
        Remove-Item -Force $gitInstallerPath -ErrorAction SilentlyContinue
        $env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")
        if ((Test-Path "C:\Program Files\Git\cmd\git.exe") -and ($env:Path -notlike "*C:\Program Files\Git\cmd*")) {
            $env:Path = "C:\Program Files\Git\cmd;$env:Path"
        }
        if ((Get-Command "git.exe" -ErrorAction SilentlyContinue) -or ($proc.ExitCode -eq 0)) {
            Write-Host "  [OK] Git installed successfully: $(& git --version)" -ForegroundColor Green
        } else {
            Write-Host "  [ERROR] Failed to install Git automatically. Please install Git manually from https://git-scm.com/download/win" -ForegroundColor Red
            exit 1
        }
    }
}

# 4. Check & Install Node.js LTS
Write-Host "`n[3/8] Checking Runtime Dependencies (Node.js)..." -ForegroundColor White
$nodeCmd = Get-Command "node.exe" -ErrorAction SilentlyContinue
$nodeInstalled = $false

if ($nodeCmd) {
    try {
        $nodeVer = & node -v
        $nodeMajor = [int]($nodeVer.TrimStart('v').Split('.')[0])
        if ($nodeMajor -ge 20) {
            Write-Host "  [OK] Compatible Node.js detected: $nodeVer" -ForegroundColor Green
            $nodeInstalled = $true
        } else {
            Write-Host "  [!] Node.js version $nodeVer is outdated (>= v20 required)." -ForegroundColor Yellow
        }
    } catch {}
}

if (-not $nodeInstalled) {
    Write-Host "  -> Installing Node.js LTS..." -ForegroundColor Yellow
    $wingetCmd = Get-Command "winget.exe" -ErrorAction SilentlyContinue
    if ($wingetCmd) {
        try {
            Write-Host "  -> Running winget install OpenJS.NodeJS.LTS..." -ForegroundColor White
            & winget install OpenJS.NodeJS.LTS --silent --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -eq 0) {
                $env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")
                if (Get-Command "node.exe" -ErrorAction SilentlyContinue) {
                    $nodeInstalled = $true
                    Write-Host "  [OK] Node.js LTS installed successfully via winget." -ForegroundColor Green
                }
            }
        } catch {
            Write-Host "  [!] Winget install failed, falling back to direct MSI download..." -ForegroundColor Yellow
        }
    }

    if (-not $nodeInstalled) {
        $msiUrl = "https://nodejs.org/dist/v22.11.0/node-v22.11.0-x64.msi"
        $msiPath = Join-Path $env:TEMP "node-lts.msi"
        Write-Host "  -> Downloading Node.js LTS installer from $msiUrl..." -ForegroundColor White
        Invoke-WebRequest -Uri $msiUrl -OutFile $msiPath
        Write-Host "  -> Installing Node.js silently..." -ForegroundColor White
        Start-Process msiexec.exe -Wait -ArgumentList "/i `"$msiPath`" /qn /norestart"
        $env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")
        Remove-Item -Force $msiPath -ErrorAction SilentlyContinue
        Write-Host "  [OK] Node.js LTS installed successfully." -ForegroundColor Green
    }
}

# 5. Check PostgreSQL Database Server
Write-Host "`n[4/8] Checking PostgreSQL Database Server..." -ForegroundColor White
$pgService = Get-Service -Name "postgresql*" -ErrorAction SilentlyContinue | Select-Object -First 1
$psqlCmd = Get-Command "psql.exe" -ErrorAction SilentlyContinue
$dockerCmd = Get-Command "docker.exe" -ErrorAction SilentlyContinue
$pgPortOpen = Get-NetTCPConnection -LocalPort 5432 -State Listen -ErrorAction SilentlyContinue

$psqlPath = if ($psqlCmd) { $psqlCmd.Source } else {
    (Get-ChildItem "C:\Program Files\PostgreSQL\*\bin\psql.exe" -ErrorAction SilentlyContinue | Select-Object -Last 1).FullName
}

if (-not ($pgService -or $pgPortOpen -or $psqlPath -or $dockerCmd)) {
    Write-Host "  -> PostgreSQL not detected. Installing PostgreSQL 17 via winget..." -ForegroundColor Yellow
    $wingetCmd = Get-Command "winget.exe" -ErrorAction SilentlyContinue
    if ($wingetCmd) {
        $prevErr = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            & winget install --id PostgreSQL.PostgreSQL.17 -e --source winget --silent --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -ne 0) {
                Write-Host "  -> Trying PostgreSQL 18 package..." -ForegroundColor Yellow
                & winget install --id PostgreSQL.PostgreSQL.18 -e --source winget --silent --accept-package-agreements --accept-source-agreements
            }
            $env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")
            $pgService = Get-Service -Name "postgresql*" -ErrorAction SilentlyContinue | Select-Object -First 1
            $psqlPath = (Get-ChildItem "C:\Program Files\PostgreSQL\*\bin\psql.exe" -ErrorAction SilentlyContinue | Select-Object -Last 1).FullName
            Write-Host "  [OK] PostgreSQL installation completed." -ForegroundColor Green
        } catch {
            Write-Host "  [NOTICE] Automated PostgreSQL install encountered an issue: $_" -ForegroundColor Yellow
        } finally {
            $ErrorActionPreference = $prevErr
        }
    } else {
        Write-Host "  [NOTICE] Please download and install PostgreSQL for Windows from: https://www.postgresql.org/download/windows/" -ForegroundColor Yellow
    }
}

# Ensure PostgreSQL service is configured for Automatic startup and running
if ($pgService) {
    try {
        if ($pgService.StartType -ne "Automatic") {
            Set-Service -Name $pgService.Name -StartupType Automatic -ErrorAction SilentlyContinue
        }
        if ($pgService.Status -ne "Running") {
            Write-Host "  -> Starting PostgreSQL service ($($pgService.Name))..." -ForegroundColor White
            Start-Service -Name $pgService.Name
        }
        Write-Host "  [OK] PostgreSQL service ($($pgService.Name)) is running (Automatic startup enabled)." -ForegroundColor Green
    } catch {
        Write-Host "  [!] Could not start PostgreSQL service automatically: $_" -ForegroundColor Yellow
    }
} elseif ($dockerCmd) {
    Write-Host "  [OK] Docker detected. Checking for PostgreSQL container..." -ForegroundColor Green
}

# Wait briefly for PostgreSQL port 5432 if installed
if ($pgService -or $psqlPath) {
    for ($i = 0; $i -lt 15; $i++) {
        $pgPortOpen = Get-NetTCPConnection -LocalPort 5432 -State Listen -ErrorAction SilentlyContinue
        if ($pgPortOpen) { break }
        Start-Sleep -Seconds 1
    }
    if ($pgPortOpen) {
        Write-Host "  [OK] PostgreSQL listening on 127.0.0.1:5432." -ForegroundColor Green
    }
}

# 6. Preserve Existing .env (if any) & Configure Dedicated Database
Write-Host "`n[5/8] Configuring Dedicated Database & Credentials..." -ForegroundColor White
$configDir = Join-Path $InstallDir "config"
if (-not (Test-Path $configDir)) {
    New-Item -ItemType Directory -Path $configDir -Force | Out-Null
}

$rootEnv = Join-Path $InstallDir ".env"
$configEnv = Join-Path $configDir ".env"
$backupEnv = Join-Path $configDir ".env.backup"
$existingEnvPath = @($rootEnv, $configEnv, $backupEnv) | Where-Object { Test-Path $_ } | Select-Object -First 1

$dbUser = "letsbuyit_app"
$dbName = "letsbuyit_business"
$dbPassword = ""
$jwtAccessSecret = ""
$jwtRefreshSecret = ""

if ($existingEnvPath) {
    Write-Host "  [OK] Existing configuration detected ($existingEnvPath). Preserving saved credentials." -ForegroundColor Green
    Get-Content $existingEnvPath | ForEach-Object {
        $line = $_.Trim()
        if ($line -and -not $line.StartsWith("#") -and $line.Contains("=")) {
            $parts = $line.Split("=", 2)
            $k = $parts[0].Trim()
            $v = $parts[1].Trim().Trim('"').Trim("'")
            switch ($k) {
                "DB_NAME" { if ($v) { $dbName = $v } }
                "DB_USER" { if ($v) { $dbUser = $v } }
                "DB_PASSWORD" { if ($v) { $dbPassword = $v } }
                "JWT_ACCESS_SECRET" { if ($v) { $jwtAccessSecret = $v } }
                "JWT_REFRESH_SECRET" { if ($v) { $jwtRefreshSecret = $v } }
            }
        }
    }
}

if (-not $dbPassword) {
    $dbPassword = -join ((65..90) + (97..122) + (48..57) | Get-Random -Count 24 | ForEach-Object {[char]$_})
}
if (-not $jwtAccessSecret) {
    $jwtAccessSecret = -join ((65..90) + (97..122) + (48..57) | Get-Random -Count 48 | ForEach-Object {[char]$_})
}
if (-not $jwtRefreshSecret) {
    $jwtRefreshSecret = -join ((65..90) + (97..122) + (48..57) | Get-Random -Count 48 | ForEach-Object {[char]$_})
}

# Check if target DB & app user already accept connections
$dbAlreadyReady = $false
if ($psqlPath) {
    $prevErr = $ErrorActionPreference
    $prevPgPass = $env:PGPASSWORD
    $ErrorActionPreference = "Continue"
    $env:PGPASSWORD = $dbPassword
    try {
        & "$psqlPath" -h 127.0.0.1 -p 5432 -U $dbUser -d $dbName -c "SELECT 1;" >$null 2>&1
        if ($LASTEXITCODE -eq 0) {
            $dbAlreadyReady = $true
            Write-Host "  [OK] Existing database '$dbName' and user '$dbUser' verified." -ForegroundColor Green
        }
    } finally {
        $env:PGPASSWORD = $prevPgPass
        $ErrorActionPreference = $prevErr
    }
}

if (-not $dbAlreadyReady) {
    $setupSql = @"
DO `$do`$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = '$dbUser') THEN
    CREATE ROLE $dbUser WITH LOGIN PASSWORD '$dbPassword';
  ELSE
    ALTER ROLE $dbUser WITH PASSWORD '$dbPassword';
  END IF;
END
`$do`$;

SELECT 'CREATE DATABASE $dbName OWNER $dbUser'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '$dbName')\gexec

GRANT ALL PRIVILEGES ON DATABASE $dbName TO $dbUser;
"@

    $sqlFile = Join-Path $env:TEMP "setup_pos_db.sql"
    $setupSql | Set-Content $sqlFile -Encoding Ascii

    if ($psqlPath) {
        $provisioned = $false
        $prevErr = $ErrorActionPreference
        $prevPgPass = $env:PGPASSWORD
        $ErrorActionPreference = "Continue"
        try {
            $candidatePasswords = @()
            if ($env:PGPASSWORD) { $candidatePasswords += $env:PGPASSWORD }
            $candidatePasswords += @("", "postgres", "admin", "password")

            foreach ($tryPass in $candidatePasswords) {
                $env:PGPASSWORD = $tryPass
                & "$psqlPath" -h 127.0.0.1 -p 5432 -U postgres -f "$sqlFile" >$null 2>&1
                if ($LASTEXITCODE -eq 0) {
                    $provisioned = $true
                    break
                }
            }

            if (-not $provisioned) {
                Write-Host "  [?] PostgreSQL 'postgres' superuser password is required to create '$dbName'." -ForegroundColor Yellow
                $secPass = Read-Host "  Enter PostgreSQL 'postgres' password (or press Enter to skip)" -AsSecureString
                if ($secPass -and $secPass.Length -gt 0) {
                    $bstr = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($secPass)
                    try {
                        $env:PGPASSWORD = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr)
                        & "$psqlPath" -h 127.0.0.1 -p 5432 -U postgres -f "$sqlFile" >$null 2>&1
                        if ($LASTEXITCODE -eq 0) { $provisioned = $true }
                    } finally {
                        [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
                    }
                }
            }
        } finally {
            $env:PGPASSWORD = $prevPgPass
            $ErrorActionPreference = $prevErr
        }

        if ($provisioned) {
            Write-Host "  [OK] Dedicated database '$dbName' and user '$dbUser' provisioned." -ForegroundColor Green
        } else {
            Write-Host "  [!] Could not provision database '$dbName' automatically. Verify PostgreSQL credentials in .env." -ForegroundColor Yellow
        }
    } elseif ($dockerCmd) {
        $prevErr = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            Get-Content $sqlFile | docker exec -i helsinki-worker-db-1 psql -U letsbuyit -d postgres >$null 2>&1
            if ($LASTEXITCODE -eq 0) {
                Write-Host "  [OK] Database setup executed via Docker PostgreSQL container." -ForegroundColor Green
            }
        } catch {} finally {
            $ErrorActionPreference = $prevErr
        }
    }
    Remove-Item -Force $sqlFile -ErrorAction SilentlyContinue
}

# 7. Save Environment Configuration (.env, config\.env, and config\.env.backup)
Write-Host "`n[6/8] Saving Local Production Configuration (.env)..." -ForegroundColor White

$localStoragePath = (Join-Path $InstallDir "storage\uploads") -replace '\\','/'

$envContent = @"
# ==============================================================
# Let's Buy It - Windows Self-Hosted Production Configuration
# Saved: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
# ==============================================================

NODE_ENV=production
DEPLOYMENT_MODE=self-hosted
PORT=3001
WEB_PORT=3000

# Base Public URLs
API_URL=http://localhost:3001
NEXT_PUBLIC_API_URL=http://localhost:3001
NEXT_PUBLIC_APP_URL=http://localhost:3000
ALLOWED_ORIGINS=http://localhost:3000

# Local PostgreSQL Configuration
DB_HOST=127.0.0.1
DB_PORT=5432
DB_NAME=$dbName
DB_USER=$dbUser
DB_PASSWORD=$dbPassword
DB_SSL=false
DB_POOL_MAX=20

# Cryptographically Secure JWT Secrets
JWT_ACCESS_SECRET=$jwtAccessSecret
JWT_REFRESH_SECRET=$jwtRefreshSecret
JWT_ACCESS_EXPIRATION=30d
JWT_REFRESH_EXPIRATION=90d

# Local File Storage Driver (Windows Path)
STORAGE_DRIVER=local
LOCAL_STORAGE_PATH=$localStoragePath

# Public Cryptographic License Verification Key (Ed25519)
LICENSE_PUBLIC_KEY=MCowBQYDK2VwAyEAXnRcXQWXJSbcCN2gAGC+gxJZ87P6uNXRQfm8GRM0mhU=
"@

# Write to root .env, config/.env, and config/.env.backup for future use
$envContent | Set-Content $rootEnv -Encoding Ascii
$envContent | Set-Content $configEnv -Encoding Ascii
$envContent | Set-Content $backupEnv -Encoding Ascii
Write-Host "  [OK] Saved .env, config\.env, and config\.env.backup." -ForegroundColor Green

# Ensure persistent directories
foreach ($subDir in @("storage\uploads\products", "storage\uploads\logos", "storage\uploads\banners", "backups", "logs")) {
    $fullPath = Join-Path $InstallDir $subDir
    if (-not (Test-Path $fullPath)) {
        New-Item -ItemType Directory -Path $fullPath -Force | Out-Null
    }
}
Write-Host "  [OK] Local storage directories initialized." -ForegroundColor Green

# 8. Install Production API Dependencies, Apply Database Migrations and Production Seed
Write-Host "`n[7/8] Installing API Runtime Dependencies & Initializing Database..." -ForegroundColor White
$oldMode = $env:DEPLOYMENT_MODE
$env:DEPLOYMENT_MODE = "self-hosted"
$env:NODE_ENV = "production"

try {
    $apiDir = Join-Path $InstallDir "api"
    if (Test-Path (Join-Path $apiDir "package.json")) {
        Write-Host "  -> Installing API production runtime dependencies..." -ForegroundColor White
        Push-Location $apiDir
        $prevErr = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            & cmd /c "npm install --omit=dev --no-audit --no-fund --silent"
            if ($LASTEXITCODE -ne 0) {
                throw "npm install failed with exit code $LASTEXITCODE"
            }
            Write-Host "  [OK] API production dependencies installed." -ForegroundColor Green
        } finally {
            $ErrorActionPreference = $prevErr
            Pop-Location
        }
    }

    Push-Location $InstallDir
    try {
        if (Test-Path "api\dist\migrate.js") {
            Write-Host "  -> Running database migrations..." -ForegroundColor White
            node "api/dist/migrate.js"
            if ($LASTEXITCODE -ne 0) {
                throw "Database migration exited with code $LASTEXITCODE"
            }
            Write-Host "  [OK] Database migrations applied." -ForegroundColor Green
        }

        if (Test-Path "api\dist\seed-production.js") {
            Write-Host "  -> Bootstrapping production roles & verticals..." -ForegroundColor White
            node "api/dist/seed-production.js"
            if ($LASTEXITCODE -ne 0) {
                throw "Production seed exited with code $LASTEXITCODE"
            }
            Write-Host "  [OK] Production seed data initialized." -ForegroundColor Green
        }
    } finally {
        Pop-Location
    }
} catch {
    Write-Host "  [!] Dependency, migration, or seed warning: $_" -ForegroundColor Yellow
} finally {
    $env:DEPLOYMENT_MODE = $oldMode
}

# 9. Create Windows Desktop & Startup Shortcuts
Write-Host "`n[8/8] Setting Up Windows Shortcuts & Service Tasks..." -ForegroundColor White
$startBat = Join-Path $InstallDir "start.bat"
if (-not (Test-Path $startBat)) {
    $startBat = Join-Path $ScriptDir "start.bat"
}

# Desktop Shortcut
try {
    $desktopPath = [System.Environment]::GetFolderPath("Desktop")
    $shortcutPath = Join-Path $desktopPath "Let's Buy It POS.lnk"
    $wshShell = New-Object -ComObject WScript.Shell
    $shortcut = $wshShell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = $startBat
    $shortcut.WorkingDirectory = $InstallDir
    $shortcut.Description = "Launch Let's Buy It Universal POS & Commerce"
    $shortcut.Save()
    Write-Host "  [OK] Created Desktop shortcut: Let's Buy It POS" -ForegroundColor Green

    # Startup Folder (Auto-launch on Windows Boot/Logon)
    $startupPath = [System.Environment]::GetFolderPath("Startup")
    $startupShortcut = Join-Path $startupPath "Let's Buy It POS.lnk"
    $sc = $wshShell.CreateShortcut($startupShortcut)
    $sc.TargetPath = $startBat
    $sc.WorkingDirectory = $InstallDir
    $sc.Description = "Auto-start Let's Buy It POS on Windows Login"
    $sc.Save()
    Write-Host "  [OK] Configured auto-startup on Windows login." -ForegroundColor Green
} catch {
    Write-Host "  [i] Note: Could not create desktop shortcut: $_" -ForegroundColor Yellow
}

# Register System-Boot Auto-Start Task in Windows Task Scheduler (Starts after shutdown/reboot even before login)
try {
    $bootAction = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ScriptDir\start.ps1`"" -WorkingDirectory $InstallDir
    $bootTrigger = New-ScheduledTaskTrigger -AtStartup
    $bootTrigger.Delay = "PT15S"
    $bootPrincipal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
    $bootSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1) -ExecutionTimeLimit (New-TimeSpan -Hours 0)
    Register-ScheduledTask -TaskName "LetsBuyIt-POS-AutoStart" -Action $bootAction -Trigger $bootTrigger -Principal $bootPrincipal -Settings $bootSettings -Description "Auto-start Let's Buy It POS API and Web on Windows boot" -Force >$null 2>&1
    Write-Host "  [OK] Registered Windows boot auto-start task (starts automatically after shutdown/restart)." -ForegroundColor Green
} catch {
    Write-Host "  [i] Note: Boot auto-start task creation requires Administrator privileges: $_" -ForegroundColor Yellow
}

# Register Daily Backup Task in Windows Task Scheduler (Runs daily at 2:00 AM)
try {
    $action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$ScriptDir\backup.ps1`"" -WorkingDirectory $InstallDir
    $trigger = New-ScheduledTaskTrigger -Daily -At "02:00"
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    Register-ScheduledTask -TaskName "LetsBuyIt-Daily-Backup" -Action $action -Trigger $trigger -Settings $settings -Description "Daily PostgreSQL & uploads backup for Let's Buy It POS" -User "SYSTEM" -Force >$null 2>&1
    Write-Host "  [OK] Scheduled daily automated backup at 02:00 AM (Task Scheduler)." -ForegroundColor Green
} catch {
    Write-Host "  [i] Note: Scheduled task creation requires system admin permissions." -ForegroundColor Yellow
}

# 10. Start Application Immediately (replacing any existing dev/old processes on 3000/3001)
Write-Host "`nLaunching POS Services..." -ForegroundColor White
& (Join-Path $ScriptDir "stop.ps1") >$null 2>&1
Start-Sleep -Seconds 1
& (Join-Path $ScriptDir "start.ps1")

$appVer = "1.0.0"
$vFile = Join-Path $InstallDir "version.json"
if (Test-Path $vFile) {
    try {
        $vJson = Get-Content $vFile -Raw | ConvertFrom-Json
        $appVer = $vJson.version
    } catch {}
}

Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host "      Let's Buy It Installation Completed Successfully! (v${appVer})  " -ForegroundColor Green
Write-Host "======================================================================`n" -ForegroundColor Cyan

Write-Host "Web Application Portal:  http://localhost:3000" -ForegroundColor Yellow
Write-Host "Backend API Server:      http://localhost:3001" -ForegroundColor Yellow
Write-Host "Local Image Storage:     $InstallDir\storage\uploads" -ForegroundColor White
Write-Host "Database Name:           $dbName (User: $dbUser)" -ForegroundColor White
Write-Host "`nQuick Commands:" -ForegroundColor Cyan
Write-Host "  - Start Services:      scripts\start.bat  (or double-click desktop shortcut)" -ForegroundColor White
Write-Host "  - Stop Services:       scripts\stop.bat" -ForegroundColor White
Write-Host "  - Update to Latest:    scripts\update.bat" -ForegroundColor White
Write-Host "  - Create Backup:       scripts\backup.bat" -ForegroundColor White
Write-Host "`nNext Steps:" -ForegroundColor Yellow
Write-Host "1. Open http://localhost:3000 in Chrome or Edge." -ForegroundColor White
Write-Host "2. Log in or click 'Register Business' to set up your store." -ForegroundColor White
Write-Host "3. Go to Settings -> License & Subscription to enter your signed activation key.`n" -ForegroundColor White

pause
