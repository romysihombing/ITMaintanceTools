@echo off
setlocal
chcp 65001 >nul
title Fitur Inspeksi Maintenance IT - Perangkat User
color 0F

set "BAT_SELF=%~f0"
set "BAT_DIR=%~dp0"
set "CONFIG_FILE=%BAT_DIR%inspeksi_config.ini"
set "INSPEKSI_LOG="

:: ============================================================================
:: KONFIGURASI DEFAULT FOLDER SHARING (OPSIONAL - BOLEH DIISI LANGSUNG DI SINI)
:: Contoh pengisian jika path sharing kantor sudah tetap:
::   set "DEFAULT_SHARE_BASE=\\172.22.1.10\Sharing"
::   set "DEFAULT_FOLDER_STAFF=\\172.22.1.10\Sharing\Staff"
::   set "DEFAULT_FOLDER_SPV=\\172.22.1.10\Sharing\SPV"
::   set "DEFAULT_FOLDER_MANAGER=\\172.22.1.10\Sharing\Manager"
:: Jika dikosongkan, script akan membaca inspeksi_config.ini atau meminta input
:: saat Anda memilih menu 5 (Cek Akses Matrix).
:: ============================================================================
set "DEFAULT_SHARE_BASE="
set "DEFAULT_FOLDER_STAFF="
set "DEFAULT_FOLDER_SPV="
set "DEFAULT_FOLDER_MANAGER="

call :LOAD_CONFIG

:MAIN_MENU
cls
echo ============================================================================
echo               FITUR INSPEKSI MAINTENANCE PERANGKAT USER (IT)
echo ============================================================================
call :RUN_PS HEADER
echo ============================================================================
echo  Pilih Menu Inspeksi:
echo    [1] Cek DNS (Tokopedia, Shopee, Blibli, Lazada, Detik, Kompas,
echo                 WhatsApp, TikTok, Telegram, Instagram, Facebook, Gmail)
echo    [2] Cek Akses USB (Driver USBSTOR, Policy, WriteProtect, Flashdisk/HP)
echo    [3] Cek Akses Wi-Fi dan Bluetooth (Radio, Adapter, Service, Policy)
echo    [4] Cek Akses Microsoft Store (Wajib Terblokir / Tidak Bisa Dibuka)
echo    [5] Cek Akses Matrix - Folder Sharing (Staff vs SPV vs Manager)
echo    [6] Jalankan Semua Inspeksi Sekaligus (1 - 5) + Simpan Laporan
echo    [7] Atur / Ubah Path Folder Sharing (Matrix)
echo    [0] Keluar
echo ============================================================================
set "PILIH="
set /p "PILIH=Masukkan pilihan [0-7]: "

if "%PILIH%"=="1" goto MENU_DNS
if "%PILIH%"=="2" goto MENU_USB
if "%PILIH%"=="3" goto MENU_WIRELESS
if "%PILIH%"=="4" goto MENU_STORE
if "%PILIH%"=="5" goto MENU_MATRIX
if "%PILIH%"=="6" goto MENU_ALL
if "%PILIH%"=="7" goto MENU_CONFIG_MATRIX
if "%PILIH%"=="0" goto END_SCRIPT

echo.
echo [PERINGATAN] Pilihan "%PILIH%" tidak valid. Silakan pilih angka 0 sampai 7.
timeout /t 2 >nul
goto MAIN_MENU

:MENU_DNS
cls
call :RUN_PS DNS
echo.
set "SUB_DNS="
set /p "SUB_DNS=Tekan [B] untuk tes buka URL di browser, atau [Enter] kembali ke menu: "
if /i "%SUB_DNS%"=="B" (
    call :OPEN_URL_TEST
)
goto MAIN_MENU

:MENU_USB
cls
call :RUN_PS USB
echo.
pause
goto MAIN_MENU

:MENU_WIRELESS
cls
call :RUN_PS WIRELESS
echo.
pause
goto MAIN_MENU

:MENU_STORE
cls
call :RUN_PS STORE
echo.
set "SUB_STORE="
set /p "SUB_STORE=Tekan [T] untuk uji coba buka Microsoft Store sekarang, atau [Enter] kembali: "
if /i "%SUB_STORE%"=="T" (
    call :RUN_PS STORE_TEST
    echo.
    pause
)
goto MAIN_MENU

:MENU_MATRIX
cls
call :ENSURE_MATRIX_CONFIG
if errorlevel 1 (
    echo.
    pause
    goto MAIN_MENU
)
call :SELECT_MATRIX_ROLE
if errorlevel 1 goto MAIN_MENU
call :RUN_PS MATRIX
echo.
pause
goto MAIN_MENU

:MENU_ALL
cls
echo ============================================================================
echo              MENJALANKAN SELURUH INSPEKSI PERANGKAT (POIN 1 - 5)
echo ============================================================================
echo.
call :PREPARE_LOG_FILE
call :RUN_PS HEADER
call :RUN_PS DNS
echo.
call :RUN_PS USB
echo.
call :RUN_PS WIRELESS
echo.
call :RUN_PS STORE
echo.
if defined FOLDER_SPV goto MENU_ALL_RUN_MATRIX
if defined FOLDER_MANAGER goto MENU_ALL_RUN_MATRIX
goto MENU_ALL_ASK_MATRIX

:MENU_ALL_RUN_MATRIX
call :SELECT_MATRIX_ROLE
if not errorlevel 1 call :RUN_PS MATRIX
goto MENU_ALL_DONE

:MENU_ALL_ASK_MATRIX
echo ============================================================================
echo [5] INSPEKSI AKSES MATRIX (FOLDER SHARING) - KONFIGURASI DIPERLUKAN
echo ============================================================================
set "SETUP_M="
set /p "SETUP_M=Path Folder Sharing belum diatur. Atur sekarang? [Y/N]: "
if /i not "%SETUP_M%"=="Y" (
    echo [LEWATI] Inspeksi Matrix dilewati.
    goto MENU_ALL_DONE
)
call :CONFIGURE_MATRIX_PATHS
if errorlevel 1 goto MENU_ALL_DONE
call :SELECT_MATRIX_ROLE
if not errorlevel 1 call :RUN_PS MATRIX

:MENU_ALL_DONE
echo.
echo ============================================================================
echo   INSPEKSI LENGKAP SELESAI!
if defined INSPEKSI_LOG if exist "%INSPEKSI_LOG%" echo   Laporan tersimpan di: %INSPEKSI_LOG%
echo ============================================================================
set "INSPEKSI_LOG="
echo.
pause
goto MAIN_MENU

:MENU_CONFIG_MATRIX
cls
call :CONFIGURE_MATRIX_PATHS
echo.
pause
goto MAIN_MENU

:OPEN_URL_TEST
echo.
echo Masukkan domain yang ingin diuji buka di browser default
echo (contoh: tokopedia.com / shopee.co.id / web.whatsapp.com / mail.google.com)
set "TEST_URL="
set /p "TEST_URL=URL / Domain (kosongkan untuk batal): "
if "%TEST_URL%"=="" exit /b 0
echo Membuka https://%TEST_URL% ...
start "" "https://%TEST_URL%"
timeout /t 2 >nul
exit /b 0

:LOAD_CONFIG
set "SHARE_BASE=%DEFAULT_SHARE_BASE%"
set "FOLDER_STAFF=%DEFAULT_FOLDER_STAFF%"
set "FOLDER_SPV=%DEFAULT_FOLDER_SPV%"
set "FOLDER_MANAGER=%DEFAULT_FOLDER_MANAGER%"
if exist "%CONFIG_FILE%" (
    for /f "usebackq tokens=1,* delims==" %%A in ("%CONFIG_FILE%") do (
        if /i "%%A"=="SHARE_BASE" if not "%%B"=="" set "SHARE_BASE=%%B"
        if /i "%%A"=="FOLDER_STAFF" if not "%%B"=="" set "FOLDER_STAFF=%%B"
        if /i "%%A"=="FOLDER_SPV" if not "%%B"=="" set "FOLDER_SPV=%%B"
        if /i "%%A"=="FOLDER_MANAGER" if not "%%B"=="" set "FOLDER_MANAGER=%%B"
    )
)
exit /b 0

