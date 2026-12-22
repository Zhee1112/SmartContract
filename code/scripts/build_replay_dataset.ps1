<#
.SYNOPSIS
  MEMBANGUN DATASET REPLAY dari log yang sudah ada (bukan angka ketikan).

.DESCRIPTION
  Membaca:
   - code/logs/replay_blok_NN.log      (kop: blok, ts, chainid, korban, keccak, tx)
   - code/logs/replay_blok_NN_sel.txt  (32 sel: insiden | tier | status | gas)
   - code/logs/replay_sel_lokal.txt    (baseline run lokal tanpa fork)
  lalu menulis:
   - code/data/replay_dataset.csv      (32 baris: 8 insiden x 4 tier + pembanding lokal)
   - code/data/replay_runs.csv         (8 baris run fork + metadata korban)
   - code/data/checksums.sha256        (SHA-256 log/sel sebagai integritas data)

  Jalankan (setelah scripts\replay_blok_insiden.ps1):
      powershell -ExecutionPolicy Bypass -File scripts\build_replay_dataset.ps1
#>
$ErrorActionPreference = 'Stop'
$code = Split-Path $PSScriptRoot -Parent
$logs = Join-Path $code 'logs'
$data = Join-Path $code 'data'
New-Item -ItemType Directory -Force -Path $data | Out-Null

# ------------------------------------------------------------------ helpers
function Line1([string]$text, [string]$pattern) {
    foreach ($l in ($text -split "`r?`n")) { if ($l -match $pattern) { return $Matches[1].Trim() } }
    return $null
}

# Parse isi *_sel.txt menjadi hashtable key="insiden|tier" -> @{status;gas}
function Parse-Sel([string[]]$isi) {
    $h = @{}
    foreach ($l in $isi) {
        $p = ($l -split '\s\|\s')
        if ($p.Count -lt 3) { continue }
        $gas = 0; $st = $p[2]
        if ($st -match '^(.*?)\s+(\d+)$') { $st = $Matches[1]; $gas = [int]$Matches[2] }
        $h[($p[0] + '|' + $p[1])] = @{ status = $st; gas = $gas }
    }
    return $h
}

# Verdict IDENTIK dihitung dari perbandingan langsung sel run vs baseline lokal
# (konsol runner menuliskannya, tetapi TIDAK masuk ke log - jadi jangan
# mengandalkan teks log untuk kolom ini).
function Test-SelIdentikLokal([string[]]$selIsi, [hashtable]$baseline) {
    if ($baseline.Count -eq 0) { return 'n/a' }
    $h = Parse-Sel $selIsi
    foreach ($k in $baseline.Keys) {
        if (-not $h.ContainsKey($k)) { return 'tidak' }
        if ($h[$k].gas -ne $baseline[$k].gas -or $h[$k].status -ne $baseline[$k].status) { return 'tidak' }
    }
    return 'ya'
}

# --------------------------------------------------- 1) baca 8 log + sel
$selLokal = @{}
$localFile = Join-Path $logs 'replay_sel_lokal.txt'
if (Test-Path $localFile) {
    $selLokal = Parse-Sel (Get-Content $localFile -Encoding UTF8)
}
if ($selLokal.Count -ne 32) { throw ("baseline lokal = " + $selLokal.Count + " sel (diharapkan 32)") }

# Catatan: tiap *_sel.txt berisi matriks PENUH 32 sel (8 insiden x 4 tier) -
# suite selalu menjalankan 8 insiden, fork hanya mengubah konteks blok.
# Karena itu dataset = 32 baris dari run referensi (01), dan ke-8 file sel
# WAJIB identik baris-per-baris (diverifikasi di bawah) sebelum dipakai.
$rows = @()
$runs = @()
$selReferensi = $null
for ($n = 1; $n -le 8; $n++) {
    $nn = '{0:d2}' -f $n
    $log = Join-Path $logs ("replay_blok_" + $nn + ".log")
    $sel = Join-Path $logs ("replay_blok_" + $nn + "_sel.txt")
    if (-not (Test-Path $log)) { throw "log tidak ada: $log" }
    if (-not (Test-Path $sel)) { throw "sel tidak ada: $sel" }
    $txt = Get-Content $log -Raw -Encoding UTF8
    $selIsi = Get-Content $sel -Encoding UTF8

    if ($null -eq $selReferensi) { $selReferensi = $selIsi }
    elseif ((($selIsi -join "`n") -ne ($selReferensi -join "`n"))) {
        throw ("sel " + $nn + " BERBEDA dengan sel referensi - run tidak identik, hentikan")
    }

    $baris  = ($txt -split "`r?`n") | Where-Object { $_ -match '^REPLAY \d' } | Select-Object -First 1
    if ($baris -notmatch '^REPLAY (\d+) (.+?) \| blok (\d+) \| (.+?) \| chainid (\d+)$') { throw "kop tidak terbaca: $baris" }
    $no      = [int]$Matches[1]; $nama = $Matches[2].Trim(); $blok = $Matches[3]
    $rantai  = $Matches[4].Trim(); $chainid = $Matches[5]
    $ts      = Line1 $txt 'timestamp blok\s*:\s*(\d+)'
    $korban  = Line1 $txt 'alamat\s*:\s*(0x[0-9a-fA-F]+)'
    $kode    = Line1 $txt 'kode\s*:\s*(\d+) byte'
    $keccak  = Line1 $txt 'keccak\s*:\s*(0x[0-9a-fA-F]+)'
    $tx      = Line1 $txt 'tx\s*:\s*(0x[0-9a-fA-F]+)'
    $lulus   = [bool]($txt -match '14 passed')
    $identik = Test-SelIdentikLokal $selIsi $selLokal

    $runs += [pscustomobject]@{
        no = $nn; insiden = $nama; rantai = $rantai; blok = $blok
        timestamp_utc = $ts; chainid = $chainid; forge = $(if ($lulus) { '14/14' } else { 'GAGAL' })
        sel_identik_lokal = $identik
        sel_identik_8_run = 'ya'
        korban = $korban; keccak_kode = $keccak; tx_hash = $tx; kode_byte = $kode
        log = ("logs/replay_blok_" + $nn + ".log")
    }
}

