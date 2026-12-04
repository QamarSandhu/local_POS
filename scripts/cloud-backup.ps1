# ==============================================================================
# Let's Buy It - Automated Cloud Database Backup (cloud-backup.ps1)
# Takes ONLY a compressed PostgreSQL dump (.sql.gz, zero images) and uploads
# it to the configured cloud backup endpoint (Google Apps Script -> Drive)
# whenever internet is available. Designed to run every 18 hours via Task Scheduler.
# ==============================================================================

param (
    [switch]$Force
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$InstallDir = Split-Path -Parent $ScriptDir
$LogsDir = Join-Path $InstallDir "logs"
if (-not (Test-Path $LogsDir)) {
    New-Item -ItemType Directory -Path $LogsDir -Force | Out-Null
}
$LogFile = Join-Path $LogsDir "cloud-backup.log"

function Write-CloudLog([string]$msg, [string]$color = "White") {
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "[$ts] $msg"
    Add-Content -Path $LogFile -Value $line -ErrorAction SilentlyContinue
    Write-Host $msg -ForegroundColor $color
}

# 1. Load .env / config\.env
$envFile = Join-Path $InstallDir ".env"
if (-not (Test-Path $envFile)) {
    $envFile = Join-Path $InstallDir "config\.env"
}

$dbHost = "127.0.0.1"
$dbPort = "5432"
$dbName = "letsbuyit_business"
$dbUser = "letsbuyit_app"
$dbPassword = ""
$cloudUrl = ""
$cloudSecret = ""

if (Test-Path $envFile) {
    Get-Content $envFile | ForEach-Object {
        $line = $_.Trim()
        if ($line -and -not $line.StartsWith("#") -and $line.Contains("=")) {
            $parts = $line.Split("=", 2)
            $key = $parts[0].Trim()
            $val = $parts[1].Trim().Trim('"').Trim("'")
            switch ($key) {
                "DB_HOST" { if ($val) { $dbHost = $val } }
                "DB_PORT" { if ($val) { $dbPort = $val } }
                "DB_NAME" { if ($val) { $dbName = $val } }
                "DB_USER" { if ($val) { $dbUser = $val } }
                "DB_PASSWORD" { if ($val) { $dbPassword = $val } }
                "CLOUD_BACKUP_URL" { $cloudUrl = $val }
                "CLOUD_BACKUP_SECRET" { $cloudSecret = $val }
            }
        }
    }
}

if (-not $cloudUrl -or -not $cloudUrl.StartsWith("http")) {
    Write-CloudLog "[i] CLOUD_BACKUP_URL is not configured in .env. Skipping cloud upload." "Yellow"
    exit 0
}

# 2. Quick Internet Connectivity Check (exit silently if offline)
if (-not ([System.Net.NetworkInformation.NetworkInterface]::GetIsNetworkAvailable())) {
    Write-CloudLog "[i] Network offline. Cloud backup deferred to next schedule." "Yellow"
    exit 0
}

try {
    $uri = [Uri]$cloudUrl
    $req = [System.Net.WebRequest]::Create("https://$($uri.Host)")
    $req.Method = "HEAD"
    $req.Timeout = 5000
    $resp = $req.GetResponse()
    $resp.Close()
} catch [System.Net.WebException] {
    # HTTP 4xx/3xx/405 still proves internet + host reachability; only fail if no response
    if (-not $_.Exception.Response) {
        Write-CloudLog "[i] Internet unreachable ($($_.Exception.Message)). Cloud backup deferred." "Yellow"
        exit 0
    }
} catch {
    Write-CloudLog "[i] Connectivity check failed. Cloud backup deferred." "Yellow"
    exit 0
}

# 3. Locate PostgreSQL binaries (pg_dump.exe & psql.exe)
$pgDumpPath = ""
$psqlPath = ""
$pgDumpCmd = Get-Command "pg_dump.exe" -ErrorAction SilentlyContinue
if ($pgDumpCmd) {
    $pgDumpPath = $pgDumpCmd.Source
} else {
    $foundDump = Get-ChildItem "C:\Program Files\PostgreSQL\*\bin\pg_dump.exe" -ErrorAction SilentlyContinue | Select-Object -Last 1
    if ($foundDump) { $pgDumpPath = $foundDump.FullName }
}

$psqlCmd = Get-Command "psql.exe" -ErrorAction SilentlyContinue
if ($psqlCmd) {
    $psqlPath = $psqlCmd.Source
} else {
    $foundPsql = Get-ChildItem "C:\Program Files\PostgreSQL\*\bin\psql.exe" -ErrorAction SilentlyContinue | Select-Object -Last 1
    if ($foundPsql) { $psqlPath = $foundPsql.FullName }
}

# 4. Resolve Store ID & Store Name from DB (fallback to machine hostname)
$storeId = "unregistered"
$storeName = $env:COMPUTERNAME

if ($psqlPath) {
    $oldPass = $env:PGPASSWORD
    $env:PGPASSWORD = $dbPassword
    $prevErr = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $row = & "$psqlPath" -h $dbHost -p $dbPort -U $dbUser -d $dbName -t -A -c 'SELECT id::text || ''|'' || name FROM businesses ORDER BY "createdAt" ASC LIMIT 1;' 2>$null
        if ($LASTEXITCODE -eq 0 -and $row) {
            $firstLine = ($row | Select-Object -First 1).ToString().Trim()
            if ($firstLine.Contains("|")) {
                $segs = $firstLine.Split("|", 2)
                if ($segs[0].Trim()) { $storeId = $segs[0].Trim() }
                if ($segs[1].Trim()) { $storeName = $segs[1].Trim() }
            }
        }
    } catch {} finally {
        $ErrorActionPreference = $prevErr
        $env:PGPASSWORD = $oldPass
    }
}