:ENSURE_MATRIX_CONFIG
if not defined FOLDER_SPV if not defined FOLDER_MANAGER goto ENSURE_MATRIX_NEED_CFG
echo Konfigurasi Path Folder Sharing saat ini:
if defined FOLDER_STAFF echo   - Folder Staff   : %FOLDER_STAFF%
if defined FOLDER_SPV echo   - Folder SPV     : %FOLDER_SPV%
if defined FOLDER_MANAGER echo   - Folder Manager : %FOLDER_MANAGER%
echo.
set "UBAH_PATH="
set /p "UBAH_PATH=Gunakan path ini? [Enter = Ya / U = Ubah Path]: "
if /i "%UBAH_PATH%"=="U" call :CONFIGURE_MATRIX_PATHS
if not defined FOLDER_SPV if not defined FOLDER_MANAGER exit /b 1
exit /b 0

:ENSURE_MATRIX_NEED_CFG
call :CONFIGURE_MATRIX_PATHS
if not defined FOLDER_SPV if not defined FOLDER_MANAGER (
    echo [BATAL] Path Folder Sharing belum diisi.
    exit /b 1
)
exit /b 0

:CONFIGURE_MATRIX_PATHS
echo ============================================================================
echo          KONFIGURASI PATH FOLDER SHARING (MATRIX HAK AKSES)
echo ============================================================================
call :RUN_PS LIST_SHARES
echo.
echo Pilih metode input path folder sharing:
echo   [1] Masukkan Base Share Path (contoh: \\192.168.1.10\Sharing atau Z:\)
echo       (Otomatis mencari/mengarahkan subfolder Staff, SPV, Manager)
echo   [2] Masukkan Path Lengkap Satu-Persatu (Staff, SPV, Manager)
echo   [0] Batal
echo.
set "CFG_MODE="
set /p "CFG_MODE=Pilihan [1/2/0]: "
if "%CFG_MODE%"=="0" exit /b 1
if "%CFG_MODE%"=="1" goto CFG_MODE_BASE
if "%CFG_MODE%"=="2" goto CFG_MODE_MANUAL
exit /b 1

:CFG_MODE_BASE
set "IN_BASE="
set /p "IN_BASE=Masukkan Base Share Path (contoh \\Server\Sharing atau Z:\): "
if "%IN_BASE%"=="" exit /b 1
set "IN_BASE=%IN_BASE:"=%"
if "%IN_BASE%"=="" exit /b 1
set "SHARE_BASE=%IN_BASE%"
if "%IN_BASE:~-1%"=="\" set "IN_BASE=%IN_BASE:~0,-1%"
set "FOLDER_STAFF=%IN_BASE%\Staff"
set "FOLDER_SPV=%IN_BASE%\SPV"
set "FOLDER_MANAGER=%IN_BASE%\Manager"
echo.
echo Path otomatis diset ke:
echo   - Staff   : %FOLDER_STAFF%
echo   - SPV     : %FOLDER_SPV%
echo   - Manager : %FOLDER_MANAGER%
echo.
set "ADJUST_SUB="
set /p "ADJUST_SUB=Apakah nama subfolder berbeda? Tekan [U] ubah atau [Enter] lanjut: "
if /i not "%ADJUST_SUB%"=="U" goto CFG_ASK_SAVE
set "IN_STF="
set "IN_SPV="
set "IN_MGR="
set /p "IN_STF=Path Folder Staff   [%FOLDER_STAFF%]: "
set /p "IN_SPV=Path Folder SPV     [%FOLDER_SPV%]: "
set /p "IN_MGR=Path Folder Manager [%FOLDER_MANAGER%]: "
if defined IN_STF set "IN_STF=%IN_STF:"=%"
if defined IN_SPV set "IN_SPV=%IN_SPV:"=%"
if defined IN_MGR set "IN_MGR=%IN_MGR:"=%"
if defined IN_STF set "FOLDER_STAFF=%IN_STF%"
if defined IN_SPV set "FOLDER_SPV=%IN_SPV%"
if defined IN_MGR set "FOLDER_MANAGER=%IN_MGR%"
goto CFG_ASK_SAVE

:CFG_MODE_MANUAL
set "IN_STF="
set "IN_SPV="
set "IN_MGR="
set /p "IN_STF=Path Folder Staff   (boleh kosong jika tidak ada): "
set /p "IN_SPV=Path Folder SPV     (contoh \\Server\Sharing\SPV): "
set /p "IN_MGR=Path Folder Manager (contoh \\Server\Sharing\Manager): "
if defined IN_STF set "IN_STF=%IN_STF:"=%"
if defined IN_SPV set "IN_SPV=%IN_SPV:"=%"
if defined IN_MGR set "IN_MGR=%IN_MGR:"=%"
set "FOLDER_STAFF=%IN_STF%"
set "FOLDER_SPV=%IN_SPV%"
set "FOLDER_MANAGER=%IN_MGR%"

:CFG_ASK_SAVE
echo.
set "SAVE_CFG="
set /p "SAVE_CFG=Simpan path ini ke inspeksi_config.ini untuk PC berikutnya? [Y/N]: "
if /i not "%SAVE_CFG%"=="Y" exit /b 0
(
    echo SHARE_BASE=%SHARE_BASE%
    echo FOLDER_STAFF=%FOLDER_STAFF%
    echo FOLDER_SPV=%FOLDER_SPV%
    echo FOLDER_MANAGER=%FOLDER_MANAGER%
) > "%CONFIG_FILE%" 2>nul
if exist "%CONFIG_FILE%" (
    echo [OK] Konfigurasi disimpan ke: %CONFIG_FILE%
) else (
    echo [INFO] Gagal menyimpan file config ^(folder mungkin read-only^). Tetap dipakai untuk sesi ini.
)
exit /b 0

:SELECT_MATRIX_ROLE
echo.
echo Pilih Level / Jabatan User pada PC yang sedang diinspeksi:
echo   [1] Staff       (Aturan: Staff=Boleh, SPV=DITOLAK, Manager=DITOLAK)
echo   [2] SPV         (Aturan: Staff=Boleh, SPV=Boleh,   Manager=DITOLAK)
echo   [3] Manager     (Aturan: Staff=Boleh, SPV=Boleh,   Manager=Boleh)
echo   [0] Batal
set "ROLE_PIL="
set /p "ROLE_PIL=Pilih Level User [1/2/3/0]: "
if "%ROLE_PIL%"=="1" (
    set "MATRIX_ROLE=Staff"
    exit /b 0
)
if "%ROLE_PIL%"=="2" (
    set "MATRIX_ROLE=SPV"
    exit /b 0
)
if "%ROLE_PIL%"=="3" (
    set "MATRIX_ROLE=Manager"
    exit /b 0
)
exit /b 1

:PREPARE_LOG_FILE
for /f %%T in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmmss"') do set "TS_NOW=%%T"
set "LOG_FOLDER=%BAT_DIR%Laporan_Inspeksi"
if not exist "%LOG_FOLDER%" mkdir "%LOG_FOLDER%" >nul 2>&1
if exist "%LOG_FOLDER%" (
    set "INSPEKSI_LOG=%LOG_FOLDER%\Inspeksi_%COMPUTERNAME%_%TS_NOW%.txt"
) else (
    set "INSPEKSI_LOG=%USERPROFILE%\Desktop\Inspeksi_%COMPUTERNAME%_%TS_NOW%.txt"
)
echo [INFO] File laporan disiapkan: %INSPEKSI_LOG%
echo.
exit /b 0

