@echo off
setlocal
cd /d "%~dp0"

echo ============================================================
echo  GeoTekno VMS - Native Mini PC Launcher (Tanpa Docker)
echo ============================================================

:: Konfigurasi Environment Native Mini PC
set NODE_ENV=production
set HTTP_PORT=3000
set TCP_HOST=0.0.0.0
set TCP_PORT=20005
set DB_HOST=localhost
set DB_PORT=5432
set DB_USER=nav_user
set DB_PASSWORD=nav_password123
set DB_NAME=navigation_db
set LOG_INTERVAL_SEC=1.0

:: 1. Install dependencies backend jika belum ada
if not exist "backend\node_modules" (
    echo [1/3] Menginstall dependencies backend...
    pushd backend
    call npm install --omit=dev
    if errorlevel 1 exit /b 1
    popd
)

:: 2. Build frontend React/Vite jika dist belum ada
if not exist "frontend\dist\index.html" (
    echo [2/3] Membuild frontend dashboard...
    pushd frontend
    if not exist "node_modules" call npm install
    call npm run build
    if errorlevel 1 exit /b 1
    popd
)

:: 3. Jalankan Backend + Frontend + WebSocket dalam 1 proses Node.js
echo [3/3] Menjalankan GeoTekno VMS di http://localhost:%HTTP_PORT% ...
pushd backend
node src/index.js
popd

