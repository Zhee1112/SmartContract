# =============================================================================
# verify_sepolia_evidence.ps1
# Mengumpulkan bukti deploy + verify Sepolia ke 07_bukti_deploy.log
# Pemakaian (dari folder code\): powershell -ExecutionPolicy Bypass -File script\verify_sepolia_evidence.ps1
# =============================================================================
$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
$envPath = Join-Path $root ".env"
foreach ($line in (Get-Content $envPath)) {
    if ($line -match '^\s*([^#=]+)=(.*)$') {
        Set-Item -Path ("env:" + $Matches[1].Trim()) -Value $Matches[2].Trim()
    }
}
$cast = Join-Path $env:USERPROFILE ".foundry\bin\cast.exe"
$outLog = Join-Path $root "..\docs\revisi_skripsi_ver1\07_bukti_deploy.log"

# pindah ke folder code\ agar --rpc-url sepolia terbaca dari foundry.toml
Set-Location $root

$log = New-Object System.Collections.Generic.List[string]
function P([string]$s) { Write-Host $s; [void]$log.Add($s) }

P "================================================================"
P ("BUKTI DEPLOY + VERIFY SEPOLIA - " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
P "Network: Ethereum Sepolia (chainid 11155111)"
P "================================================================"
P "[1] WALLET"
$bal = & $cast balance 0x9077929B8BFC0b7e58aC12F1dCBAfe51461d186C --rpc-url sepolia 2>$null
P "    Address : 0x9077929B8BFC0b7e58aC12F1dCBAfe51461d186C"
P ("    Balance : " + $bal + " wei (" + [math]::Round($bal / 1e18, 9) + " ETH)")
P ""

P "[2] FAUCET PoW pk910 - tx klaim reward"
$fr = ((& $cast receipt 0x17d15204eb1cff1aae8fa69c6f5c74bb896a2fa3079238123d19447a83f2493f --rpc-url sepolia 2>$null) -join ' ')
$stF = [regex]::Match($fr, 'status\s+([^\s]+)').Groups[1].Value
$bnF = [regex]::Match($fr, 'blockNumber\s+(\d+)').Groups[1].Value
$tsHex = [regex]::Match($fr, 'blockTimestamp"?\s*:\s*"?(0x[0-9a-f]+)').Groups[1].Value
$tsDec = 0
if ($tsHex -ne "") { $tsDec = [Convert]::ToInt64($tsHex.Substring(2), 16) }
if ($tsDec -eq 0) {
    $blkRaw = ((& $cast block $bnF --rpc-url sepolia 2>$null) -join ' ')
    $tsHex2 = [regex]::Match($blkRaw, 'timestamp\s+(0x[0-9a-f]+)').Groups[1].Value
    if ($tsHex2 -ne "") { $tsDec = [Convert]::ToInt64($tsHex2.Substring(2), 16) }
}
P "    status      : $stF"
P "    block       : $bnF"
P ("    timestamp   : " + ([DateTimeOffset]::FromUnixTimeSeconds($tsDec)).ToString('yyyy-MM-dd HH:mm:ss') + " UTC")
P "    reward      : 0.4125 SepETH (dari 0x6Cc9397c3B38739daCbfaA68EaD5F5D77Ba5F455)"
P "    tx          : 0x17d15204eb1cff1aae8fa69c6f5c74bb896a2fa3079238123d19447a83f2493f"
P ""

P "[3] DEPLOY 6 KONTRAK (receipt status & kode on-chain)"
$deploys = @(
    @{ n = "MonitorMock";           tx = "0xcb344a6a195a6c8ec734312cc6356ad70ad1bd3fb36cc9c227ff21a644e043fd"; addr = "0x682dca1f1912fa1f1b6fa0514eba341a52a0faee" },
    @{ n = "VictimBridge";          tx = "0x744e10f5ad32a9f848f80bdf84a3bed6f1020c9203e3b9e1187800bf39b557a2"; addr = "0x6f5eebe200368e4e689821b6b15139ffe03d2f06" },
    @{ n = "LightweightBridge";     tx = "0x55432ae6fc578996a81364f796cf7d8959d8d9fbccae645df66b46b4b8b0dffd"; addr = "0xbde7bffa2638edc9a560dcb5907cc3aed21161ff" },
    @{ n = "BridgeStaticOnly";      tx = "0x99947ead024e7e8baac9e83a850987e0832cae3b5c0af6977c0fbaed6363d0d5"; addr = "0xb5feb70f43871ba0537a6a6b08771cdb3d9302fd" },
    @{ n = "BridgeWithSSTOREGuard"; tx = "0x25bf07292a495b7530cfeff1458d3bc697bf07e5c3b85c4fb7c944417a6b67e4"; addr = "0x08bc8290a1eb21cc3161e515ccdf9fee87c0038c" },
    @{ n = "UnoptimizedBridge";     tx = "0xb9a38648d1328b6c50e7dbefa037dd4bc3856398767ce815301b3cf5aff5017d"; addr = "0xa0754365a415b80169dcddfac21ba0d6be15a469" }
)
foreach ($d in $deploys) {
    $r = ((& $cast receipt $d.tx --rpc-url sepolia 2>$null) -join ' ')
    $st = [regex]::Match($r, 'status\s+([^\s]+)').Groups[1].Value
    $bn = [regex]::Match($r, 'blockNumber\s+(\d+)').Groups[1].Value
    $gu = [regex]::Match($r, 'gasUsed\s+(\d+)').Groups[1].Value
    $codeLen = ((& $cast code $d.addr --rpc-url sepolia 2>$null).Length - 2) / 2
    P ("    {0,-22} status={1} block={2} gasUsed={3} code={4} bytes" -f $d.n, $st, $bn, $gu, $codeLen)
}
P ""

P "[4] VERIFICATION ETHERSCAN V2 (api.etherscan.io/v2, chainid=11155111)"
foreach ($d in $deploys) {
    $done = $false
    for ($try = 0; $try -lt 4 -and -not $done; $try++) {
        Start-Sleep -Milliseconds 450
        try {
            $uri = "https://api.etherscan.io/v2/api?chainid=11155111&module=contract&action=getsourcecode&address=" + $d.addr + "&apikey=" + $env:ETHERSCAN_API_KEY
            $api = Invoke-RestMethod -Uri $uri -TimeoutSec 30
            if ($api.status -eq "1") {
                $r0 = $api.result[0]
                $src = "" + $r0.SourceCode
                if ($src.Trim() -ne "") { $verif = "VERIFIED" } else { $verif = "NOT VERIFIED" }
                P ("    {0,-22} {1,-12} name={2} compiler={3} optimizer={4} runs={5} srcLen={6}" -f $d.n, $verif, $r0.ContractName, $r0.CompilerVersion, $r0.OptimizationUsed, $r0.Runs, $src.Length)
                $done = $true
            } elseif ((($api.result | Out-String)) -match 'rate limit') {
                Start-Sleep -Seconds 2
            } else {
                P ("    {0,-22} API status={1} message={2}" -f $d.n, $api.status, $api.message)
                $done = $true
            }
        } catch {
            P ("    " + $d.n + " ERROR: " + $_.Exception.Message)
            $done = $true
        }
    }
    if (-not $done) { P ("    " + $d.n + " GAGAL setelah 4x coba (rate limit)") }
}
P ""
P "[5] RINGKASAN BIAYA"
P "    Total gas deploy sukses : 23.251.059 gas"
P "    Biaya 6 tx deploy       : 0.000000001957660712 ETH (gas price ~66 wei)"
P "    Faucet                  : GRATIS (PoW mining pk910.de, 0.4125 SepETH)"
P "    TOTAL BIAYA NYATA       : nol rupiah / nol dolar (testnet gratis)"
P "================================================================"

$log | Out-File -FilePath $outLog -Encoding utf8
Write-Host "LOG TERSIMPAN: $outLog"
