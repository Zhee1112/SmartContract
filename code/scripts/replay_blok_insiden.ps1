<#
.SYNOPSIS
  REPLAY INSIDEN DI BLOK INSIDEN — menjalankan IncidentReplayTest (14 tes)
  pada blok tempat insiden nyata terjadi, memakai RPC archive publik (gratis).

.DESCRIPTION
  Per insiden, script ini:
   1. verifikasi TIMESTAMP blok on-chain (cast block) terhadap waktu insiden;
   2. verifikasi chainid RPC;
   3. verifikasi PROVENANCE korban — cast code <alamat korban> --block <blok>
      harus mengembalikan bytecode (bukan 0x);
   4. menjalankan forge test --match-contract IncidentReplayTest
      --fork-url <RPC archive> --fork-block-number <blok insiden> -vv,
      dengan env REPLAY_INSIDEN/REPLAY_BLOK/REPLAY_CHAINID yang DI-ASSERT oleh
      test_Matrix_8Insiden_x_4Tier (bukti fork benar-benar di blok & rantai
      insiden yang diklaim), PLUS REPLAY_KORBAN/REPLAY_KORBAN_KODE - bytecode
      korban ASLI harus ada dan hash-nya cocok di dalam tes (bukti state
      rantai nyata terbaca; kop provenance ikut ditulis ke log);
   5. mengekstrak 32 sel gas (8 insiden x 4 tier) dan membandingkannya dengan
      run LOKAL (tanpa fork) — harus IDENTIK.

  Blok insiden (terverifikasi on-chain; tx = tx serangan yang dikutip laporan):
    01 The DAO       ETH blok    1.718.497  2016-06-17 03:34:48 UTC
    02 Cream Finance ETH blok   13.499.798  2021-10-27 13:54:10 UTC
    03 Grim Finance  FTM blok   25.345.003  2021-12-18 17:39:15 UTC
    04 Akropolis     ETH blok   11.242.695  2020-11-12 12:04:02 UTC
    05 Sentiment     ARB blok   77.026.913  2023-04-04 17:50:29 UTC
    06 Lendf.me      ETH blok    9.899.738  2020-04-19 00:58:55 UTC
    07 Orbit Bridge  ETH blok   18.907.961  2023-12-31 20:52:47 UTC
    08 Curve/Vyper   ETH blok   17.806.772  2023-07-30 15:34:47 UTC

  Log per blok  -> code/logs/replay_blok_NN.log
  Sel per blok  -> code/logs/replay_blok_NN_sel.txt
  Baseline lokal -> code/logs/replay_sel_lokal.txt

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\replay_blok_insiden.ps1
  powershell -ExecutionPolicy Bypass -File scripts\replay_blok_insiden.ps1 -Only 1,5
#>
param(
    [string[]]$Only = @(),     # hanya insiden tertentu, contoh: -Only 1,8
    [switch]$SkipProvenance,   # lewati pemeriksaan cast code korban
    [switch]$SkipBaseline,     # lewati perbandingan dgn run lokal
    [int]$Attempts = 3         # percobaan ulang forge (kena rate-limit 429)
)

# Native tool (forge/cast) menulis ke stderr — jangan buang exception;
# keberhasilan dibaca dari $LASTEXITCODE masing-masing perintah.
$ErrorActionPreference = 'Continue'

$forge = Join-Path $env:USERPROFILE '.foundry\bin\forge.exe'
$cast  = Join-Path $env:USERPROFILE '.foundry\bin\cast.exe'
if (-not (Test-Path $forge)) { throw "forge tidak ditemukan - $forge" }
if (-not (Test-Path $cast))  { throw "cast tidak ditemukan - $cast" }

$code = Split-Path $PSScriptRoot -Parent          # .../code
$logs = Join-Path $code 'logs'
New-Item -ItemType Directory -Force -Path $logs | Out-Null

$ETH = 'https://eth-mainnet.public.blastapi.io'
$ARB = 'https://arbitrum-one.public.blastapi.io'
$FTM = 'https://rpc.fantom.network'

function Utc([int]$y, [int]$mo, [int]$d, [int]$h, [int]$mi, [int]$s) {
    [DateTimeOffset]::new($y, $mo, $d, $h, $mi, $s, [TimeSpan]::Zero).ToUnixTimeSeconds()
}

