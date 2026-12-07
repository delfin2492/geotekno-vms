# Panduan Menjalankan GeoTekno VMS Native di Mini PC Windows (Tanpa Docker)

Skema ini membuat **Dashboard VMS + Backend + WebSocket + TCP Gateway (`20005`, `20006`, `2006`)** berjalan dalam **1 proses Node.js ringan (~250–300 MB total termasuk PostgreSQL)** tanpa Docker/WSL2, sehingga tetap lancar berjalan berdampingan dengan **SmartBox** di Mini PC.

---

## 1. Prasyarat di Mini PC Windows
1. **Node.js LTS** (v20 atau v22)
2. **PostgreSQL 16 + PostGIS** (install via *Stack Builder* saat instalasi PostgreSQL Windows, centang **PostGIS Bundle**)

---

## 2. Siapkan Database Lokal
Buka **Command Prompt / PowerShell** di folder `Box Navigasi`, lalu jalankan:

```powershell
psql -U postgres -f scripts/setup-minipc-db.sql
```

*(Opsional)* Jika ingin memindahkan data dari `backup_vms.dump`:
```powershell
pg_restore -U nav_user -d navigation_db --clean --if-exists --no-owner --no-acl backup_vms.dump
```

---

## 3. Jalankan Dashboard VMS
Klik dua kali atau jalankan dari terminal:

```bat
start-vms-minipc.bat
```

Skrip ini otomatis:
1. Menginstall dependency `backend` (jika belum ada)
2. Mem-build `frontend/dist` (jika belum ada)
3. Menjalankan server VMS di:
   - **Dashboard VMS:** `http://localhost:3000` (atau `http://<IP-MINI-PC>:3000`)
   - **TCP Gateway NMEA 2000 (CAN):** port `20005`
   - **TCP Gateway Modbus:** port `20006`
   - **TCP Gateway NMEA 0183 / Custom Agent:** rentang port `20007–20020` (otomatis listening setelah Agent dibuat di Dashboard)

> Jika ingin mengubah port web (misal ke port `80`), cukup ubah `set HTTP_PORT=3000` di `start-vms-minipc.bat`. Pastikan tidak bentrok dengan port Dashboard SmartBox (misal `5000` atau `8088`).

---

## 4. Buka Firewall Windows (Agar USR & LAN Bisa Masuk)
Jalankan di **PowerShell (Run as Administrator)**:

```powershell
New-NetFirewallRule -DisplayName "GeoTekno VMS Native" -Direction Inbound -LocalPort 3000,20005-20020 -Protocol TCP -Action Allow
```

---

## 5. Auto-Start saat Mini PC Nyala
Gunakan **Task Scheduler** Windows:
1. Buat Task baru → centang **Run whether user is logged on or not**.
2. **Trigger:** *At startup*.
3. **Action:** Start a program → arahkan ke `start-vms-minipc.bat` (isi *Start in* dengan path folder `Box Navigasi`).

