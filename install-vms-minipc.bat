@echo off
setlocal enabledelayedexpansion
cd /d "%~dp0"

echo ============================================================
echo  GeoTekno VMS - 1-Click Installer Mini PC (Native Windows)
echo ============================================================
echo.

:: 0. Cek hak akses Administrator (diperlukan untuk Firewall, System PATH, & Task Scheduler)
net session >nul 2>&1
if errorlevel 1 (
    echo [PERINGATAN] Skrip ini sebaiknya dijalankan sebagai Administrator
    echo              agar bisa mengatur Firewall, PATH PostgreSQL, dan Auto-Start.
    echo              Klik kanan file ini -^> Run as administrator.
    echo.
    pause
)

:: 1. Cek Node.js (auto-install via winget jika belum ada)
where node >nul 2>&1
if errorlevel 1 (
    echo [INFO] Node.js belum terinstall.
    set /p INSTALL_NODE="Install Node.js LTS otomatis via winget sekarang? (Y/N): "
    if /i "!INSTALL_NODE!"=="Y" (
        winget install OpenJS.NodeJS.LTS --accept-package-agreements --accept-source-agreements
        if errorlevel 1 (
            echo [ERROR] Gagal install Node.js via winget. Silakan install manual dari https://nodejs.org
            pause
            exit /b 1
        )
        for /f "delims=" %%p in ('powershell -NoProfile -Command "[Environment]::GetEnvironmentVariable('Path','Machine')+';'+[Environment]::GetEnvironmentVariable('Path','User')"') do set "PATH=%%p"
    ) else (
        echo [ERROR] Node.js wajib terinstall terlebih dahulu.
        pause
        exit /b 1
    )
)
for /f "tokens=*" %%v in ('node -v') do echo [OK] Node.js terdeteksi: %%v

:: 2. Cek PostgreSQL 16 (auto-install via winget jika belum ada)
where psql >nul 2>&1
if errorlevel 1 (
    if exist "C:\Program Files\PostgreSQL\16\bin\psql.exe" (
        set "PATH=C:\Program Files\PostgreSQL\16\bin;%PATH%"
        echo [INFO] Menambahkan PostgreSQL 16\bin ke System PATH...
        powershell -NoProfile -Command "$p=[Environment]::GetEnvironmentVariable('Path','Machine'); if($p -notlike '*PostgreSQL\16\bin*'){[Environment]::SetEnvironmentVariable('Path',$p+';C:\Program Files\PostgreSQL\16\bin','Machine')}" >nul 2>&1
    ) else (
        echo [INFO] PostgreSQL 16 belum terinstall.
        set /p INSTALL_PG="Install PostgreSQL 16 otomatis via winget sekarang? (Y/N): "
        if /i "!INSTALL_PG!"=="Y" (
            winget install PostgreSQL.PostgreSQL.16 --accept-package-agreements --accept-source-agreements
            if errorlevel 1 (
                echo [ERROR] Gagal install PostgreSQL 16 via winget.
                pause
                exit /b 1
            )
            set "PATH=C:\Program Files\PostgreSQL\16\bin;%PATH%"
            powershell -NoProfile -Command "$p=[Environment]::GetEnvironmentVariable('Path','Machine'); if($p -notlike '*PostgreSQL\16\bin*'){[Environment]::SetEnvironmentVariable('Path',$p+';C:\Program Files\PostgreSQL\16\bin','Machine')}" >nul 2>&1
        ) else (
            echo [ERROR] PostgreSQL 16 wajib terinstall terlebih dahulu.
            pause
            exit /b 1
        )
    )
)
for /f "tokens=*" %%v in ('psql --version') do echo [OK] PostgreSQL terdeteksi: %%v

:: 2b. Cek PostGIS (auto-download & silent install dari OSGeo jika belum ada)
if not exist "C:\Program Files\PostgreSQL\16\lib\postgis-3.dll" (
    echo [INFO] PostGIS belum terpasang di PostgreSQL 16.
    set /p INSTALL_POSTGIS="Unduh & install PostGIS otomatis sekarang? (Y/N): "
    if /i "!INSTALL_POSTGIS!"=="Y" (
        echo [INFO] Mengunduh installer PostGIS terbaru untuk PostgreSQL 16...
        powershell -NoProfile -Command "$base='https://download.osgeo.org/postgis/windows/pg16/'; $file=((Invoke-WebRequest -Uri $base -UseBasicParsing).Links.href | Where-Object { $_ -like '*setup*.exe' } | Select-Object -Last 1); if(-not $file){exit 1}; Invoke-WebRequest -Uri ($base+$file) -OutFile ($env:TEMP+'\postgis-pg16-setup.exe')"
        if errorlevel 1 (
            echo [ERROR] Gagal mengunduh installer PostGIS.
            pause
            exit /b 1
        )
        echo [INFO] Menginstall PostGIS secara silent...
        start /wait "" "%TEMP%\postgis-pg16-setup.exe" /S
        del /f /q "%TEMP%\postgis-pg16-setup.exe" >nul 2>&1
    )
)

