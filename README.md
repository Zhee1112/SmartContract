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

Semua kode berada di `code/`, semua dokumentasi dan bukti di `docs/`.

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

  test/
    MultiContractTest.t.sol      -> 3-way comparison (gas, reentrancy, MEV, economic deterrence)
    CaseStudyRealWorld.t.sol     -> Studi kasus replikasi (9 test)
    FuzzTest.t.sol               -> Fuzz tests untuk semua tier
    InvariantTest.t.sol          -> Invariant tests
    GasStatsTest.t.sol           -> 30-sample statistical replication
    OZGuardComparison.t.sol      -> SSTORE vs EIP-1153 gas comparison
    EIP1153Benchmark.t.sol       -> Pure opcode gas benchmarks
    EdgeCaseTest.t.sol           -> 33 edge case tests
    VictimBridgeSecurityTest.t.sol -> 19 dedicated security tests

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

docs/
  BAB1-BAB6                -> Naskah skripsi
  revisi_skripsi/          -> Hasil verifikasi & sinkronisasi revisi
  bukti/                   -> Bukti eksekusi (slither_results.json, log test)
  sempro/, journal/, jurnal/ -> Dokumen pendukung
  THREAT_MODEL.md          -> Formal threat model
  METHODOLOGY.md           -> Mathematical framework
  LITERATURE_REVIEW.md     -> 62+ references
  IMPLEMENTATION_CHECKLIST.md -> 78 tasks
  CODEBASE_IMPROVEMENT_PLAN.md -> 30 improvement items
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