# ---------------------------------------------------------------- dataset
$insiden = @(
    @{ No = 1; Nama = '01 The DAO'; Rantai = 'Ethereum'
       Tx = '0x0ec3f2488a93839524add10ea229e773f6bc891b4eb4794c3337d4495263790b'
       Rpc = $ETH; Blok = 1718497; Chain = 1; Ts = (Utc 2016 6 17 3 34 48); Tol = 1
       Korban = '0xBB9bc244D798123fDe783fCc1C72d3Bb8C189413'; ProvRpc = $ETH; ProvBlok = 1718497
       Catatan = 'tx serangan pertama; korban = kontrak The DAO' }
    @{ No = 2; Nama = '02 Cream Finance'; Rantai = 'Ethereum'
       Tx = '0x0fe2542079644e107cbf13690eb9c2c65963ccb79089ff96bfaf8dced2331c92'
       Rpc = $ETH; Blok = 13499798; Chain = 1; Ts = (Utc 2021 10 27 13 54 10); Tol = 1
       Korban = '0x3d5BC3c8d13dcB8bF317092d84783c2697AE9258'; ProvRpc = $ETH; ProvBlok = 13499798
       Catatan = 'korban = Unitroller (Comptroller cToken)' }
    @{ No = 3; Nama = '03 Grim Finance'; Rantai = 'Fantom'
       Tx = '0x19315e5b150d0a83e797203bb9c957ec1fa8a6f404f4f761d970cb29a74a5dd6'
       Rpc = $FTM; Blok = 25345003; Chain = 250; Ts = (Utc 2021 12 18 17 39 15); Tol = 1
       Korban = '0xb08cCb39741d746Dd1818641900f182448Eb5e41'; ProvRpc = $FTM; ProvBlok = 25345003
       Catatan = 'rantai asli insiden (Fantom); korban = vault Grim Finance' }
    @{ No = 4; Nama = '04 Akropolis'; Rantai = 'Ethereum'
       Tx = '0xe1f375a47172b5612d96496a4599247049f07c9a7d518929fbe296b0c281e04d'
       Rpc = $ETH; Blok = 11242695; Chain = 1; Ts = (Utc 2020 11 12 12 4 2); Tol = 1
       Korban = '0x73fc3038b4cd8ffd07482b92a52ea806505e5748'; ProvRpc = $ETH; ProvBlok = 11242695
       Catatan = '1 dari 17 tx eksploit; korban = SavingsModule (proxy)' }
    @{ No = 5; Nama = '05 Sentiment'; Rantai = 'Arbitrum'
       Tx = '0xa9ff2b587e2741575daf893864710a5cbb44bb64ccdc487a100fa20741e0f74d'
       Rpc = $ARB; Blok = 77026913; Chain = 42161; Ts = (Utc 2023 4 4 17 50 29); Tol = 1
       Korban = '0x62c5aa8277e49b3ead43dc67453ec91dc6826403'; ProvRpc = $ARB; ProvBlok = 77026913
       Catatan = 'fork native Arbitrum; korban = pool proxy Sentiment' }
    @{ No = 6; Nama = '06 Lendf.me'; Rantai = 'Ethereum'
       Tx = '0xae7d664bdfcc54220df4f18d339005c6faf6e62c9ca79c56387bc0389274363b'
       Rpc = $ETH; Blok = 9899738; Chain = 1; Ts = (Utc 2020 4 19 0 58 55); Tol = 1
       Korban = '0x0eEe3E3828A45f7601D5F54bF49bB01d1A9dF5ea'; ProvRpc = $ETH; ProvBlok = 9899738
       Catatan = 'korban = MoneyMarket (dForce)' }
    @{ No = 7; Nama = '07 Orbit Bridge'; Rantai = 'Ethereum'
       Tx = '0x958aeec58ea2f0f9700adda24e43fb76f9e052e4c20773f180c49d7529d95f16'
       Rpc = $ETH; Blok = 18907961; Chain = 1; Ts = (Utc 2023 12 31 20 52 47); Tol = 1
       Korban = '0x1Bf68A9d1EaEe7826b3593C20a0ca93293cb489a'; ProvRpc = $ETH; ProvBlok = 18907961
       Catatan = 'drain utama ETH; korban = EthVault' }
    @{ No = 8; Nama = '08 Curve/Vyper'; Rantai = 'Ethereum'
       Tx = '0xb676d789bb8b66a08105c844a49c2bcffb400e5c1cfabd4bc30cca4bff3c9801'
       Rpc = $ETH; Blok = 17806772; Chain = 1; Ts = (Utc 2023 7 30 15 34 47); Tol = 1
       Korban = '0xc4c319e2d4d66cca4464c0c2b32c9bd23ebe784e'; ProvRpc = $ETH; ProvBlok = 17806772
       Catatan = 'pool alETH (EIP-1167, kode 45 B) - reentrancy lock Vyper basi' }
)