# 5. Create Database-Only Dump (no images)
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$tempDir = Join-Path $env:TEMP "lbi_cloud_backup_$timestamp"
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null
$sqlFile = Join-Path $tempDir "database.sql"
$gzFile = Join-Path $tempDir "db_${timestamp}.sql.gz"

try {
    $dumped = $false
    if ($pgDumpPath) {
        $oldPass = $env:PGPASSWORD
        $env:PGPASSWORD = $dbPassword
        $prevErr = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            & "$pgDumpPath" -h $dbHost -p $dbPort -U $dbUser -d $dbName --no-owner --clean --if-exists -f "$sqlFile" 2>$null
            if ($LASTEXITCODE -eq 0 -and (Test-Path $sqlFile)) {
                $dumped = $true
            }
        } finally {
            $ErrorActionPreference = $prevErr
            $env:PGPASSWORD = $oldPass
        }
    } else {
        $dockerCmd = Get-Command "docker.exe" -ErrorAction SilentlyContinue
        if ($dockerCmd) {
            $prevErr = $ErrorActionPreference
            $ErrorActionPreference = "Continue"
            try {
                & docker exec helsinki-worker-db-1 pg_dump -U $dbUser -d $dbName --no-owner --clean --if-exists > "$sqlFile" 2>$null
                if ($LASTEXITCODE -eq 0 -and (Test-Path $sqlFile)) {
                    $dumped = $true
                }
            } finally {
                $ErrorActionPreference = $prevErr
            }
        }
    }

    if (-not $dumped -or ((Get-Item $sqlFile).Length -eq 0)) {
        Write-CloudLog "[ERROR] Failed to generate PostgreSQL dump." "Red"
        exit 1
    }

    # 6. Deduplicate via SHA-256 of raw SQL dump (skip upload if DB hasn't changed)
    $sha256Hash = (Get-FileHash -Path $sqlFile -Algorithm SHA256).Hash
    $hashMarker = Join-Path $LogsDir ".last_cloud_db_hash"
    if (-not $Force -and (Test-Path $hashMarker)) {
        $lastHash = (Get-Content $hashMarker -Raw -ErrorAction SilentlyContinue).Trim()
        if ($lastHash -eq $sha256Hash) {
            Write-CloudLog "[OK] Database unchanged since last cloud backup (SHA256 match). Skipping upload." "Gray"
            exit 0
        }
    }

    # 7. Gzip compress the SQL dump using built-in .NET GZipStream
    $inStream = [System.IO.File]::OpenRead($sqlFile)
    $outStream = [System.IO.File]::Create($gzFile)
    $gzipStream = New-Object System.IO.Compression.GZipStream($outStream, [System.IO.Compression.CompressionMode]::Compress)
    try {
        $inStream.CopyTo($gzipStream)
    } finally {
        $gzipStream.Dispose()
        $outStream.Dispose()
        $inStream.Dispose()
    }

    $gzBytes = [System.IO.File]::ReadAllBytes($gzFile)
    $sizeKb = [math]::Round($gzBytes.Length / 1KB, 1)
    $b64 = [Convert]::ToBase64String($gzBytes)

    $payload = @{
        token         = $cloudSecret
        storeId       = $storeId
        storeName     = $storeName
        fileName      = "db_${timestamp}.sql.gz"
        sha256        = $sha256Hash
        contentBase64 = $b64
    } | ConvertTo-Json -Compress

    Write-CloudLog "-> Uploading DB backup ($sizeKb KB) for '$storeName' ($storeId)..." "White"
    $res = Invoke-RestMethod -Uri $cloudUrl -Method Post -ContentType "application/json" -Body $payload -TimeoutSec 90

    if ($res -and $res.ok -eq $true) {
        $sha256Hash | Set-Content -Path $hashMarker -Encoding Ascii
        Write-CloudLog "[OK] Cloud DB backup uploaded: $($res.fileName) (Folder: $($res.folder), Pruned old: $($res.deletedOldCount))" "Green"
    } else {
        $errDetail = if ($res -and $res.error) { $res.error } else { "Unexpected response from cloud endpoint" }
        Write-CloudLog "[ERROR] Cloud backup upload rejected: $errDetail" "Red"
        exit 1
    }
} finally {
    Remove-Item -Recurse -Force $tempDir -ErrorAction SilentlyContinue
}
