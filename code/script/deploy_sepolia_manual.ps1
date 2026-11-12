# =============================================================================
# deploy_sepolia_manual.ps1
# Deploy 6 kontrak skripsi ke Sepolia TANPA bergas pada estimasi gas lokal
# Foundry. Kenapa manual? Fork Sepolia (2026) membebankan biaya deposit kode
# kontrak jauh lebih mahal daripada aturan evm_version=cancun di foundry.toml,
# sehingga gas limit hasil simulasi lokal Foundry terlalu kecil dan SEMUA tx
# deploy gagal dengan error Etherscan:
#   "contract creation code storage out of gas"
# Solusi: minta gas estimate langsung ke node Sepolia (eth_estimateGas),
# lalu kirim tx dengan limit = estimate * 1.08 (buffer 8%).
#
# Pemakaian (dari folder code\):
#   powershell -ExecutionPolicy Bypass -File script\deploy_sepolia_manual.ps1
#
# Butuh: .env berisi PRIVATE_KEY, SEPOLIA_RPC_URL, ETHERSCAN_API_KEY
#        binary Foundry di %USERPROFILE%\.foundry\bin\
# =============================================================================
$ErrorActionPreference = "Continue"

$root = Split-Path -Parent $PSScriptRoot          # folder code\
$envPath = Join-Path $root ".env"
if (-not (Test-Path $envPath)) { throw ".env tidak ditemukan: $envPath" }
foreach ($line in (Get-Content $envPath)) {
    if ($line -match '^\s*([^#=]+)=(.*)$') {
        Set-Item -Path "env:$($Matches[1].Trim())" -Value $Matches[2].Trim()
    }
}

$cast = Join-Path $env:USERPROFILE ".foundry\bin\cast.exe"
if (-not (Test-Path $cast)) { throw "cast.exe tidak ditemukan: $cast" }
$rpc = $env:SEPOLIA_RPC_URL
$pk  = $env:PRIVATE_KEY
$from = (& $cast wallet address --private-key $pk 2>$null).Trim()

$deployer = "0x9077929B8BFC0b7e58aC12F1dCBAfe51461d186C"
if ($from -ne $deployer) { Write-Warning "Address deployer berbeda: $from (diharapkan $deployer)" }

function Get-Bytecode([string]$artifactRel) {
    $p = Join-Path $root (Join-Path "out" $artifactRel)
    if (-not (Test-Path $p)) { throw "Artifact tidak ada: $p (jalankan 'forge build' dulu)" }
    $j = Get-Content $p -Raw | ConvertFrom-Json
    $b = $j.bytecode.object
    if (-not $b.StartsWith("0x")) { $b = "0x$b" }
    return $b
}

function Get-OnchainEstimate([string]$data) {
    # catatan: kutip di-escape sebagai \" agar lolos parsing argumen native PS
    $payload = '{\"from\":\"' + $from + '\",\"data\":\"' + $data + '\"}'
    $lines = & $cast rpc eth_estimateGas $payload --rpc-url $rpc 2>$null
    $hexLine = $lines | ForEach-Object { ($_ -replace '"', '').Trim() } | Where-Object { $_ -match '^0x[0-9a-fA-F]+$' } | Select-Object -Last 1
    if (-not $hexLine) { throw "eth_estimateGas gagal untuk data $($data.Substring(0,20))..." }
    return [Convert]::ToInt64($hexLine.Substring(2), 16)
}

$specs = @(
    @{ name = "MonitorMock";            artifact = "MonitorMock.sol\MonitorMock.json";                 ctor = $null },
    @{ name = "VictimBridge";           artifact = "VictimBridge.sol\VictimBridge.json";               ctor = "address" },
    @{ name = "LightweightBridge";      artifact = "LightweightBridge.sol\LightweightBridge.json";     ctor = $null },
    @{ name = "BridgeStaticOnly";       artifact = "BridgeStaticOnly.sol\BridgeStaticOnly.json";       ctor = $null },
    @{ name = "BridgeWithSSTOREGuard";  artifact = "BridgeWithSSTOREGuard.sol\BridgeWithSSTOREGuard.json"; ctor = $null },
    @{ name = "UnoptimizedBridge";      artifact = "UnoptimizedBridge.sol\UnoptimizedBridge.json";     ctor = $null }
)

