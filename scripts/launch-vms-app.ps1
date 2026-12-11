$ErrorActionPreference = 'Continue'
$RootDir = Split-Path -Parent $PSScriptRoot
$BackendDir = Join-Path $RootDir 'backend'
$LogsDir = Join-Path $RootDir 'logs'
if (-not (Test-Path $LogsDir)) {
    New-Item -ItemType Directory -Path $LogsDir -Force | Out-Null
}
$LauncherLog = Join-Path $LogsDir 'vms-launcher.log'
function Write-Log($msg) {
    Add-Content -Path $LauncherLog -Value ("[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg)
}

Write-Log "=== Launch VMS App ==="

$Port = 3000
$AppUrl = "http://localhost:$Port"
$StatusUrl = "http://127.0.0.1:$Port/api/status"

function Test-VmsReady {
    try {
        $resp = Invoke-WebRequest -Uri $StatusUrl -UseBasicParsing -TimeoutSec 2 -ErrorAction Stop
        return ($resp.StatusCode -eq 200)
    } catch {
        return $false
    }
}

# 1. Jika backend VMS belum berjalan, nyalakan secara silent di background
if (-not (Test-VmsReady)) {
    Write-Log "Backend belum aktif, memulai Node.js..."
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
    if (-not $NodeCmd -and (Test-Path 'C:\Program Files\nodejs\node.exe')) {
        $NodeCmd = 'C:\Program Files\nodejs\node.exe'
    }
    if (-not $NodeCmd) {
        Write-Log "ERROR: node.exe tidak ditemukan"
        Add-Type -AssemblyName PresentationFramework
        [System.Windows.MessageBox]::Show("Node.js tidak ditemukan. Jalankan install-vms-minipc.bat terlebih dahulu.", "GeoTekno VMS")
        exit 1
    }

    $OutLog = Join-Path $LogsDir 'vms-app.log'
    $ErrLog = Join-Path $LogsDir 'vms-app.err.log'
    $proc = Start-Process -FilePath $NodeCmd `
        -ArgumentList 'src/index.js' `
        -WorkingDirectory $BackendDir `
        -WindowStyle Hidden `
        -RedirectStandardOutput $OutLog `
        -RedirectStandardError $ErrLog `
        -PassThru

    $ready = $false
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 500
        if ($proc.HasExited) {
            Write-Log "ERROR: Node.js berhenti lebih awal (ExitCode=$($proc.ExitCode))"
            break
        }
        if (Test-VmsReady) {
            $ready = $true
            break
        }
    }

    if (-not $ready) {
        Write-Log "ERROR: Server VMS tidak merespons di $StatusUrl"
        Add-Type -AssemblyName PresentationFramework
        [System.Windows.MessageBox]::Show("Gagal menjalankan server VMS. Cek log di:`n$ErrLog", "GeoTekno VMS")
        exit 1
    }
    Write-Log "Backend siap di $AppUrl"
} else {
    Write-Log "Backend sudah aktif sebelumnya."
}

# 2. Buka Dashboard VMS sebagai jendela aplikasi mandiri (Edge/Chrome --app mode)
$EdgePaths = @(
    "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
    "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
)
$ChromePaths = @(
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
    "$env:LocalAppData\Google\Chrome\Application\chrome.exe"
)

$BrowserExe = ($EdgePaths + $ChromePaths) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
Write-Log "Membuka UI dengan: $BrowserExe"

if ($BrowserExe) {
    Start-Process -FilePath $BrowserExe -ArgumentList "--app=$AppUrl", "--start-maximized"
} else {
    Start-Process $AppUrl
}
