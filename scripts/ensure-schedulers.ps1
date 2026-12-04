# ==============================================================================
# Let's Buy It - Idempotent Windows Task Scheduler Setup (ensure-schedulers.ps1)
# Registers Boot Auto-Start, Daily Local Backup, and 18-Hour Cloud DB Backup
# if they do not already exist. Safe to run repeatedly from install or update.
# ==============================================================================

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$InstallDir = Split-Path -Parent $ScriptDir

# 1. Boot Auto-Start (Starts POS after laptop shutdown/restart even before login)
try {
    if (-not (Get-ScheduledTask -TaskName "LetsBuyIt-POS-AutoStart" -ErrorAction SilentlyContinue)) {
        $bootAction = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ScriptDir\start.ps1`"" -WorkingDirectory $InstallDir
        $bootTrigger = New-ScheduledTaskTrigger -AtStartup
        $bootTrigger.Delay = "PT15S"
        $bootPrincipal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
        $bootSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1) -ExecutionTimeLimit (New-TimeSpan -Hours 0)
        Register-ScheduledTask -TaskName "LetsBuyIt-POS-AutoStart" -Action $bootAction -Trigger $bootTrigger -Principal $bootPrincipal -Settings $bootSettings -Description "Auto-start Let's Buy It POS API and Web on Windows boot" -Force >$null 2>&1
        Write-Host "  [OK] Registered Windows boot auto-start task (LetsBuyIt-POS-AutoStart)." -ForegroundColor Green
    } else {
        Write-Host "  [OK] Windows boot auto-start task already configured." -ForegroundColor Green
    }
} catch {
    Write-Host "  [i] Note: Boot auto-start task setup requires Administrator privileges." -ForegroundColor Yellow
}

# 2. Daily Local Backup (02:00 AM, DB + uploads)
try {
    if (-not (Get-ScheduledTask -TaskName "LetsBuyIt-Daily-Backup" -ErrorAction SilentlyContinue)) {
        $dailyAction = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ScriptDir\backup.ps1`"" -WorkingDirectory $InstallDir
        $dailyTrigger = New-ScheduledTaskTrigger -Daily -At "02:00"
        $dailySettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
        Register-ScheduledTask -TaskName "LetsBuyIt-Daily-Backup" -Action $dailyAction -Trigger $dailyTrigger -Settings $dailySettings -Description "Daily PostgreSQL & uploads backup for Let's Buy It POS" -User "SYSTEM" -Force >$null 2>&1
        Write-Host "  [OK] Registered daily local backup task (02:00 AM)." -ForegroundColor Green
    } else {
        Write-Host "  [OK] Daily local backup task already configured." -ForegroundColor Green
    }
} catch {
    Write-Host "  [i] Note: Daily backup task setup requires Administrator privileges." -ForegroundColor Yellow
}

# 3. 18-Hour Cloud DB Backup (DB dump only, uploads when online; auto-runs after wake/boot if missed)
try {
    if (-not (Get-ScheduledTask -TaskName "LetsBuyIt-Cloud-DB-Backup" -ErrorAction SilentlyContinue)) {
        $cloudAction = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ScriptDir\cloud-backup.ps1`"" -WorkingDirectory $InstallDir
        $cloudTrigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(5) -RepetitionInterval (New-TimeSpan -Hours 18)
        $cloudPrincipal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
        $cloudSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 15)
        Register-ScheduledTask -TaskName "LetsBuyIt-Cloud-DB-Backup" -Action $cloudAction -Trigger $cloudTrigger -Principal $cloudPrincipal -Settings $cloudSettings -Description "18-hour DB-only cloud backup for Let's Buy It POS when online" -Force >$null 2>&1
        Write-Host "  [OK] Registered 18-hour cloud DB backup scheduler (LetsBuyIt-Cloud-DB-Backup)." -ForegroundColor Green
    } else {
        Write-Host "  [OK] 18-hour cloud DB backup scheduler already configured." -ForegroundColor Green
    }
} catch {
    Write-Host "  [i] Note: Cloud backup task setup requires Administrator privileges." -ForegroundColor Yellow
}
