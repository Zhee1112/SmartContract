# Gas Optimization and Security of Smart Contract Bridge Based on EIP-1153 Transient Storage in 4-Tier Architecture

[![CI](https://github.com/Zhee1112/SmartContract/actions/workflows/test.yml/badge.svg)](https://github.com/Zhee1112/SmartContract/actions/workflows/test.yml)

## Bukti Deploy Testnet (Sepolia) — 6/6 Terverifikasi di Etherscan

Seluruh kontrak penelitian di-deploy ke jaringan publik **Ethereum Sepolia (chainid 11155111)**
pada **12 November 2026** dan source code-nya **terverifikasi otomatis oleh Etherscan**
(`v0.8.28+commit.7893614a`, optimizer aktif, `runs = 200` — sesuai `foundry.toml`).
**Total biaya nyata: $0** (SepETH dari faucet PoW gratis, API key Etherscan gratis).

| Kontrak | Alamat (klik untuk lihat source terverifikasi) | Tx Deploy | Blok | Gas Used |
|---------|------------------------------------------------|-----------|------|----------|
| MonitorMock | [`0x682dca1f…a0faee`](https://sepolia.etherscan.io/address/0x682dca1f1912fa1f1b6fa0514eba341a52a0faee) | [`0xcb344a6a…043fd`](https://sepolia.etherscan.io/tx/0xcb344a6a195a6c8ec734312cc6356ad70ad1bd3fb36cc9c227ff21a644e043fd) | 12116326 | 3.376.139 |
| VictimBridge (Tier C) | [`0x6f5eebe2…d2f06`](https://sepolia.etherscan.io/address/0x6f5eebe200368e4e689821b6b15139ffe03d2f06) | [`0x744e10f5…57a2`](https://sepolia.etherscan.io/tx/0x744e10f5ad32a9f848f80bdf84a3bed6f1020c9203e3b9e1187800bf39b557a2) | 12116327 | 6.659.687 |
| LightweightBridge (Tier D) | [`0xbde7bffa…161ff`](https://sepolia.etherscan.io/address/0xbde7bffa2638edc9a560dcb5907cc3aed21161ff) | [`0x55432ae6…0dffd`](https://sepolia.etherscan.io/tx/0x55432ae6fc578996a81364f796cf7d8959d8d9fbccae645df66b46b4b8b0dffd) | 12116328 | 5.707.440 |
| BridgeStaticOnly (Tier B) | [`0xb5feb70f…302fd`](https://sepolia.etherscan.io/address/0xb5feb70f43871ba0537a6a6b08771cdb3d9302fd) | [`0x99947ead…d0d5`](https://sepolia.etherscan.io/tx/0x99947ead024e7e8baac9e83a850987e0832cae3b5c0af6977c0fbaed6363d0d5) | 12116329 | 2.623.281 |
| BridgeWithSSTOREGuard | [`0x08bc8290…038c`](https://sepolia.etherscan.io/address/0x08bc8290a1eb21cc3161e515ccdf9fee87c0038c) | [`0x25bf0729…b67e4`](https://sepolia.etherscan.io/tx/0x25bf07292a495b7530cfeff1458d3bc697bf07e5c3b85c4fb7c944417a6b67e4) | 12116330 | 1.913.058 |
| UnoptimizedBridge (Tier A) | [`0xa0754365…5017d`](https://sepolia.etherscan.io/address/0xa0754365a415b80169dcddfac21ba0d6be15a469) | [`0xb9a38648…5017d`](https://sepolia.etherscan.io/tx/0xb9a38648d1328b6c50e7dbefa037dd4bc3856398767ce815301b3cf5aff5017d) | 12116331 | 2.971.454 |

**Cara memverifikasi sendiri (penguji/dosen):** klik alamat di atas → buka tab
**Contract → Contract Source Code** — kode terverifikasi tampil di sana. Status terakhir
diverifikasi ulang pada 12 Nov 2026: **6/6 `VERIFIED`**, semua tx `status = 1`,
total gas 23.251.059 (fee ≈ 0,000000002 ETH).

Skrip deploy & pengumpul bukti tersedia di repo:
`code/script/deploy_sepolia_manual.ps1` (deploy dengan estimasi gas on-chain) dan
`code/script/verify_sepolia_evidence.ps1` (cek receipt + status verifikasi Etherscan).
Rincian langkah, masalah gas, dan cara reproduksi ada di dokumen revisi skripsi
bagian deploy Sepolia (disimpan lokal, tidak di-commit).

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

  test/                        -> 266 test dalam 19 suite
    TierComparisonTest.t.sol       -> 50 test: paritas fungsional 4 tier (state, event, akses)
    EdgeCaseTest.t.sol             -> 41 test: amount nol, overflow, otorisasi, slippage
    MEVSimulationTest.t.sol        -> 30 test: sandwich attack & deteksi frontrun
    EconomicDeterrenceTest.t.sol   -> 25 test: ROI penyerang, formula penalti
    VictimBridgeSecurityTest.t.sol -> 23 test: reentrancy & pause/unpause Tier C/D
    IncidentReplayTest.t.sol       -> 14 test: replay 8 insiden x 4 tier (32 sel; jalur fork di blok insiden)
    MultiContractTest.t.sol        -> 14 test: benchmark gas & serangan per tier
    CaseStudyRealWorld.t.sol       -> 9 test: The DAO 2016, cross-function, Li.Fi
    CostAnalysisTest.t.sol         -> 9 test: gas per fitur, sensitivitas harga gas
    FuzzTest.t.sol                 -> 8 test: property-based (256 runs/test)
    EIP1153Benchmark.t.sol         -> 7 test: TSTORE/TLOAD vs SSTORE/SLOAD
    SecurityComparisonTest.t.sol   -> 6 test: matriks gas vs keamanan
    GasStatsTest.t.sol             -> 3 test: statistik gas 100 sampel/operasi
    InvariantTest.t.sol            -> 4 test: 3 invariant x 128.000 calls + guard
    GlamsterdamProjectionTest.t.sol -> 2 test: probe deploy/operasi (jalan di PROFIL DEFAULT)
    OZGuardComparison.t.sol        -> 1 test: gas guard OZ (SSTORE) vs EIP-1153
    OZTransientGuardComparison.t.sol -> 10 test: pembanding resmi OZ ReentrancyGuardTransient v5.7.0 (biaya + matriks cakupan K1-K4)
    LegitimateTrafficTest.t.sol    -> 7 test: transaksi sah terblokir per penjaga (metrik FP ala Chen et al., 2024)
    GasConditionsTest.t.sol        -> 3 test: gas per kondisi state K1-K4 (protokol ulangan x kondisi)

  test-fork/                     -> 2 test TERPISAH (hanya jalan dengan FOUNDRY_PROFILE=fork,
                                   TIDAK dihitung dalam 266 di atas)
    ForkQianDatasetTest.t.sol       -> 2 test: validasi dataset Qian et al. pada fork lokal

  script/
    DeploySepolia.s.sol        -> Deploy kontrak ke Sepolia

  scripts/
    dynamic_submission_engine.py -> Dynamic Rollup Submission Engine (Blob vs Calldata)
    generate_dashboard.py        -> Generator dashboard PNG/JSON
    tier_analysis.py             -> Analisis perbandingan tier
    replay_blok_insiden.ps1      -> Replay 8 insiden di blok insiden (RPC archive, 14/14 per blok)
    build_replay_dataset.ps1     -> Bangun dataset CSV dari log replay (gagal bila sel tidak identik)

  data/                     -> DATASET replay: replay_dataset.csv (32 sel), replay_runs.csv (8 run),
                               checksums.sha256; kamus kolom & cara regenerate di data/README.md

  backend/                 -> API Express (auth + simulasi)
  frontend/                -> Demo web trader (trader.html, css/trader.css, js/trader.js)
  index.html               -> Dashboard statis versi lama
  lib/forge-std/           -> Dependensi Forge (git submodule)
  broadcast/               -> Riwayat deploy
  logs/                    -> Output simulasi Python
  logs/ (code/logs)        -> BUKTI replay: replay_blok_01..08.log + *_sel.txt + replay_sel_lokal.txt
                               (kop blok/tx/korban/keccak, KONTEKS FORK, 14/14, 32 sel identik lokal)

docs/ (LOKAL SAJA — tidak ada di repo)
  BAB1-BAB6                -> Naskah skripsi
  revisi_skripsi_ver1/     -> Dokumen revisi siap tempel + bukti forge test & deploy
  bukti/                   -> Bukti eksekusi (log test, coverage, gas report, slither)
```

## Mulai dari Nol — Uji Repo di Mesin Lain

Prasyarat: **Git** dan **Foundry (forge 1.7.1)**; Python 3.x hanya untuk skrip analisis.

```powershell
# 1) pasang Foundry (sekali saja, Windows)
irm https://foundry.paradigm.xyz | iex
foundryup                      # versi diharapkan: forge 1.7.1

# 2) clone + submodule (WAJIB --recursive - forge-std & OpenZeppelin)
git clone https://github.com/Zhee1112/SmartContract.git
cd SmartContract
git submodule update --init --recursive

# 3) jalankan SELURUH tes dari folder code/ (bukan root repo)
cd code
& "$env:USERPROFILE\.foundry\bin\forge.exe" test
```

**Hasil yang benar (identik di mesin mana pun):**

```
Ran 19 test suites ...: 266 tests passed, 0 failed, 0 skipped (266 total tests)
```

Verifikasi cepat — **tempel per blok, satu blok satu blok**, setiap baris adalah
perintah utuh (jangan digabung dengan perintah lain dalam satu baris):

```powershell
# Blok 1 — jumlah tes, hasilnya harus 266 / 19 suite / 0 gagal
& "$env:USERPROFILE\.foundry\bin\forge.exe" test
```

```powershell
# Blok 2 — mode isolasi, hasilnya harus tetap 266
& "$env:USERPROFILE\.foundry\bin\forge.exe" test --isolate
```

```powershell
# Blok 3 — suite fork (2 tes, TERPISAH dari 266), lalu kembalikan profil default
$env:FOUNDRY_PROFILE='fork'
& "$env:USERPROFILE\.foundry\bin\forge.exe" test
$env:FOUNDRY_PROFILE=''
```

> **Penting:** baris terakhir Blok 3 wajib dijalankan. Tanpa itu, sesi PowerShell
> tetap memakai profil `fork` sehingga `forge test` berikutnya hanya menjalankan
> 2 tes dan angkanya jadi salah.

**Angka tes — bacanya begini (hasil ukur, bukan perkiraan):**

| Perintah | Hasil | Keterangan |
|---|---|---|
| `forge test` (default) | **266 tes / 19 suite / 0 gagal** | seluruh isi `test/` (263 `test*` + 3 `invariant*`) |
| `forge test --isolate` | **266 tes / 19 suite / 0 gagal** | mode isolasi, jumlah identik |
| `$env:FOUNDRY_PROFILE='fork'; forge test` | **2 tes / 1 suite** | hanya `test-fork/` (ForkQianDatasetTest), **terpisah dan tidak masuk 266** |

**Jebakan umum** (gejala ≠ 266):

| Gejala | Penyebab | Solusi |
|---|---|---|
| compile gagal: `forge-std` / OZ tidak ditemukan | clone tanpa submodule | `git submodule update --init --recursive` (forge juga memasang otomatis saat pertama jalan) |
| jumlah tes berbeda / suite tidak lengkap | dijalankan di folder salah, atau commit lama | selalu `cd code` dulu; cek `git log -1 --oneline` |
| perintah tidak dikenali / warning aneh saat `forge` | shim PATH lain (mis. PHP Herd) menimpa | pakai path penuh `& "$env:USERPROFILE\.foundry\bin\forge.exe"` + cek `forge --version` |
| jumlah tes bukan 266 | dijalankan di folder/commit salah, atau baris perintah tempel menyatu (dua perintah jadi satu) | selalu `cd code` dulu; tempel baris perintah utuh satu per satu; cek `git log -1 --oneline` |
| hasil tes tiba-tiba hanya 2 tes | sisa `$env:FOUNDRY_PROFILE='fork'` dari blok verifikasi sebelumnya | `$env:FOUNDRY_PROFILE=''` lalu jalankan ulang `forge test` → wajib 266 |

Bukti replay insiden & dataset: `code/logs/` (8 log + sel + baseline) dan `code/data/` (CSV + kamus kolom) — regenerasi: `scripts\replay_blok_insiden.ps1` lalu `scripts\build_replay_dataset.ps1`.

## Reproduksi Pengukuran (Versi & Perintah)

Seluruh angka pada naskah dihasilkan oleh kombinasi versi berikut — **kunci versi** agar hasil dapat diulang persis di mesin lain:

| Komponen | Versi | Kunci di |
|---|---|---|
| forge (Foundry) | **1.7.1** (`$env:USERPROFILE\.foundry\bin\forge.exe`) | `foundry.toml` |
| solc | **0.8.28** | `foundry.toml` (`solc`) |
| OpenZeppelin Contracts | **v5.7.0** (tag resmi MIT, via `forge install`) | `lib/openzeppelin-contracts` (submodule) |
| EVM target | **cancun** (EIP-1153 aktif) | `foundry.toml` (`evm_version`) |
| Optimizer | aktif, `runs = 200` | `foundry.toml` |
| Fuzz seed | **20261204** (`0x1352954` — dikunci, run fuzz identik antar mesin) | `foundry.toml` (`[fuzz] seed`) |
| Python | 3.x (skrip analisis) | `scripts/` |

**Perintah reproduksi per angka naskah** (jalankan dari `code/`):

| Angka pada naskah | Perintah |
|---|---|
| Total lulus suite (266 test) | `forge test` |
| Paritas mode isolasi | `forge test --isolate` |
| Angka gas resmi Tier A–D (n=100/operasi) | `forge test --match-contract GasStatsTest -vv` |
| Matriks kondisi state K1–K4 (§4.2.5) | `forge test --match-contract GasConditionsTest -vv` |
| Pembanding OZ `ReentrancyGuardTransient` (§4.5.4) | `forge test --match-contract OZTransientGuardComparison -vv` |
| Transaksi sah terblokir / FP ala Chen (§4.3.6) | `forge test --match-contract LegitimateTrafficTest -vv` |
| Jalur fork — validasi dataset Qian (2 tes terpisah, di luar 266) | `$env:FOUNDRY_PROFILE='fork'; forge test --match-contract ForkQianDatasetTest -vv` |
| Proyeksi Glamsterdam (2 tes, PROFIL DEFAULT) | `forge test --match-contract GlamsterdamProjectionTest -vv` |
| Statistik Welch/CI/d (angka BAB4 §4.6) | `python scripts/tier_analysis.py` |

Catatan: `console.log` membutuhkan flag `-vv` (atau lebih); seluruh suite dijalankan pula pada `forge test` biasa tanpa `-vv` untuk verifikasi kelulusan. Perintah di atas ditulis untuk **PowerShell** — di Linux/macOS ganti `$env:FOUNDRY_PROFILE='fork'` menjadi `FOUNDRY_PROFILE=fork` dan pakai `forge` biasa. Setelah memakai profil `fork`, kembalikan dengan `$env:FOUNDRY_PROFILE=''` (PowerShell) atau `unset FOUNDRY_PROFILE` (bash). `docs/` (naskah skripsi) bersifat lokal dan tidak ikut repo.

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

Catatan: `scripts/tier_analysis.py` membaca `ETHERSCAN_API_KEY` **dari env var**
(tidak ada key yang ditulis di source). Tanpa key, skrip tetap jalan namun
panggilan gas oracle Etherscan dilewati dan hasilnya ditandai `fallback_used`
di `logs/tier_analysis.json`. **API key lama yang pernah ter-commit di riwayat
git sudah dicabut — buat key baru dan jangan menempelkannya ke file mana pun.**

## Panduan Pengembangan untuk Peneliti Selanjutnya

Repo ini disiapkan agar bisa **dilanjutkan**, bukan hanya dibaca. Tata cara kerjanya:

### 1. Konvensi dasar

| Bagian | Lokasi | Aturan |
|---|---|---|
| Kontrak | `code/src/` | satu file per tier/kontrak, komentar menjelaskan keputusan desain |
| Tes (default) | `code/test/` | nama `XxxTest.t.sol`, fungsi `test*` / `invariant*` — semua terhitung dalam **266** |
| Tes (profil fork) | `code/test-fork/` | hanya untuk skenario yang butuh RPC fork; **terpisah, tidak masuk 266** |
| Skrip | `code/scripts/` | Python (analisis) & PowerShell (replay/dataset) |
| Dataset & checksum | `code/data/` | regenerasi selalu diikuti pembuatan ulang `checksums.sha256` |
| Bukti replay | `code/logs/` | jangan diedit manual — hasil run, bukan artefak tangan |
| Naskah & dokumen | `docs/` | **lokal saja, tidak di-commit** |

### 2. Menambah atau mengubah tes

1. Tulis tes di `code/test/` (atau `code/test-fork/` bila butuh fork RPC).
2. Jalankan dari folder `code/`: `& "$env:USERPROFILE\.foundry\bin\forge.exe" test` — **seluruh suite wajib lulus**.
3. Perbarui angka jumlah tes/suite di `README.md` (tabel "Angka tes" dan daftar struktur) serta komentar `code/foundry.toml`.
4. Jalankan juga `forge test --isolate` untuk memastikan jumlahnya identik.

### 3. Menambah insiden replay / dataset

1. Tambah entri blok korban di `code/scripts/replay_blok_insiden.ps1` (RPC archive, blok kejadian insiden).
2. Jalankan replay, lalu `code/scripts/build_replay_dataset.ps1` — skrip ini **gagal keras** bila sel dataset tidak identik dengan run sebelumnya.
3. Buat ulang checksum dari berkas final, lalu verifikasi dari folder `code/`:
   `sha256sum -c data/checksums.sha256` → seluruh baris `OK`.

### 4. Menambah kontrak/tier baru

1. Tambah kontrak di `code/src/` + tes paritas di `code/test/`.
2. Deploy ke Sepolia via `code/script/DeploySepolia.s.sol`, lalu catat alamat/tx/blok/gas di tabel deploy README.
3. Tambahkan pembanding gas di suite `GasStatsTest` / `TierComparisonTest` agar angka resmi ikut terukur.

### 5. Aturan angka (WAJIB)

- **Setiap angka yang dipakai di naskah/README/dashboard harus berasal dari keluaran run** (tempel buktinya), bukan perhitungan manual atau perkiraan.
- Angka yang dirakit (mis. persentase penghematan) ditulis lengkap dengan rumusnya, mis. `1 − 33.027/122.549`.
- Jangan mengubah angka hasil ukur tanpa run ulang dan memperbarui buktinya.

### 6. Keamanan & pemeriksaan sebelum membagikan repo

- **Jangan pernah** menulis API key / private key ke file apa pun — gunakan env var (`ETHERSCAN_API_KEY`, dll.); bila pernah ter-commit, rotasi key.
- Sebelum push/bagikan, jalankan pemeriksaan akhir:
  1. `forge test` → **266 / 19 suite / 0 gagal**
  2. `sha256sum -c data/checksums.sha256` dari `code/` → **19/19 OK**
  3. pastikan `git status` bersih dan tidak ada file rahasia yang ter-track
- Riwayat git TIDAK dibersihkan — karena itu rotasi key adalah langkah wajib, bukan opsional.



MIT
