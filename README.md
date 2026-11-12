# Gas Optimization and Security of Smart Contract Bridge Based on EIP-1153 Transient Storage in 4-Tier Architecture

## Arsitektur 4-Tier

```
[Tier A] UnoptimizedBridge    -> Baseline, tidak dioptimasi, rentan reentrancy
[Tier B] BridgeStaticOnly     -> Optimasi statis (struct packing, CEI, custom errors, immutable)
[Tier C] VictimBridge         -> Optimasi statis + dinamis (EIP-1153 TSTORE + EWS MonitorMock)
[Tier D] LightweightBridge    -> Optimasi inline (EIP-1153 tanpa external calls)
```

## Fitur Utama

| Fitur | Tier A | Tier B | Tier C | Tier D |
|-------|--------|--------|--------|--------|
| Variable Packing | - | ✅ | ✅ | ✅ |
| Pola CEI | - | ✅ | ✅ | ✅ |
| Unchecked Arithmetic | - | ✅ | ✅ | ✅ |
| Custom Errors | - | ✅ | ✅ | ✅ |
| Immutable Admin | - | ✅ | ✅ | ✅ |
| EIP-1153 TSTORE/TLOAD | - | - | ✅ | ✅ (inline) |
| Early Warning System | - | - | ✅ | ✅ (inline) |
| Deteksi MEV Sandwich | - | - | ✅ | ✅ |
| Penalti Ekonomi Dinamis | - | - | ✅ | ✅ |
| Emergency Pause | - | - | ✅ | ✅ |

## Setup

```bash
# Install Foundry
curl -L https://foundry.paradigm.xyz | bash
foundryup

# Build, test, dan snapshot dijalankan dari folder code/
cd code

# Build
forge build

# Test
forge test

# Test dengan verbose output
forge test -v

# Gas snapshot
forge snapshot
```

## Struktur Project

Semua kode berada di `code/` (folder `docs/` berisi naskah & bukti, hanya disimpan **lokal** dan sengaja tidak di-commit ke repo ini).

```
code/
  foundry.toml           -> Konfigurasi Foundry (solc 0.8.28, optimizer 200, EVM Cancun)
  .gas-snapshot          -> Snapshot gas (225 entri)
  package.json           -> Backend Express
  .env.example           -> Template environment variables

  src/
    UnoptimizedBridge.sol     -> Tier A (baseline)
    BridgeStaticOnly.sol      -> Tier B (static optimization)
    VictimBridge.sol          -> Tier C (dynamic optimization)
    LightweightBridge.sol     -> Tier D (inline optimization)
    MonitorMock.sol           -> Early Warning System (EWS)
    Attacker.sol              -> Reentrancy attack simulator
    BridgeWithSSTOREGuard.sol -> SSTORE-based guard (untuk perbandingan gas)

  test/                        -> 225 test dalam 14 suite
    TierComparisonTest.t.sol       -> 50 test: paritas fungsional 4 tier (state, event, akses)
    EdgeCaseTest.t.sol             -> 41 test: amount nol, overflow, otorisasi, slippage
    MEVSimulationTest.t.sol        -> 25 test: sandwich attack & deteksi frontrun
    EconomicDeterrenceTest.t.sol   -> 25 test: ROI penyerang, formula penalti
    VictimBridgeSecurityTest.t.sol -> 23 test: reentrancy & pause/unpause Tier C/D
    MultiContractTest.t.sol        -> 14 test: benchmark gas & serangan per tier
    CaseStudyRealWorld.t.sol       -> 9 test: The DAO 2016, cross-function, Li.Fi
    CostAnalysisTest.t.sol         -> 9 test: gas per fitur, sensitivitas harga gas
    FuzzTest.t.sol                 -> 8 test: property-based (256 runs/test)
    EIP1153Benchmark.t.sol         -> 7 test: TSTORE/TLOAD vs SSTORE/SLOAD
    SecurityComparisonTest.t.sol   -> 6 test: matriks gas vs keamanan
    GasStatsTest.t.sol             -> 3 test: statistik gas 100 sampel/operasi
    InvariantTest.t.sol            -> 4 test: 3 invariant x 128.000 calls + guard
    OZGuardComparison.t.sol        -> 1 test: gas guard OZ (SSTORE) vs EIP-1153

  script/
    DeploySepolia.s.sol        -> Deploy kontrak ke Sepolia

  scripts/
    dynamic_submission_engine.py -> Dynamic Rollup Submission Engine (Blob vs Calldata)
    generate_dashboard.py        -> Generator dashboard PNG/JSON
    tier_analysis.py             -> Analisis perbandingan tier

  backend/                 -> API Express (auth + simulasi)
  frontend/                -> Dashboard web (index.html, login.html, results.html)
  index.html               -> Dashboard statis versi lama
  lib/forge-std/           -> Dependensi Forge (git submodule)
  broadcast/               -> Riwayat deploy
  logs/                    -> Output simulasi Python

docs/ (LOKAL SAJA — tidak ada di repo)
  BAB1-BAB6                -> Naskah skripsi
  revisi_skripsi_ver1/     -> Dokumen revisi siap tempel + bukti forge test & deploy
  bukti/                   -> Bukti eksekusi (log test, coverage, gas report, slither)
```

## Jalankan Simulation Python

```bash
cd code

# Dynamic Rollup Engine
python scripts/dynamic_submission_engine.py

# Dashboard generator
python scripts/generate_dashboard.py
```

## Dashboard

Buka `code/frontend/index.html` di browser untuk visualisasi hasil penelitian dan simulasi rollup engine.

Atau jalankan backend lengkap:

```bash
cd code
npm install
npm start
```

## Environment Variables

Copy `code/.env.example` ke `code/.env` dan isi dengan data Anda:

```bash
SEPOLIA_RPC_URL=https://rpc.sepolia.org
ETHERSCAN_API_KEY=your_api_key_here
PRIVATE_KEY=your_private_key_here
```

## License

MIT
