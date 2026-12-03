# ==============================================================================
# Let's Buy It - Live Logs Viewer (logs.ps1)
# Shows recent backend API and frontend Web logs and streams updates live
# ==============================================================================

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$InstallDir = Split-Path -Parent $ScriptDir
$LogsDir = Join-Path $InstallDir "logs"

$apiLog = Join-Path $LogsDir "api.log"
$apiErr = Join-Path $LogsDir "api-error.log"
$webLog = Join-Path $LogsDir "web.log"
$webErr = Join-Path $LogsDir "web-error.log"

Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host "          Let's Buy It POS - Backend & Frontend Logs                  " -ForegroundColor Cyan
Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host "Logs Directory: $LogsDir`n" -ForegroundColor Gray

foreach ($entry in @(
    @{ Label = "API Errors (logs\api-error.log)"; Path = $apiErr; Color = "Red" },
    @{ Label = "API Output (logs\api.log)";       Path = $apiLog; Color = "Green" },
    @{ Label = "Web Errors (logs\web-error.log)"; Path = $webErr; Color = "Yellow" },
    @{ Label = "Web Output (logs\web.log)";       Path = $webLog; Color = "Cyan" }
)) {
    Write-Host "--- $($entry.Label) ---" -ForegroundColor $entry.Color
    if (Test-Path $entry.Path) {
        $lines = Get-Content $entry.Path -Tail 25 -ErrorAction SilentlyContinue
        if ($lines) {
            $lines | ForEach-Object { Write-Host $_ }
        } else {
            Write-Host "(empty)" -ForegroundColor DarkGray
        }
    } else {
        Write-Host "(not created yet)" -ForegroundColor DarkGray
    }
    Write-Host ""
}

if (Test-Path $apiErr) {
    Write-Host "Streaming live backend error log (press Ctrl+C to close)..." -ForegroundColor Yellow
    Get-Content -Path $apiErr -Tail 5 -Wait
} elseif (Test-Path $apiLog) {
    Write-Host "Streaming live backend output log (press Ctrl+C to close)..." -ForegroundColor Yellow
    Get-Content -Path $apiLog -Tail 5 -Wait
} else {
    Write-Host "No active log files found yet. Start services first using start.bat." -ForegroundColor Yellow
    pause
}
