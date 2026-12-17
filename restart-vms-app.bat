@echo off
setlocal
cd /d "%~dp0"

echo ============================================================
echo  GeoTekno VMS - Restart Desktop App & Backend Service
echo ============================================================

echo [1/2] Menghentikan proses backend VMS (src/index.js)...
powershell -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"name='node.exe'\" | Where-Object { $_.CommandLine -match 'src[/\\]index\.js' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"

timeout /t 1 /nobreak >nul

echo [2/2] Menyalakan ulang GeoTekno VMS App...
start "" wscript.exe "%~dp0GeoTekno-VMS-App.vbs"

echo [OK] GeoTekno VMS sedang dijalankan ulang!
timeout /t 2 /nobreak >nul
endlocal