:RUN_PS
set "PS_SECTION=%~1"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$raw = [System.IO.File]::ReadAllText($env:BAT_SELF); $tag = $env:PS_SECTION; $p1 = '^\x23PS_' + 'COMMON_START\r?$([\s\S]*?)^\x23PS_' + 'COMMON_END\r?$'; $p2 = '^\x23PS_' + $tag + '_START\r?$([\s\S]*?)^\x23PS_' + $tag + '_END\r?$'; $m1 = [regex]::Match($raw, $p1, [System.Text.RegularExpressions.RegexOptions]::Multiline); $m2 = [regex]::Match($raw, $p2, [System.Text.RegularExpressions.RegexOptions]::Multiline); if (-not $m2.Success) { Write-Host ('[ERROR] Bagian ' + $tag + ' tidak ditemukan.') -ForegroundColor Red; exit 1 }; $code = $m1.Groups[1].Value + [Environment]::NewLine + $m2.Groups[1].Value; & ([scriptblock]::Create($code))"
exit /b %errorlevel%

:END_SCRIPT
echo.
echo Terima kasih. Menutup Fitur Inspeksi Maintenance IT.
timeout /t 1 >nul
exit /b 0

:: ============================================================================
:: MODUL POWERSHELL TERSEMAT (JANGAN UBAH TAG #PS_*_START / #PS_*_END)
:: ============================================================================

#PS_COMMON_START
$ErrorActionPreference = 'SilentlyContinue'

function Out-Log {
    param(
        [string]$Text = '',
        [string]$Color = 'White'
    )
    Write-Host $Text -ForegroundColor $Color
    if ($env:INSPEKSI_LOG) {
        try {
            [System.IO.File]::AppendAllText($env:INSPEKSI_LOG, $Text + [Environment]::NewLine, [System.Text.Encoding]::UTF8)
        } catch {}
    }
}

function Out-SectionHeader {
    param([string]$Title)
    Out-Log '============================================================================' 'Cyan'
    Out-Log ("  " + $Title) 'Cyan'
    Out-Log '============================================================================' 'Cyan'
}

function Get-ChassisTypeName {
    $hn = $env:COMPUTERNAME.ToUpper()
    if ($hn -match 'LP-|-LP|LAPTOP|NOTEBOOK') { return 'Laptop' }
    try {
        $enc = Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue
        foreach ($e in $enc) {
            if ($e.ChassisTypes) {
                foreach ($ct in $e.ChassisTypes) {
                    if ($ct -in @(8,9,10,11,12,14,18,21,30,31,32)) { return 'Laptop' }
                    if ($ct -in @(3,4,5,6,7,15,16,35)) { return 'PC Desktop' }
                }
            }
        }
        $bat = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
        if (@($bat).Count -gt 0) { return 'Laptop' }
    } catch {}
    return 'PC Desktop'
}

function Get-WinRTRadios {
    $map = @{}
    try {
        Add-Type -AssemblyName System.Runtime.WindowsRuntime
        $asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
            $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
        })[0]
        $mRadios = $asTaskGeneric.MakeGenericMethod([System.Collections.Generic.IReadOnlyList[Windows.Devices.Radios.Radio]])
        [Windows.Devices.Radios.Radio,Windows.System.Devices,ContentType=WindowsRuntime] | Out-Null
        $task = $mRadios.Invoke($null, @([Windows.Devices.Radios.Radio]::GetRadiosAsync()))
        $task.Wait(4000) | Out-Null
        if ($task.IsCompleted) {
            foreach ($r in $task.Result) {
                $k = $r.Kind.ToString().ToLower()
                $map[$k] = $r.State.ToString()
            }
        }
    } catch {}
    return $map
}

function Test-IsAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $pr = New-Object Security.Principal.WindowsPrincipal($id)
        return $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $false }
}
#PS_COMMON_END

#PS_HEADER_START
$os = (Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue).Caption
$chassis = Get-ChassisTypeName
$isAdm = Test-IsAdmin
$admLabel = if ($isAdm) { 'Administrator' } else { 'Standard User (Sesuai Sesi User)' }
$ipList = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object {
    $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and $_.PrefixOrigin -ne 'WellKnown'
} | Select-Object -ExpandProperty IPAddress)
$ipText = if ($ipList.Count -gt 0) { $ipList -join ', ' } else { 'Tidak ada IP aktif' }
$agentProc = Get-Process -Name 'ITMonitorAgent' -ErrorAction SilentlyContinue
$agentTxt = if ($agentProc) { 'AKTIF (Berjalan)' } else { 'TIDAK BERJALAN' }
$nowStr = Get-Date -Format 'dd/MM/yyyy HH:mm:ss'

Out-Log ("  Waktu Audit    : " + $nowStr) 'Gray'
Out-Log ("  Perangkat / OS : " + $env:COMPUTERNAME + " (" + $chassis + ") | " + $os) 'White'
Out-Log ("  User Login     : " + $env:USERDOMAIN + "\" + $env:USERNAME + " [" + $admLabel + "]") 'White'
Out-Log ("  IP Address     : " + $ipText + " | ITMonitorAgent: " + $agentTxt) 'Gray'
#PS_HEADER_END

#PS_DNS_START
Out-SectionHeader '[1] INSPEKSI BLOKIR DNS & AKSES WEBSITE'

try { Clear-DnsClientCache -ErrorAction SilentlyContinue } catch {}

# 1. Cek DNS Server Aktif
$dnsServers = @()
Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' } | ForEach-Object {
    $cfg = Get-DnsClientServerAddress -InterfaceIndex $_.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
    if ($cfg -and $cfg.ServerAddresses) {
        $dnsServers += ($_.Name + ': ' + ($cfg.ServerAddresses -join ', '))
    }
}
if ($dnsServers.Count -gt 0) {
    Out-Log ("DNS Server Aktif : " + ($dnsServers -join ' | ')) 'Gray'
} else {
    Out-Log "DNS Server Aktif : Tidak terdeteksi adapter aktif" 'Yellow'
}

# 2. Cek Konektivitas Internet/DNS Dasar (agar tidak salah baca NXDOMAIN saat offline)
$netOnline = $false
try {
    $probeIp = [System.Net.Dns]::GetHostAddresses('one.one.one.one')
    if ($probeIp -and $probeIp.Count -gt 0) { $netOnline = $true }
} catch {
    try {
        $probeIp2 = [System.Net.Dns]::GetHostAddresses('microsoft.com')
        if ($probeIp2 -and $probeIp2.Count -gt 0) { $netOnline = $true }
    } catch {}
}
if (-not $netOnline) {
    Out-Log "[PERINGATAN] DNS publik tidak merespons (PC mungkin offline / kabel LAN lepas)." 'Yellow'
    Out-Log "             Hasil NXDOMAIN bisa disebabkan offline, bukan blokir DNS." 'Yellow'
}