# 32 baris dataset dari sel referensi + metadata lokal
foreach ($l in $selReferensi) {
    $p = ($l -split '\s\|\s')
    if ($p.Count -lt 3) { continue }
    $gas = 0; $st = $p[2]
    if ($st -match '^(.*?)\s+(\d+)$') { $st = $Matches[1]; $gas = [int]$Matches[2] }
    $noIns = $p[0].Substring(0, 2)
    $meta  = $runs | Where-Object { $_.no -eq $noIns } | Select-Object -First 1
    if (-not $meta) { throw ("metadata run untuk insiden " + $noIns + " tidak ada") }
    $key = $p[0] + '|' + $p[1]
    $lok = $selLokal[$key]
    $rows += [pscustomobject]@{
        no_insiden     = $noIns
        insiden        = $p[0]
        rantai         = $meta.rantai
        blok           = $meta.blok
        timestamp_utc  = $meta.timestamp_utc
        chainid        = $meta.chainid
        tx_hash        = $meta.tx_hash
        korban         = $meta.korban
        kode_byte      = $meta.kode_byte
        keccak_kode    = $meta.keccak_kode
        tier           = $p[1]
        status_fork    = $st
        gas_fork       = $gas
        status_lokal   = $(if ($lok) { $lok.status } else { '' })
        gas_lokal      = $(if ($lok) { $lok.gas } else { '' })
        identik        = $(if ($lok -and $lok.gas -eq $gas -and $lok.status -eq $st) { 'ya' } elseif ($lok) { 'TIDAK' } else { '' })
    }
}

if ($rows.Count -ne 32)  { throw ("baris dataset = " + $rows.Count + " (diharapkan 32)") }
if ($runs.Count -ne 8)   { throw ("baris run = " + $runs.Count + " (diharapkan 8)") }
if (($rows | Where-Object { $_.identik -ne 'ya' }).Count -gt 0) { throw 'ada sel yang TIDAK identik dengan baseline lokal' }
if (($runs | Where-Object { $_.sel_identik_lokal -ne 'ya' }).Count -gt 0) { throw 'ada run yang sel-nya TIDAK identik dengan baseline lokal' }

# ------------------------------------------------------------------ tulis CSV
$enc = New-Object System.Text.UTF8Encoding($true)   # BOM supaya Excel membaca benar
$rows  | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $data 'replay_dataset.csv')
$runs  | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $data 'replay_runs.csv')

# Export-Csv menulis BOM + CRLF; ReadAllText membuang BOM, jadi tulis ulang
# dengan BOM dikembalikan + baris LF saja — byte CSV identik di semua mesin
# (lihat .gitattributes: code/data/** text eol=lf) sehingga checksum cocok
# saat diverifikasi dengan shasum/sha256sum di OS lain, dan Excel tetap benar.
$utf8Bom = New-Object System.Text.UTF8Encoding($true)
foreach ($csv in @((Join-Path $data 'replay_dataset.csv'), (Join-Path $data 'replay_runs.csv'))) {
    $isi = [IO.File]::ReadAllText($csv)
    [IO.File]::WriteAllText($csv, ($isi -replace "`r`n", "`n"), $utf8Bom)
}

# ------------------------------------------------------------------ checksum
$berkas = @()
for ($n = 1; $n -le 8; $n++) {
    $nn = '{0:d2}' -f $n
    $berkas += (Join-Path $logs ("replay_blok_" + $nn + ".log"))
    $berkas += (Join-Path $logs ("replay_blok_" + $nn + "_sel.txt"))
}
$berkas += $localFile
$berkas += (Join-Path $data 'replay_dataset.csv')
$berkas += (Join-Path $data 'replay_runs.csv')
$sum = foreach ($f in $berkas) {
    $h = (Get-FileHash -Algorithm SHA256 $f).Hash.ToLower()
    $rel = $f.Replace($code + [IO.Path]::DirectorySeparatorChar, '').Replace('\', '/')
    "$h  $rel"
}
# Tulis checksums.sha256 dengan baris LF (bukan CRLF) — format "hash  path"
# harus persis agar `shasum -a 256 -c` / `sha256sum -c` bisa memakannya
# di Git Bash, WSL, maupun Linux.
[IO.File]::WriteAllText((Join-Path $data 'checksums.sha256'), (($sum -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))

Write-Host ('replay_dataset.csv : ' + $rows.Count + ' baris (8 insiden x 4 tier)')
Write-Host ('replay_runs.csv    : ' + $runs.Count + ' baris run')
Write-Host ('checksums.sha256   : ' + $sum.Count + ' berkas')
Write-Host ('sel identik lokal  : ' + (($rows | Where-Object { $_.identik -eq 'ya' }).Count) + '/32')