# ---------------------------------------------------------------- helpers
function Get-UnixTs([long]$b, [string]$rpc) {
    for ($i = 1; $i -le 4; $i++) {
        $o = (& $cast block $b --rpc-url $rpc --field timestamp 2>&1 | Out-String).Trim()
        if ($o -match '^\d+$') { return [long]$o }
        Start-Sleep -Seconds (2 * $i)
    }
    return $null
}

function Get-ChainId([string]$rpc) {
    for ($i = 1; $i -le 3; $i++) {
        $o = (& $cast chain-id --rpc-url $rpc 2>&1 | Out-String).Trim()
        if ($o -match '^\d+$') { return [long]$o }
        Start-Sleep -Seconds 2
    }
    return $null
}

function Get-VictimCode([string]$addr, [long]$b, [string]$rpc) {
    for ($i = 1; $i -le 4; $i++) {
        $o = (& $cast code $addr --block $b --rpc-url $rpc 2>&1 | Out-String).Trim()
        if ($o -eq '0x') { return '0x' }                    # kontrak tidak ada di blok itu
        if ($o -match '^0x[0-9a-fA-F]+$') { return $o }     # bytecode non-kosong
        Start-Sleep -Seconds (2 * $i)
    }
    return $null                                            # RPC gagal total
}

function Get-Cells([string]$out) {
    $cells = @()
    foreach ($line in ($out -split "`r?`n")) {
        if ($line -match '^\s*0[1-8] .* \| Tier .* \d+\s*$') { $cells += $line.Trim() }
    }
    return ,$cells
}

# ---------------------------------------------------------------- baseline lokal
$baseline = @()
if (-not $SkipBaseline) {
    Write-Host '[BASELINE] run lokal tanpa fork (32 sel gas) ...'
    $bout = (& $forge test --match-test test_Matrix_8Insiden_x_4Tier -vv 2>&1 | Out-String)
    $baseline = Get-Cells $bout
    if ($baseline.Count -ne 32) {
        Write-Warning ('baseline menghasilkan ' + $baseline.Count + ' sel (diharapkan 32)')
    }
    $baseline | Set-Content -Encoding UTF8 (Join-Path $logs 'replay_sel_lokal.txt')
    Write-Host ('[BASELINE] ' + $baseline.Count + ' sel tersimpan - logs\replay_sel_lokal.txt')
}

# ---------------------------------------------------------------- loop insiden
# -Only via powershell -File tiba sebagai string "2,3,4" (bukan array int),
# jadi dipecah manual dulu.
$onlyNos = @()
foreach ($o in $Only) {
    foreach ($p in ($o -split ',')) {
        if ($p -match '^\d+$') { $onlyNos += [int]$p }
    }
}

$targets = $insiden
if ($onlyNos.Count -gt 0) { $targets = $insiden | Where-Object { $onlyNos -contains $_.No } }