# 3. Cek Kebijakan DoH (Secure DNS) & Browser URLBlocklist/URLAllowlist
$policyTargets = @(
    @{ Name = 'Chrome (HKLM)'; Path = 'HKLM:\SOFTWARE\Policies\Google\Chrome' },
    @{ Name = 'Edge   (HKLM)'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' },
    @{ Name = 'Chrome (HKCU)'; Path = 'HKCU:\Software\Policies\Google\Chrome' },
    @{ Name = 'Edge   (HKCU)'; Path = 'HKCU:\Software\Policies\Microsoft\Edge' }
)

$dohOff = $false
$blockPatterns = New-Object System.Collections.Generic.List[string]
$allowPatterns = New-Object System.Collections.Generic.List[string]

foreach ($pt in $policyTargets) {
    if (Test-Path $pt.Path) {
        $props = Get-ItemProperty -Path $pt.Path -ErrorAction SilentlyContinue
        if ($props.DnsOverHttpsMode -eq 'off') { $dohOff = $true }
        $ubPath = Join-Path $pt.Path 'URLBlocklist'
        if (Test-Path $ubPath) {
            $ubItem = Get-Item -Path $ubPath -ErrorAction SilentlyContinue
            if ($ubItem) {
                foreach ($vn in $ubItem.GetValueNames()) {
                    $val = $ubItem.GetValue($vn)
                    if ($val) { [void]$blockPatterns.Add($val.ToString().Trim().ToLower()) }
                }
            }
        }
        $uaPath = Join-Path $pt.Path 'URLAllowlist'
        if (Test-Path $uaPath) {
            $uaItem = Get-Item -Path $uaPath -ErrorAction SilentlyContinue
            if ($uaItem) {
                foreach ($vn in $uaItem.GetValueNames()) {
                    $val = $uaItem.GetValue($vn)
                    if ($val) { [void]$allowPatterns.Add($val.ToString().Trim().ToLower()) }
                }
            }
        }
    }
}

if ($dohOff) {
    Out-Log "Secure DNS (DoH) : NONAKTIF (off) -> Browser wajib patuh ke Hosts / DNS Lokal" 'Green'
} else {
    Out-Log "Secure DNS (DoH) : BELUM DIKUNCI (off) -> Browser bisa bypass file hosts jika DoH aktif" 'Yellow'
}
Out-Log ("Browser Policy   : URLBlocklist=" + $blockPatterns.Count + " aturan | URLAllowlist=" + $allowPatterns.Count + " pengecualian") 'Gray'
Out-Log ''

# 4. Muat File Hosts
$hostsPath = 'C:\Windows\System32\drivers\etc\hosts'
$hostsBlockedSet = New-Object System.Collections.Generic.HashSet[string]
if (Test-Path $hostsPath) {
    $lines = Get-Content -Path $hostsPath -ErrorAction SilentlyContinue
    foreach ($ln in $lines) {
        $t = $ln.Trim()
        if (-not $t -or $t.StartsWith('#')) { continue }
        $cleanLine = ($t -split '#')[0].Trim()
        $parts = $cleanLine -split '\s+'
        if ($parts.Count -ge 2 -and ($parts[0] -in @('0.0.0.0','127.0.0.1','127.0.1.1','::1','::'))) {
            for ($i = 1; $i -lt $parts.Count; $i++) {
                [void]$hostsBlockedSet.Add($parts[$i].Trim().ToLower())
            }
        }
    }
}

function Test-BrowserPatternMatch {
    param([string]$Domain, $Patterns)
    $d = $Domain.ToLower()
    foreach ($rawP in $Patterns) {
        $p = $rawP.ToLower().Trim()
        if (-not $p) { continue }
        if ($p -eq '*') { return $true }
        $pClean = $p -replace '^https?://',''
        $pClean = ($pClean -split '/')[0]
        if ($pClean.StartsWith('[*.]+')) {
            $base = $pClean.Substring(5)
            if ($d -eq $base -or $d.EndsWith('.' + $base)) { return $true }
        } elseif ($pClean.StartsWith('[*.]')) {
            $base = $pClean.Substring(4)
            if ($d -eq $base -or $d.EndsWith('.' + $base)) { return $true }
        } elseif ($pClean.StartsWith('*.')) {
            $base = $pClean.Substring(2)
            if ($d -eq $base -or $d.EndsWith('.' + $base)) { return $true }
        } else {
            if ($d -eq $pClean -or $d.EndsWith('.' + $pClean)) { return $true }
        }
    }
    return $false
}

function Test-SingleDomainState {
    param([string]$Domain)
    $d = $Domain.ToLower()
    $inHosts = $hostsBlockedSet.Contains($d)
    $inAllow = Test-BrowserPatternMatch -Domain $d -Patterns $allowPatterns
    $inBlock = Test-BrowserPatternMatch -Domain $d -Patterns $blockPatterns

    $resolvedIps = @()
    $dnsErr = $null
    try {
        $resolvedIps = @([System.Net.Dns]::GetHostAddresses($d) | ForEach-Object { $_.IPAddressToString })
    } catch {
        $dnsErr = if ($_.Exception.InnerException) { $_.Exception.InnerException.Message } else { $_.Exception.Message }
    }

    if ($inHosts) {
        return @{ Blocked = $true; Status = 'TERBLOKIR'; Reason = 'Hosts File Sinkhole' }
    }

    if ($resolvedIps.Count -eq 0) {
        return @{ Blocked = $true; Status = 'TERBLOKIR'; Reason = 'DNS Blocked (NXDOMAIN / Unresolved)' }
    }

    $firstIp = $resolvedIps[0]
    if ($firstIp -in @('0.0.0.0','127.0.0.1','127.0.1.1','::1','::')) {
        return @{ Blocked = $true; Status = 'TERBLOKIR'; Reason = ("DNS Sinkhole (" + $firstIp + ")") }
    }

    if ($firstIp -match '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[0-1])\.|100\.(6[4-9]|[7-9][0-9]|1[0-1][0-9]|12[0-7])\.)') {
        return @{ Blocked = $true; Status = 'TERBLOKIR'; Reason = ("DNS Redirect Block Page (" + $firstIp + ")") }
    }

    # Jika DNS resolve ke IP publik, cek Browser Policy dulu
    if ($inBlock -and (-not $inAllow)) {
        return @{ Blocked = $true; Status = 'TERBLOKIR'; Reason = ("Browser URLBlocklist Policy (DNS=" + $firstIp + ")") }
    }

    # Cek Port 443 + TLS SNI untuk mendeteksi blokir Firewall / MikroTik TLS-Host / DPI
    $targetIp = ($resolvedIps | Where-Object { $_ -notmatch ':' } | Select-Object -First 1)
    if (-not $targetIp) { $targetIp = $firstIp }
    $tlsOk = $false
    $netFailReason = ''
    try {
        $tcp = New-Object System.Net.Sockets.TcpClient
        $ar = $tcp.BeginConnect($targetIp, 443, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne(1300, $false)) {
            $tcp.EndConnect($ar)
            $ssl = New-Object System.Net.Security.SslStream($tcp.GetStream(), $false, ({$true}))
            $ssl.ReadTimeout = 1500
            $ssl.WriteTimeout = 1500
            $ssl.AuthenticateAsClient($d)
            $tlsOk = $true
            $ssl.Close()
        } else {
            $netFailReason = ("Firewall / Port 443 Timeout (" + $targetIp + ")")
        }
        $tcp.Close()
    } catch {
        $msg = if ($_.Exception.InnerException) { $_.Exception.InnerException.Message } else { $_.Exception.Message }
        $netFailReason = ("Firewall / TLS Ditolak (" + $targetIp + "): " + $msg)
    }

    if (-not $tlsOk) {
        return @{ Blocked = $true; Status = 'TERBLOKIR'; Reason = $netFailReason }
    }

    $note = if ($inAllow) { ("TERBUKA [Allowlist] (" + $targetIp + " | HTTPS OK)") } else { ("TERBUKA (" + $targetIp + " | HTTPS OK)") }
    return @{ Blocked = $false; Status = 'TERBUKA'; Reason = $note }
}

$categories = @(
    @{
        Name = '1. E-COMMERCE'
        Sites = @(
            @{ Label = 'Tokopedia'; Domains = @('tokopedia.com', 'www.tokopedia.com') },
            @{ Label = 'Shopee';    Domains = @('shopee.co.id', 'www.shopee.co.id') },
            @{ Label = 'Blibli';    Domains = @('blibli.com', 'www.blibli.com') },
            @{ Label = 'Lazada';    Domains = @('lazada.co.id', 'www.lazada.co.id') }
        )
    },
    @{
        Name = '2. MEDIA BERITA'
        Sites = @(
            @{ Label = 'Detik';     Domains = @('detik.com', 'www.detik.com') },
            @{ Label = 'Kompas';    Domains = @('kompas.com', 'www.kompas.com') }
        )
    },
    @{
        Name = '3. MEDIA SOSIAL & CHAT'
        Sites = @(
            @{ Label = 'WhatsApp';  Domains = @('web.whatsapp.com', 'whatsapp.com') },
            @{ Label = 'TikTok';    Domains = @('tiktok.com', 'www.tiktok.com') },
            @{ Label = 'Telegram';  Domains = @('web.telegram.org', 'telegram.org') },
            @{ Label = 'Instagram'; Domains = @('instagram.com', 'www.instagram.com') },
            @{ Label = 'Facebook';  Domains = @('facebook.com', 'www.facebook.com') }
        )
    },
    @{
        Name = '4. EMAIL PRIBADI (WAJIB OUTLOOK KANTOR)'
        Sites = @(
            @{ Label = 'Gmail';     Domains = @('mail.google.com', 'gmail.com') }
        )
    }
)

$totalSites = 0
$blockedSites = 0
$partialSites = 0
$openSitesList = New-Object System.Collections.Generic.List[string]

foreach ($cat in $categories) {
    Out-Log ("--- " + $cat.Name + " ---") 'Cyan'
    foreach ($site in $cat.Sites) {
        $totalSites++
        $subResults = @()
        foreach ($dom in $site.Domains) {
            $r = Test-SingleDomainState -Domain $dom
            $subResults += @{ Domain = $dom; Result = $r }
        }
        $allBlocked = (@($subResults | Where-Object { -not $_.Result.Blocked }).Count -eq 0)
        $anyBlocked = (@($subResults | Where-Object { $_.Result.Blocked }).Count -gt 0)

        if ($allBlocked) {
            $blockedSites++
            $reasonStr = $subResults[0].Result.Reason
            Out-Log ("  [TERBLOKIR] {0,-11} ({1}) -> {2}" -f $site.Label, ($site.Domains[0]), $reasonStr) 'Green'
        } elseif ($anyBlocked) {
            $partialSites++
            $openSub = ($subResults | Where-Object { -not $_.Result.Blocked } | ForEach-Object { $_.Domain }) -join ', '
            [void]$openSitesList.Add($site.Label + ' (' + $openSub + ')')
            Out-Log ("  [PARSIAL  ] {0,-11} -> Sebagian masih tembus: {1}" -f $site.Label, $openSub) 'Yellow'
        } else {
            $openDetail = $subResults[0].Result.Reason
            [void]$openSitesList.Add($site.Label + ' (' + $site.Domains[0] + ')')
            Out-Log ("  [TERBUKA  ] {0,-11} ({1}) -> {2}" -f $site.Label, ($site.Domains[0]), $openDetail) 'Red'
        }
    }
    Out-Log ''
}

Out-Log '----------------------------------------------------------------------------' 'DarkGray'
Out-Log ("RINGKASAN DNS : {0}/{1} Situs Terblokir Penuh | {2} Parsial | {3} Masih Terbuka" -f $blockedSites, $totalSites, $partialSites, ($totalSites - $blockedSites - $partialSites)) $(if ($blockedSites -eq $totalSites) { 'Green' } else { 'Yellow' })
if ($openSitesList.Count -gt 0) {
    Out-Log ("Website Tembus: " + ($openSitesList -join ', ')) 'Red'
} else {
    Out-Log "Status Akhir  : SEMUA WEBSITE TARGET TERBLOKIR RAPAT (AMAN)" 'Green'
}
#PS_DNS_END

#PS_USB_START
Out-SectionHeader '[2] INSPEKSI AKSES USB STORAGE'

# 1. Driver USBSTOR
$usbStart = $null
try {
    $usbKey = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\USBSTOR' -ErrorAction SilentlyContinue
    if ($null -ne $usbKey) { $usbStart = $usbKey.Start }
} catch {}

$usbDriverTxt = switch ($usbStart) {
    4 { 'DISABLED (Start=4) -> Driver Mass Storage Dimatikan [TERBLOKIR]' }
    3 { 'MANUAL (Start=3) -> Driver Mass Storage Aktif [TERBUKA]' }
    2 { 'AUTO (Start=2) -> Driver Mass Storage Aktif [TERBUKA]' }
    default { 'Tidak Terbaca / Tidak Diketahui' }
}
Out-Log ("Driver USBSTOR       : " + $usbDriverTxt) $(if ($usbStart -eq 4) { 'Green' } else { 'Yellow' })

# 2. WriteProtect
$wpVal = $null
try {
    $wpKey = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\StorageDevicePolicies' -ErrorAction SilentlyContinue
    if ($null -ne $wpKey) { $wpVal = $wpKey.WriteProtect }
} catch {}
$wpTxt = if ($wpVal -eq 1) { 'AKTIF (WriteProtect=1 -> Read Only)' } else { 'NONAKTIF (0 / Tidak Diset -> Bisa Tulis)' }
Out-Log ("Kernel WriteProtect  : " + $wpTxt) $(if ($wpVal -eq 1) { 'Cyan' } else { 'Gray' })

# 3. Group Policy RemovableStorageDevices (HKLM & HKCU)
$policyPaths = @(
    @{ Label = 'HKLM Policy'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\RemovableStorageDevices' },
    @{ Label = 'HKCU Policy'; Path = 'HKCU:\Software\Policies\Microsoft\Windows\RemovableStorageDevices' }
)

$denyAllOrRead = $false
$denyWriteOnly = $false
$foundPolicyNotes = New-Object System.Collections.Generic.List[string]

foreach ($pp in $policyPaths) {
    if (Test-Path $pp.Path) {
        $allKeys = @($pp.Path)
        Get-ChildItem -Path $pp.Path -Recurse -ErrorAction SilentlyContinue | ForEach-Object { $allKeys += $_.PSPath }
        foreach ($kp in $allKeys) {
            $vals = Get-ItemProperty -Path $kp -ErrorAction SilentlyContinue
            if ($vals) {
                foreach ($dn in @('Deny_All','Deny_Read','Deny_Write','Deny_Execute')) {
                    if ($vals.$dn -eq 1) {
                        if ($dn -in @('Deny_All','Deny_Read')) { $denyAllOrRead = $true }
                        if ($dn -eq 'Deny_Write') { $denyWriteOnly = $true }
                        $shortK = ($kp -split '\\')[-1]
                        [void]$foundPolicyNotes.Add(($pp.Label + ' [' + $shortK + ']: ' + $dn + '=1'))
                    }
                }
            }
        }
    }
}

if ($foundPolicyNotes.Count -gt 0) {
    Out-Log ("Group Policy USB     : AKTIF (" + $foundPolicyNotes.Count + " aturan penguncian ditemukan)") 'Green'
    $showMax = [Math]::Min(6, $foundPolicyNotes.Count)
    for ($i = 0; $i -lt $showMax; $i++) {
        Out-Log ("                       - " + $foundPolicyNotes[$i]) 'Gray'
    }
    if ($foundPolicyNotes.Count -gt 6) {
        Out-Log ("                       - ... dan " + ($foundPolicyNotes.Count - 6) + " aturan subkey lainnya") 'Gray'
    }
} else {
    Out-Log "Group Policy USB     : TIDAK ADA ATURAN BLOKIR (Deny_* tidak aktif)" 'Yellow'
}

# 4. Status ITMonitorAgent
$agentUp = [bool](Get-Process -Name 'ITMonitorAgent' -ErrorAction SilentlyContinue)
Out-Log ("ITMonitorAgent       : " + $(if ($agentUp) { 'AKTIF (Real-time USB Shield Siaga)' } else { 'TIDAK BERJALAN' })) $(if ($agentUp) { 'Green' } else { 'Gray' })

# 5. Cek Flashdisk / USB Disk & HP MTP yang Sedang Tercolok
$remDrives = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=2' -ErrorAction SilentlyContinue)
$usbDisks = @(Get-Disk -ErrorAction SilentlyContinue | Where-Object { $_.BusType -eq 'USB' })
if ($remDrives.Count -gt 0 -or $usbDisks.Count -gt 0) {
    Out-Log "Media USB Terdeteksi :" 'Cyan'
    foreach ($rd in $remDrives) {
        $root = $rd.DeviceID + '\'
        $accessState = 'TIDAK DIKETAHUI'
        $accColor = 'Yellow'
        try {
            $null = [System.IO.Directory]::GetFileSystemEntries($root)
            $accessState = 'BISA DIBUKA / DIBACA (TERBUKA)'
            $accColor = 'Yellow'
        } catch [System.UnauthorizedAccessException] {
            $accessState = 'DITOLAK (Access is Denied - Terblokir)'
            $accColor = 'Green'
        } catch {
            $accessState = ("Gagal Baca: " + $_.Exception.Message)
            $accColor = 'Gray'
        }
        Out-Log ("  - Drive " + $rd.DeviceID + " [" + $rd.VolumeName + "] -> " + $accessState) $accColor
    }
    foreach ($ud in $usbDisks) {
        Out-Log ("  - Physical Disk #" + $ud.Number + ": " + $ud.FriendlyName + " (" + [math]::Round($ud.Size/1GB, 1) + " GB) | Status: " + $ud.OperationalStatus) 'Gray'
    }
} else {
    Out-Log "Media USB Tercolok   : Tidak ada Flashdisk / USB HDD tercolok saat ini" 'Gray'
}

$wpd = @(Get-PnpDevice -Class WPD -Status OK -ErrorAction SilentlyContinue)
if ($wpd.Count -gt 0) {
    foreach ($w in $wpd) {
        Out-Log ("Perangkat HP/MTP     : Terdeteksi -> " + $w.FriendlyName) 'Yellow'
    }
} else {
    Out-Log "Perangkat HP/MTP     : Tidak ada Smartphone/MTP tercolok" 'Gray'
}

Out-Log '----------------------------------------------------------------------------' 'DarkGray'
if ($usbStart -eq 4 -and $denyAllOrRead) {
    Out-Log "Status Akhir USB     : TERBLOKIR PENUH (USBSTOR=4 + Policy Deny Aktif)" 'Green'
} elseif ($usbStart -eq 4 -or $denyAllOrRead) {
    Out-Log "Status Akhir USB     : TERBLOKIR (Salah satu lapis blokir utama aktif)" 'Green'
} elseif ($wpVal -eq 1 -or $denyWriteOnly) {
    Out-Log "Status Akhir USB     : READ-ONLY (Hanya bisa baca, dilarang copy keluar)" 'Cyan'
} else {
    Out-Log "Status Akhir USB     : TERBUKA / DIIZINKAN (Flashdisk dapat diakses normal)" 'Yellow'
}
#PS_USB_END

#PS_WIRELESS_START
Out-SectionHeader '[3] INSPEKSI AKSES WI-FI DAN BLUETOOTH'

$chassis = Get-ChassisTypeName
$radios = Get-WinRTRadios
Out-Log ("Tipe Perangkat       : " + $chassis) 'White'
Out-Log ''

# === BAGIAN A: WI-FI ===
Out-Log '--- [3A] STATUS WI-FI ---' 'Cyan'
$wifiAdapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object {
    $_.Status -ne 'Not Present' -and
    (-not $_.Virtual) -and
    ($_.PhysicalMediaType -match '802\.11' -or $_.InterfaceDescription -match 'Wi-Fi|WiFi|Wireless|802\.11' -or $_.Name -match 'Wi-Fi|WiFi')
})
$wlanSvc = Get-Service -Name 'WlanSvc' -ErrorAction SilentlyContinue
$wifiRadio = if ($radios.ContainsKey('wifi')) { $radios['wifi'] } else { 'Tidak Terdeteksi' }

if ($wifiAdapters.Count -eq 0 -and $wifiRadio -eq 'Tidak Terdeteksi') {
    Out-Log "Hardware Wi-Fi       : TIDAK ADA ADAPTER WI-FI TERPASANG" 'Green'
} else {
    foreach ($wa in $wifiAdapters) {
        Out-Log ("Adapter Wi-Fi        : " + $wa.Name + " (" + $wa.InterfaceDescription + ") -> Status: " + $wa.Status) $(if ($wa.Status -eq 'Disabled') { 'Green' } else { 'Yellow' })
    }
    Out-Log ("Radio Software Wi-Fi : " + $wifiRadio) $(if ($wifiRadio -eq 'Off' -or $wifiRadio -eq 'Disabled') { 'Green' } else { 'Yellow' })
    if ($wlanSvc) {
        Out-Log ("Service WlanSvc      : " + $wlanSvc.Status + " (StartType: " + $wlanSvc.StartType + ")") 'Gray'
    }
    $netshOut = (& netsh wlan show interfaces 2>$null) -join "`n"
    if ($netshOut -match '(?m)^\s*SSID\s*:\s*(.+)$') {
        $ssid = $matches[1].Trim()
        Out-Log ("Koneksi Wi-Fi Aktif  : TERHUBUNG ke SSID '" + $ssid + "'") 'Yellow'
    } elseif ($netshOut -match 'Software\s*Off') {
        Out-Log "Koneksi Wi-Fi Aktif  : Radio Software Mati (OFF)" 'Green'
    } elseif ($netshOut -match 'disconnected|terputus') {
        Out-Log "Koneksi Wi-Fi Aktif  : Aktif namun tidak terhubung ke SSID" 'Gray'
    }
}

$wifiActive = ($wifiRadio -eq 'On') -or (@($wifiAdapters | Where-Object { $_.Status -eq 'Up' }).Count -gt 0)
if ($chassis -eq 'PC Desktop') {
    if ($wifiActive) {
        Out-Log "Evaluasi Wi-Fi       : PELANGGARAN - Wi-Fi AKTIF pada PC Desktop (Wajib Kabel LAN)" 'Red'
    } else {
        Out-Log "Evaluasi Wi-Fi       : AMAN / SESUAI (Wi-Fi Nonaktif / Tidak Ada pada PC Desktop)" 'Green'
    }
} else {
    if ($wifiActive) {
        Out-Log "Evaluasi Wi-Fi       : AKTIF (Laptop memiliki akses Wi-Fi ON)" 'Cyan'
    } else {
        Out-Log "Evaluasi Wi-Fi       : NONAKTIF / TERBLOKIR (Wi-Fi OFF)" 'Green'
    }
}

Out-Log ''
# === BAGIAN B: BLUETOOTH ===
Out-Log '--- [3B] STATUS BLUETOOTH ---' 'Cyan'
$btRadio = if ($radios.ContainsKey('bluetooth')) { $radios['bluetooth'] } else { 'Tidak Terdeteksi' }
$btSvc = Get-Service -Name 'bthserv' -ErrorAction SilentlyContinue
$btAvSvc = Get-Service -Name 'BthAvctpSvc' -ErrorAction SilentlyContinue
$btPolicy = $null
try {
    $btKey = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Bluetooth' -ErrorAction SilentlyContinue
    if ($null -ne $btKey) { $btPolicy = $btKey.AllowBluetooth }
} catch {}

$btHw = @(Get-PnpDevice -Class Bluetooth -ErrorAction SilentlyContinue | Where-Object {
    $_.FriendlyName -notmatch 'Enumerator|Protocol|RFCOMM|Service|Avrcp'
})

Out-Log ("Radio Bluetooth      : " + $btRadio) $(if ($btRadio -eq 'Off' -or $btRadio -eq 'Disabled' -or $btRadio -eq 'Tidak Terdeteksi') { 'Green' } else { 'Yellow' })
Out-Log ("Policy AllowBluetooth: " + $(if ($btPolicy -eq 0) { '0 (DIBLOKIR OLEH KEBIJAKAN IT)' } elseif ($null -eq $btPolicy) { 'Tidak Diset (Default Izinkan)' } else { $btPolicy })) $(if ($btPolicy -eq 0) { 'Green' } else { 'Gray' })
if ($btSvc) {
    Out-Log ("Service bthserv      : " + $btSvc.Status + " (StartType: " + $btSvc.StartType + ")") $(if ($btSvc.StartType -eq 'Disabled' -or $btSvc.Status -eq 'Stopped') { 'Green' } else { 'Gray' })
}
if ($btAvSvc) {
    Out-Log ("Service BthAvctpSvc  : " + $btAvSvc.Status + " (StartType: " + $btAvSvc.StartType + ")") 'Gray'
}
if ($btHw.Count -gt 0) {
    foreach ($bh in $btHw) {
        Out-Log ("Perangkat BT         : " + $bh.FriendlyName + " -> Status: " + $bh.Status) 'Gray'
    }
} else {
    Out-Log "Perangkat BT         : Tidak ada hardware Bluetooth terdeteksi" 'Gray'
}

if ($btHw.Count -eq 0 -and $btRadio -eq 'Tidak Terdeteksi') {
    Out-Log "Evaluasi Bluetooth   : AMAN (Tidak ada hardware Bluetooth di perangkat)" 'Green'
} elseif ($btRadio -eq 'On' -and $btPolicy -ne 0) {
    Out-Log "Evaluasi Bluetooth   : AKTIF / TERBUKA (User dapat memakai Bluetooth)" 'Yellow'
} else {
    Out-Log "Evaluasi Bluetooth   : TERBLOKIR / NONAKTIF (Sesuai Kebijakan Penguncian)" 'Green'
}
#PS_WIRELESS_END

#PS_STORE_START
Out-SectionHeader '[4] INSPEKSI AKSES MICROSOFT STORE (WAJIB TERBLOKIR)'

$osInfo = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
$osCaption = if ($osInfo) { $osInfo.Caption } else { 'Windows' }
$editionId = (Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue).EditionID
$isHomeEdition = ($osCaption -match 'Home' -or $editionId -match 'Core')

Out-Log ("Edisi Windows        : " + $osCaption + " (" + $editionId + ")") 'White'

$storePaths = @(
    @{ Label = 'HKLM Policy'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore' },
    @{ Label = 'HKCU Policy'; Path = 'HKCU:\Software\Policies\Microsoft\WindowsStore' }
)

$policyLocked = $false
foreach ($sp in $storePaths) {
    $rw = $null; $ds = $null; $rp = $null
    if (Test-Path $sp.Path) {
        $p = Get-ItemProperty -Path $sp.Path -ErrorAction SilentlyContinue
        $rw = $p.RemoveWindowsStore
        $ds = $p.DisableStoreApps
        $rp = $p.RequirePrivateStoreOnly
    }
    if ($rw -eq 1 -or $ds -eq 1) { $policyLocked = $true }
    Out-Log ("{0,-20} : RemoveWindowsStore={1} | DisableStoreApps={2} | PrivateOnly={3}" -f $sp.Label, $(if ($null -eq $rw){'-'}else{$rw}), $(if ($null -eq $ds){'-'}else{$ds}), $(if ($null -eq $rp){'-'}else{$rp})) $(if ($rw -eq 1 -or $ds -eq 1) { 'Green' } else { 'Yellow' })
}

$storeAppx = @(Get-AppxPackage -Name '*Microsoft.WindowsStore*' -ErrorAction SilentlyContinue)
$appxInstalled = ($storeAppx.Count -gt 0)
if ($appxInstalled) {
    Out-Log ("Paket AppX Store     : TERPASANG (Versi: " + $storeAppx[0].Version + " | Status: " + $storeAppx[0].Status + ")") 'Gray'
} else {
    Out-Log "Paket AppX Store     : TIDAK TERPASANG / SUDAH DIHAPUS" 'Green'
}

$instSvc = Get-Service -Name 'InstallService' -ErrorAction SilentlyContinue
if ($instSvc) {
    Out-Log ("Service InstallSvc   : " + $instSvc.Status + " (StartType: " + $instSvc.StartType + ")") 'Gray'
}

$storeRunning = [bool](Get-Process -Name 'WinStore.App' -ErrorAction SilentlyContinue)
if ($storeRunning) {
    Out-Log "Proses Berjalan      : WinStore.App.exe SEDANG AKTIF BERJALAN!" 'Red'
} else {
    Out-Log "Proses Berjalan      : Tidak ada proses WinStore.App yang berjalan" 'Gray'
}

Out-Log '----------------------------------------------------------------------------' 'DarkGray'
if ($storeRunning) {
    Out-Log "Status Akhir Store   : PELANGGARAN! Microsoft Store sedang terbuka di PC user!" 'Red'
} elseif (-not $appxInstalled) {
    Out-Log "Status Akhir Store   : AMAN (TERBLOKIR TOTAL - Aplikasi Microsoft Store dihapus)" 'Green'
} elseif ($policyLocked -and (-not $isHomeEdition)) {
    Out-Log "Status Akhir Store   : AMAN (TERBLOKIR - Policy RemoveWindowsStore/DisableStoreApps aktif)" 'Green'
} elseif ($policyLocked -and $isHomeEdition) {
    Out-Log "Status Akhir Store   : PERINGATAN! Policy aktif, namun PC memakai Windows HOME" 'Yellow'
    Out-Log "                       (Windows Home sering mengabaikan Registry Policy WindowsStore." 'Yellow'
    Out-Log "                        Gunakan opsi [T] di bawah untuk memastikan Store benar-benar diblokir!)" 'Yellow'
} else {
    Out-Log "Status Akhir Store   : PELANGGARAN! Microsoft Store BELUM DIBLOKIR (User bisa membuka Store!)" 'Red'
}
#PS_STORE_END

#PS_STORE_TEST_START
Out-Log ''
Out-Log '[UJI BUKA MICROSOFT STORE] Mencoba memanggil ms-windows-store: ...' 'Cyan'
$beforeProc = Get-Process -Name 'WinStore.App' -ErrorAction SilentlyContinue
if ($beforeProc) {
    Out-Log '[INFO] WinStore.App sudah terbuka sebelumnya! Menutup proses lama dulu tidak dilakukan otomatis.' 'Yellow'
}
try {
    Start-Process 'ms-windows-store:' -ErrorAction Stop
    Start-Sleep -Seconds 3
    $afterProc = Get-Process -Name 'WinStore.App' -ErrorAction SilentlyContinue
    if ($afterProc) {
        Out-Log '[HASIL UJI: PELANGGARAN] Aplikasi Microsoft Store BERHASIL TERBUKA (WinStore.App berjalan)!' 'Red'
        Out-Log '                         Perangkat ini BELUM memblokir Microsoft Store secara efektif.' 'Red'
    } else {
        Out-Log '[HASIL UJI: AMAN / TERBLOKIR] Microsoft Store gagal terbuka / ditolak oleh sistem.' 'Green'
    }
} catch {
    Out-Log ("[HASIL UJI: AMAN / TERBLOKIR] Sistem menolak pembukaan Store: " + $_.Exception.Message) 'Green'
}
#PS_STORE_TEST_END

#PS_LIST_SHARES_START
Out-Log ("User Login Aktif     : " + $env:USERDOMAIN + "\" + $env:USERNAME) 'Cyan'
$mapped = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=4' -ErrorAction SilentlyContinue)
if ($mapped.Count -gt 0) {
    Out-Log 'Drive Network Mapped :' 'White'
    foreach ($m in $mapped) {
        Out-Log ("  " + $m.DeviceID + " -> " + $m.ProviderName) 'Gray'
    }
} else {
    Out-Log 'Drive Network Mapped : Tidak ada drive mapping (net use) aktif' 'Gray'
}
#PS_LIST_SHARES_END

#PS_MATRIX_START
Out-SectionHeader '[5] INSPEKSI AKSES MATRIX - FOLDER SHARING (STAFF / SPV / MANAGER)'

$role = $env:MATRIX_ROLE
if (-not $role) { $role = 'Staff' }

Out-Log ("User Windows Aktif   : " + $env:USERDOMAIN + "\" + $env:USERNAME) 'White'
Out-Log ("Level Matriks Uji    : " + $role.ToUpper()) 'Cyan'

# Tampilkan koneksi SMB aktif agar teknisi tahu jika ada credential lama yang tersimpan
$smbConns = @(Get-SmbConnection -ErrorAction SilentlyContinue)
if ($smbConns.Count -gt 0) {
    Out-Log 'Koneksi SMB Aktif    :' 'Gray'
    foreach ($sc in $smbConns) {
        Out-Log ("  \\" + $sc.ServerName + "\" + $sc.ShareName + " (Credential: " + $sc.UserName + ")") 'Gray'
    }
} else {
    $netUseLines = @(& net use 2>$null | Where-Object { $_ -match '\\\\' })
    if ($netUseLines.Count -gt 0) {
        Out-Log 'Koneksi Net Use      :' 'Gray'
        foreach ($nl in $netUseLines) { Out-Log ("  " + $nl.Trim()) 'Gray' }
    }
}
Out-Log ''

function Test-FolderAccessReal {
    param([string]$FolderPath)
    if (-not $FolderPath) {
        return @{ State = 'SKIP'; Detail = 'Path tidak dikonfigurasi' }
    }

    # Jika UNC path (\\server\share\...), cek port 445 dengan timeout cepat 1500ms dulu agar tidak hang
    if ($FolderPath -match '^\\\\([^\\]+)\\') {
        $srv = $matches[1]
        try {
            $tcp = New-Object System.Net.Sockets.TcpClient
            $ar = $tcp.BeginConnect($srv, 445, $null, $null)
            if (-not $ar.AsyncWaitHandle.WaitOne(1500, $false)) {
                $tcp.Close()
                return @{ State = 'NET_ERROR'; Detail = ("Server '" + $srv + "' tidak merespons Port 445 SMB (Timeout / Offline)") }
            }
            $tcp.EndConnect($ar)
            $tcp.Close()
        } catch {
            return @{ State = 'NET_ERROR'; Detail = ("Gagal menghubungi server '" + $srv + "': " + $_.Exception.Message) }
        }
    }

    try {
        $entries = [System.IO.Directory]::GetFileSystemEntries($FolderPath)
        return @{ State = 'ALLOW'; Detail = ("BISA DIAKSES (" + @($entries).Count + " item terbaca)") }
    } catch [System.UnauthorizedAccessException] {
        return @{ State = 'DENIED'; Detail = 'DITOLAK (Access is Denied - Terkunci)' }
    } catch [System.IO.DirectoryNotFoundException] {
        return @{ State = 'NET_ERROR'; Detail = 'Path / Folder tidak ditemukan di server (Cek nama folder!)' }
    } catch [System.IO.IOException] {
        $hres = $_.Exception.HResult
        $msg = $_.Exception.Message
        if ($msg -match 'Access is denied|ditolak|unauthorized|privilege' -or $hres -eq -2147024891) {
            return @{ State = 'DENIED'; Detail = 'DITOLAK (Access is Denied - Terkunci)' }
        }
        return @{ State = 'NET_ERROR'; Detail = ("Error I/O / Jaringan: " + $msg) }
    } catch {
        $msg = $_.Exception.Message
        if ($msg -match 'Access is denied|ditolak|unauthorized') {
            return @{ State = 'DENIED'; Detail = 'DITOLAK (Access is Denied - Terkunci)' }
        }
        return @{ State = 'NET_ERROR'; Detail = ("Error: " + $msg) }
    }
}

# Matriks Aturan:
# Staff   -> Staff:ALLOW,  SPV:DENIED, Manager:DENIED
# SPV     -> Staff:ALLOW,  SPV:ALLOW,  Manager:DENIED
# Manager -> Staff:ALLOW,  SPV:ALLOW,  Manager:ALLOW
$rules = switch ($role) {
    'Staff'   { @{ Staff = 'ALLOW'; SPV = 'DENIED'; Manager = 'DENIED' } }
    'SPV'     { @{ Staff = 'ALLOW'; SPV = 'ALLOW';  Manager = 'DENIED' } }
    'Manager' { @{ Staff = 'ALLOW'; SPV = 'ALLOW';  Manager = 'ALLOW'  } }
    default   { @{ Staff = 'ALLOW'; SPV = 'DENIED'; Manager = 'DENIED' } }
}

$targets = @(
    @{ Key = 'Staff';   Label = 'Folder Staff';   Path = $env:FOLDER_STAFF },
    @{ Key = 'SPV';     Label = 'Folder SPV';     Path = $env:FOLDER_SPV },
    @{ Key = 'Manager'; Label = 'Folder Manager'; Path = $env:FOLDER_MANAGER }
)

$matrixViolation = $false
$matrixUnverified = $false
$testedCount = 0

foreach ($t in $targets) {
    $expected = $rules[$t.Key]
    if (-not $t.Path) {
        Out-Log ("  [SKIP    ] {0,-15} -> Path tidak diisi" -f $t.Label) 'Gray'
        if ($expected -eq 'DENIED') { $matrixUnverified = $true }
        continue
    }

    $testedCount++
    $res = Test-FolderAccessReal -FolderPath $t.Path
    Out-Log ("  Target: {0} ({1})" -f $t.Label, $t.Path) 'Gray'

    if ($res.State -eq 'NET_ERROR') {
        $matrixUnverified = $true
        Out-Log ("    -> [ERROR KONEKSI ] {0} (Wajib cek path/jaringan, JANGAN dianggap terblokir!)" -f $res.Detail) 'Yellow'
    } elseif ($res.State -eq $expected) {
        $expTxt = if ($expected -eq 'DENIED') { 'Wajib Ditolak -> SESUAI MATRIX' } else { 'Boleh Diakses -> SESUAI MATRIX' }
        Out-Log ("    -> [AMAN / SESUAI  ] {0} ({1})" -f $res.Detail, $expTxt) 'Green'
    } else {
        if ($expected -eq 'DENIED' -and $res.State -eq 'ALLOW') {
            $matrixViolation = $true
            Out-Log ("    -> [PELANGGARAN!   ] {0} (Seharusnya {1} TIDAK BOLEH akses {2}!)" -f $res.Detail, $role, $t.Label) 'Red'
        } else {
            $matrixViolation = $true
            Out-Log ("    -> [TIDAK SESUAI  ] {0} (Seharusnya {1} BOLEH akses {2})" -f $res.Detail, $role, $t.Label) 'Yellow'
        }
    }
}

Out-Log '----------------------------------------------------------------------------' 'DarkGray'
if ($testedCount -eq 0) {
    Out-Log "Status Akhir Matrix  : BELUM DIUJI (Tidak ada path folder sharing yang terisi)" 'Yellow'
} elseif ($matrixViolation) {
    Out-Log ("Status Akhir Matrix  : MELANGGAR MATRIX! Perbaiki permission NTFS/Share untuk level " + $role + ".") 'Red'
} elseif ($matrixUnverified) {
    Out-Log "Status Akhir Matrix  : TIDAK LENGKAP / ERROR KONEKSI (Cek path folder atau koneksi File Server!)" 'Yellow'
} else {
    Out-Log ("Status Akhir Matrix  : MEMENUHI MATRIX (PASSED) untuk level " + $role + ".") 'Green'
}
#PS_MATRIX_END
