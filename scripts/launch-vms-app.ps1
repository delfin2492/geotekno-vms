$ErrorActionPreference = 'SilentlyContinue'
$RootDir = Split-Path -Parent $PSScriptRoot
$BackendDir = Join-Path $RootDir 'backend'
$LogsDir = Join-Path $RootDir 'logs'
if (-not (Test-Path $LogsDir)) {
    New-Item -ItemType Directory -Path $LogsDir -Force | Out-Null
}

$Port = 3000
$AppUrl = "http://localhost:$Port"
$StatusUrl = "$AppUrl/api/status"

function Test-VmsReady {
    try {
        $resp = Invoke-WebRequest -Uri $StatusUrl -UseBasicParsing -TimeoutSec 2
        return ($resp.StatusCode -eq 200)
    } catch {
        return $false
    }
}

# 1. Jika backend VMS belum berjalan, nyalakan secara silent di background
if (-not (Test-VmsReady)) {
    $env:NODE_ENV = 'production'
    $env:HTTP_PORT = "$Port"
    $env:TCP_HOST = '0.0.0.0'
    $env:TCP_PORT = '20005'
    $env:DB_HOST = 'localhost'
    $env:DB_PORT = '5432'
    $env:DB_USER = 'nav_user'
    $env:DB_PASSWORD = 'nav_password123'
    $env:DB_NAME = 'navigation_db'
    $env:LOG_INTERVAL_SEC = '1.0'

    $NodeCmd = (Get-Command node -ErrorAction SilentlyContinue).Source
    if (-not $NodeCmd) {
        Add-Type -AssemblyName PresentationFramework
        [System.Windows.MessageBox]::Show("Node.js tidak ditemukan di PATH. Jalankan install-vms-minipc.bat terlebih dahulu.", "GeoTekno VMS")
        exit 1
    }

    Start-Process -FilePath $NodeCmd `
        -ArgumentList 'src/index.js' `
        -WorkingDirectory $BackendDir `
        -WindowStyle Hidden `
        -RedirectStandardOutput (Join-Path $LogsDir 'vms-app.log') `
        -RedirectStandardError (Join-Path $LogsDir 'vms-app.err.log')

    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 500
        if (Test-VmsReady) { break }
    }
}

# 2. Buka Dashboard VMS sebagai jendela aplikasi mandiri (Edge/Chrome --app mode)
$EdgePaths = @(
    "$env:ProgramFiles (x86)\Microsoft\Edge\Application\msedge.exe",
    "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
)
$ChromePaths = @(
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "$env:ProgramFiles (x86)\Google\Chrome\Application\chrome.exe",
    "$env:LocalAppData\Google\Chrome\Application\chrome.exe"
)

$BrowserExe = ($EdgePaths + $ChromePaths) | Where-Object { Test-Path $_ } | Select-Object -First 1

if ($BrowserExe) {
    Start-Process -FilePath $BrowserExe -ArgumentList "--app=$AppUrl", "--start-maximized"
} else {
    Start-Process $AppUrl
}