# parsing kuantitas: terima format hex (0x..) maupun desimal
function Parse-Quantity($v) {
    if ($null -eq $v) { return [int64]0 }
    $s = "$v".Trim()
    if ($s -eq "") { return [int64]0 }
    if ($s -match '^0x[0-9a-fA-F]+$') { return [Convert]::ToInt64($s.Substring(2), 16) }
    return [int64]$s
}

$monitorAddr = $null
$summary = @()
$balBefore = Parse-Quantity((& $cast balance $from --rpc-url $rpc 2>$null).Trim())
Write-Host "Deployer : $from"
Write-Host "Saldo    : $([math]::Round($balBefore / 1e18, 6)) ETH"
Write-Host "=================================================="

foreach ($s in $specs) {
    $data = Get-Bytecode $s.artifact
    if ($s.ctor -eq "address") {
        if (-not $monitorAddr) { throw "MonitorMock belum terdeploy" }
        $enc = (& $cast abi-encode "constructor(address)" $monitorAddr 2>$null).Trim()
        $data = $data + $enc.Substring(2)
        Write-Host "[$($s.name)] ctor args: $enc"
    }

    $est = Get-OnchainEstimate $data
    $limit = [int64]($est * 1.08) + 50000
    Write-Host "[$($s.name)] eth_estimateGas = $est  ->  gas limit = $limit"

    # PENTING: --create HARUS di posisi terakhir (clap menelan argumen setelahnya)
    $raw = (& $cast send --private-key $pk --rpc-url $rpc --gas-limit $limit --json --create $data 2>&1) -join "`n"
    $jsonPart = ([regex]::Match($raw, '\{[\s\S]*\}')).Value
    if (-not $jsonPart) { throw "[$($s.name)] cast send tidak mengembalikan JSON. Raw: $($raw.Substring(0,[Math]::Min(500,$raw.Length)))" }
    $r = $jsonPart | ConvertFrom-Json

    $status = "$($r.status)".Trim().ToLower()
    $txHash = $r.transactionHash
    $addr   = $r.contractAddress
    $gasUsed = Parse-Quantity $r.gasUsed
    $effGas  = Parse-Quantity $r.effectiveGasPrice
    $feeWei  = $gasUsed * $effGas
    $ok = ($status -eq "0x1" -or $status -eq "1" -or $status -eq "success" -or $status -eq "true")

    if (-not $ok -or -not $addr) {
        Write-Host "[$($s.name)] GAGAL status=$status tx=$txHash" -ForegroundColor Red
        throw "Deploy $($s.name) gagal"
    }
    if ($s.name -eq "MonitorMock") { $monitorAddr = $addr }

    $summary += [pscustomobject]@{
        Contract = $s.name
        Address  = $addr
        TxHash   = $txHash
        GasUsed  = $gasUsed
        FeeETH   = [math]::Round($feeWei / 1e18, 9)
    }
    Write-Host "[$($s.name)] OK  $addr  tx=$txHash  gas=$gasUsed  fee=$([math]::Round($feeWei/1e18,9)) ETH" -ForegroundColor Green
}

Write-Host ""
Write-Host "=================================================="
Write-Host "  DEPLOYMENT COMPLETE - SEPOLIA TESTNET"
Write-Host "=================================================="
$summary | Format-Table -AutoSize | Out-String -Width 200 | Write-Host

$balAfter = Parse-Quantity((& $cast balance $from --rpc-url $rpc 2>$null).Trim())
Write-Host "Saldo sebelum : $([math]::Round($balBefore / 1e18, 6)) ETH"
Write-Host "Saldo sesudah : $([math]::Round($balAfter / 1e18, 6)) ETH"
Write-Host "Total biaya   : $([math]::Round(($balBefore - $balAfter) / 1e18, 9)) ETH"

# simpan ringkasan JSON untuk dokumentasi
$outJson = Join-Path $root (Join-Path ".." (Join-Path "docs" (Join-Path "revisi_skripsi_ver1" "07_deploy_summary.json")))
if (Test-Path (Split-Path $outJson)) {
    $summary | ConvertTo-Json | Out-File -FilePath $outJson -Encoding utf8
    Write-Host "Ringkasan tersimpan: $outJson"
}
