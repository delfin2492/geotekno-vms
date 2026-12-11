@echo off
setlocal
cd /d "%~dp0"

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$s=(New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'GeoTekno VMS.lnk'));" ^
  "$s.TargetPath='wscript.exe';" ^
  "$s.Arguments='\"%~dp0GeoTekno-VMS-App.vbs\"';" ^
  "$s.WorkingDirectory='%~dp0';" ^
  "if(Test-Path '%~dp0scripts\vms-app.ico'){$s.IconLocation='%~dp0scripts\vms-app.ico'};" ^
  "$s.Description='GeoTekno VMS Desktop App';" ^
  "$s.Save()"

echo [OK] Shortcut 'GeoTekno VMS' berhasil dibuat di Desktop!
pause