$hasil = @()
foreach ($x in $targets) {
    $nn = '{0:d2}' -f $x.No
    $fail = @()

    Write-Host ''
    Write-Host ('=' * 72)
    Write-Host ('REPLAY ' + $x.Nama + ' | blok ' + $x.Blok + ' | ' + $x.Rantai)
    Write-Host ('  catatan : ' + $x.Catatan)
    Write-Host ('  tx      : ' + $x.Tx)

    # 1) timestamp blok sesuai waktu insiden
    $ts = Get-UnixTs $x.Blok $x.Rpc
    if ($null -eq $ts) {
        $fail += 'timestamp blok tidak terbaca'
    } else {
        $delta = [Math]::Abs($ts - $x.Ts)
        $waktu = [DateTimeOffset]::FromUnixTimeSeconds($ts).UtcDateTime.ToString('yyyy-MM-dd HH:mm:ss')
        Write-Host ('  ts blok : ' + $waktu + ' UTC | delta ' + $delta + ' dtk (tol ' + $x.Tol + ')')
        if ($delta -gt $x.Tol) { $fail += ('timestamp selisih ' + $delta + ' dtk > tol ' + $x.Tol) }
    }

    # 2) chainid RPC
    $cid = Get-ChainId $x.Rpc
    if ($null -eq $cid) { $fail += 'chainid RPC tidak terbaca' }
    elseif ($cid -ne $x.Chain) { $fail += ('chainid ' + $cid + ' tidak sama dgn ' + $x.Chain) }
    else { Write-Host ('  chainid : ' + $cid) }

    # 3) provenance korban on-chain (bytecode ASLI di blok insiden)
    $codeKorban = $null
    $hashKorban = $null
    $provBaris = @()
    if (-not $SkipProvenance) {
        $codeKorban = Get-VictimCode $x.Korban $x.ProvBlok $x.ProvRpc
        if ($null -eq $codeKorban) { $fail += 'cast code korban gagal (RPC)' }
        elseif ($codeKorban -eq '0x') { $fail += 'kode korban KOSONG di blok provenance' }
        else {
            $nByte = (($codeKorban.Length - 2) / 2)
            # Lewat STDIN, bukan argumen - bytecode besar (mis. Lendf.me 19 KB)
            # melebihi batas command-line Windows 32.767 karakter.
            $hashKorban = ($codeKorban | & $cast keccak 2>&1 | Out-String).Trim()
            if ($hashKorban -notmatch '^0x[0-9a-fA-F]{64}$') { $fail += 'cast keccak korban gagal' }
            Write-Host ('  provenance : korban ' + $x.Korban.Substring(0, 10) + '... = ' + $nByte + ' byte @ blok ' + $x.ProvBlok + ' | keccak ' + $hashKorban)
            $provBaris = @(
                ('PROVENANCE KORBAN (on-chain @ blok ' + $x.ProvBlok + ')'),
                ('  alamat : ' + $x.Korban),
                ('  kode   : ' + $nByte + ' byte (bukan 0x)'),
                ('  keccak : ' + $hashKorban),
                ('  tx     : ' + $x.Tx)
            )
        }
    }

    # 4) forge test di blok insiden (env REPLAY_* di-assert oleh tes)
    $logFile = Join-Path $logs ('replay_blok_' + $nn + '.log')
    $out = ''
    $ok = $false
    for ($a = 1; $a -le $Attempts; $a++) {
        $env:REPLAY_INSIDEN = $x.Nama
        $env:REPLAY_TS = "$($x.Ts)"
        $env:REPLAY_CHAINID = "$($x.Chain)"
        # REPLAY_BLOK hanya untuk rantai yang NUMBER-nya blok sendiri.
        # Arbitrum (42161): opcode NUMBER = perkiraan blok L1 (perilaku
        # resmi ArbOS), bukan nomor L2 — identitas blok di-assert lewat
        # timestamp detik-persis (REPLAY_TS) + chainid + provenance.
        if ($x.Chain -ne 42161) { $env:REPLAY_BLOK = "$($x.Blok)" }
        else { Remove-Item Env:REPLAY_BLOK -ErrorAction SilentlyContinue }
        # Bukti korban nyata di-assert DI DALAM tes (kode + hash harus cocok).
        if ($hashKorban -match '^0x[0-9a-fA-F]{64}$') {
            $env:REPLAY_KORBAN = $x.Korban
            $env:REPLAY_KORBAN_KODE = $hashKorban
        } else {
            Remove-Item Env:REPLAY_KORBAN -ErrorAction SilentlyContinue
            Remove-Item Env:REPLAY_KORBAN_KODE -ErrorAction SilentlyContinue
        }
        $out = (& $forge test --match-contract IncidentReplayTest --fork-url $x.Rpc --fork-block-number $x.Blok -vv 2>&1 | Out-String)
        $ok = ($LASTEXITCODE -eq 0)
        Remove-Item Env:REPLAY_INSIDEN -ErrorAction SilentlyContinue
        Remove-Item Env:REPLAY_TS -ErrorAction SilentlyContinue
        Remove-Item Env:REPLAY_CHAINID -ErrorAction SilentlyContinue
        Remove-Item Env:REPLAY_KORBAN -ErrorAction SilentlyContinue
        Remove-Item Env:REPLAY_KORBAN_KODE -ErrorAction SilentlyContinue
        if (-not $ok -and $a -lt $Attempts) {
            Write-Host ('  forge gagal (percobaan ' + $a + '), ulang dalam 20 dtk ...')
            Start-Sleep -Seconds 20
        }
    }
    # Header provenance ikut masuk log (bukti on-chain tercatat di repo).
    $kop = @(
        ('REPLAY ' + $x.Nama + ' | blok ' + $x.Blok + ' | ' + $x.Rantai + ' | chainid ' + $x.Chain),
        ('timestamp blok : ' + $x.Ts + ' UTC (tol ' + $x.Tol + ' dtk)'),
        ''
    ) + $provBaris + @('', ('=' * 72), '')
    [IO.File]::WriteAllText($logFile, (($kop -join "`n") + "`n" + $out))

    $lulus14 = ($out -match '14 passed')
    $adaKonteks = ($out -match 'KONTEKS FORK')
    $adaKorban = ($out -match 'hash kode')
    if (-not $ok) { $fail += 'forge test gagal - lihat ' + $logFile }
    elseif (-not $lulus14) { $fail += 'hasil bukan 14/14' }
    elseif (-not $adaKonteks) { $fail += 'konteks fork tidak ter-log' }
    elseif (($hashKorban -match '^0x[0-9a-fA-F]{64}$') -and -not $adaKorban) { $fail += 'bukti korban (kode+hash) tidak ter-log di dalam tes' }
    else { Write-Host '  forge    : 14/14 PASS + konteks fork + bukti korban (kode & hash) ter-log' }

    # 5) 32 sel gas identik dgn baseline lokal
    $cells = Get-Cells $out
    if ($cells.Count -ne 32) {
        $fail += ('sel ter-log ' + $cells.Count + ' (diharapkan 32)')
    } elseif ($baseline.Count -eq 32) {
        $beda = @()
        for ($i = 0; $i -lt 32; $i++) { if ($cells[$i] -ne $baseline[$i]) { $beda += $cells[$i] } }
        if ($beda.Count -gt 0) {
            $fail += ($beda.Count + ' sel berbeda dari baseline lokal')
            $beda | ForEach-Object { Write-Host ('    BEDA : ' + $_) }
        } else {
            Write-Host '  32 sel   : IDENTIK dengan run lokal'
        }
    }
    $cells | Set-Content -Encoding UTF8 (Join-Path $logs ('replay_blok_' + $nn + '_sel.txt'))

    $status = 'LOLOS'
    if ($fail.Count -gt 0) { $status = 'GAGAL' }
    Write-Host ('  STATUS  : ' + $status + $(if ($fail.Count -gt 0) { ' | ' + ($fail -join '; ') } else { '' }))
    $hasil += [pscustomobject]@{
        No = $x.No; Insiden = $x.Nama; Blok = $x.Blok; Rantai = $x.Rantai
        Status = $status; Kegagalan = ($fail -join '; ')
    }
    Start-Sleep -Seconds 3    # jeda antar-insiden (hindari rate-limit RPC)
}

# ---------------------------------------------------------------- ringkasan
Write-Host ''
Write-Host ('=' * 72)
Write-Host 'RINGKASAN REPLAY INSIDEN DI BLOK INSIDEN'
$hasil | Format-Table -AutoSize | Out-String | Write-Host
$gagal = @($hasil | Where-Object { $_.Status -eq 'GAGAL' })
Write-Host ('lolos ' + ($hasil.Count - $gagal.Count) + '/' + $hasil.Count + ' insiden')
if ($gagal.Count -gt 0) {
    Write-Host 'INSIDEN GAGAL:'
    $gagal | ForEach-Object { Write-Host ('  - ' + $_.Insiden + ' : ' + $_.Kegagalan) }
    exit 1
}
exit 0