:: 3. Auto-fix bug installer PostGIS Windows (libwinpthread-1.dll hanya ada di postgisgui)
if exist "C:\Program Files\PostgreSQL\16\bin\postgisgui\libwinpthread-1.dll" (
    if not exist "C:\Program Files\PostgreSQL\16\bin\libwinpthread-1.dll" (
        echo [FIX] Menyalin libwinpthread-1.dll ke PostgreSQL\16\bin...
        copy /y "C:\Program Files\PostgreSQL\16\bin\postgisgui\libwinpthread-1.dll" "C:\Program Files\PostgreSQL\16\bin\" >nul
    )
)

:: 4. Setup Database & Ekstensi PostGIS
echo.
echo [1/5] Menyiapkan database navigation_db dan PostGIS...
echo       (Masukkan password superuser 'postgres' jika diminta)
psql -U postgres -f scripts\setup-minipc-db.sql
if errorlevel 1 (
    echo [ERROR] Gagal setup database. Pastikan service PostgreSQL berjalan dan PostGIS sudah terinstall.
    pause
    exit /b 1
)

:: 5. Opsional Restore backup_vms.dump jika tersedia
if exist "backup_vms.dump" (
    echo.
    set /p DO_RESTORE="Ditemukan file backup_vms.dump. Restore data lama sekarang? (Y/N): "
    if /i "!DO_RESTORE!"=="Y" (
        echo [INFO] Me-restore backup_vms.dump ke navigation_db...
        set PGPASSWORD=nav_password123
        pg_restore -U nav_user -d navigation_db --clean --if-exists --no-owner --no-acl backup_vms.dump
        set PGPASSWORD=
        echo [OK] Proses restore selesai.
    )
)

:: 6. Install Dependencies Backend
echo.
echo [2/5] Memeriksa & menginstall dependencies backend...
pushd backend
if not exist "node_modules" (
    call npm install --omit=dev
    if errorlevel 1 (
        popd
        echo [ERROR] Gagal npm install di backend.
        pause
        exit /b 1
    )
) else (
    echo [OK] backend\node_modules sudah tersedia.
)
popd

:: 7. Build Frontend React/Vite
echo.
echo [3/5] Membuild dashboard frontend...
pushd frontend
if not exist "node_modules" (
    call npm install
)
call npm run build
if errorlevel 1 (
    echo [RETRY] Memperbaiki native binding rolldown Windows dan build ulang...
    call npm install @rolldown/binding-win32-x64-msvc --no-save
    call npm run build
    if errorlevel 1 (
        popd
        echo [ERROR] Gagal membuild frontend. Coba hapus frontend\node_modules dan package-lock.json lalu ulangi.
        pause
        exit /b 1
    )
)
popd
echo [OK] Frontend berhasil di-build ke frontend\dist.

:: 8. Buka Windows Firewall untuk VMS (Web 3000 & TCP Gateway 20005-20020)
echo.
echo [4/5] Mengatur Windows Firewall untuk port 3000, 20005-20020...
powershell -NoProfile -Command "Remove-NetFirewallRule -DisplayName 'GeoTekno VMS Native' -ErrorAction SilentlyContinue; New-NetFirewallRule -DisplayName 'GeoTekno VMS Native' -Direction Inbound -LocalPort 3000,20005-20020 -Protocol TCP -Action Allow" >nul 2>&1
if errorlevel 1 (
    echo [PERINGATAN] Gagal mengatur Firewall otomatis (jalankan sebagai Administrator jika diperlukan).
) else (
    echo [OK] Firewall Windows telah dibuka untuk GeoTekno VMS.
)

:: 9. Opsional Daftarkan Auto-Start di Task Scheduler
echo.
echo [5/5] Pengaturan Auto-Start saat Windows menyala...
set /p DO_AUTOSTART="Daftarkan GeoTekno VMS agar otomatis jalan saat Mini PC boot? (Y/N): "
if /i "!DO_AUTOSTART!"=="Y" (
    schtasks /create /tn "GeoTekno VMS AutoStart" /tr "\"%~dp0start-vms-minipc.bat\"" /sc onstart /ru SYSTEM /rl HIGHEST /f >nul 2>&1
    if errorlevel 1 (
        echo [PERINGATAN] Gagal membuat Task Scheduler (pastikan Run as Administrator).
    ) else (
        echo [OK] Task 'GeoTekno VMS AutoStart' berhasil didaftarkan.
    )
)

:: 10. Buat Shortcut Desktop GeoTekno VMS App
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=(New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'GeoTekno VMS.lnk')); $s.TargetPath='wscript.exe'; $s.Arguments='\"%~dp0GeoTekno-VMS-App.vbs\"'; $s.WorkingDirectory='%~dp0'; if(Test-Path '%~dp0scripts\vms-app.ico'){$s.IconLocation='%~dp0scripts\vms-app.ico'}; $s.Description='GeoTekno VMS Desktop App'; $s.Save()" >nul 2>&1
if not errorlevel 1 echo [OK] Shortcut 'GeoTekno VMS' berhasil dibuat di Desktop.

echo.
echo ============================================================
echo  INSTALASI SELESAI!
echo  Dashboard VMS : http://localhost:3000
echo  TCP NMEA 2000 : Port 20005
echo  TCP Modbus    : Port 20006
echo  TCP NMEA 0183 / Custom : Port 20007-20020
echo ============================================================
echo.
set /p DO_RUN="Jalankan GeoTekno VMS sekarang? (Y/N): "
if /i "!DO_RUN!"=="Y" (
    call "%~dp0start-vms-minipc.bat"
)
endlocal

