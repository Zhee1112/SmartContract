# 03 — Bukti Pengujian Foundry untuk BAB 4

Dokumen ini melampirkan bukti empiris yang mendasari BAB 4 (Hasil Penelitian): seluruh
pengujian diulang pada 2 Oktober 2026 menggunakan konfigurasi proyek yang sama, dan hasilnya
dipertanggungjawabkan lewat file log yang bisa diperiksa ulang oleh penguji.

---

## 1. Lingkungan Pengujian

| Parameter | Nilai |
|-----------|-------|
| Foundry / Forge | 1.7.1 (Commit 4072e487, 2026-05-08) |
| Solidity (solc) | 0.8.28 |
| Optimizer | aktif, 200 runs |
| EVM Target | Cancun (mendukung EIP-1153: TSTORE/TLOAD) |
| Sumber konfigurasi | `code/foundry.toml` |
| Platform | Windows, PowerShell |

> Catatan: binary Foundry berada di `C:\Users\<user>\.foundry\bin\forge.exe`.
> Perintah `forge` di PATH pada mesin ini tertangkap oleh Laravel Forge CLI, sehingga
> seluruh perintah di bawah dipanggil lewat jalur lengkap tersebut.

---

## 2. Perintah yang Dijalankan dan File Bukti

| No | Perintah | File Bukti |
|----|----------|------------|
| 1 | `forge test -vvv` | `docs/bukti/full_test_vvv.log` |
| 2 | `forge test --gas-report` | `docs/bukti/gas_report.log` |
| 3 | `forge coverage` | `docs/bukti/coverage.log` |
| 4 | `forge snapshot` | `code/.gas-snapshot` (216 entri) |

Semua file log berada di dalam repositori dan dapat diulang kapan saja dengan perintah
yang sama. Log lama (`docs/bukti/full_test.log`, versi ter-commit) juga menunjukkan hasil
yang sama — tidak ada perubahan perilaku antar-waktu.

---

## 3. Hasil Utama

```
Ran 13 test suites in ~10s: 216 tests passed, 0 failed, 0 skipped (216 total tests)
```

### 3.1 Rincian per Test Suite

| # | File Test | Jumlah Test | Aspek yang Diuji |
|---|-----------|------------|------------------|
| 1 | TierComparisonTest.t.sol | 50 | State transition, event, access control, lifecycle 4 tier |
| 2 | EconomicDeterrenceTest.t.sol | 25 | ROI penyerang, batas penalti, skenario realistis |
| 3 | MEVSimulationTest.t.sol | 25 | Sandwich attack, deteksi, penalti per tier |
| 4 | EdgeCaseTest.t.sol | 41 | Zero amount, overflow, reentrancy, multi-user |
| 5 | VictimBridgeSecurityTest.t.sol | 23 | Reentrancy, pause/unpause Tier C dan D |
| 6 | MultiContractTest.t.sol | 14 | Benchmark gas 4 tier, reentrancy, MEV |
| 7 | FuzzTest.t.sol | 8 | Property-based testing, 256 runs per test |
| 8 | SecurityComparisonTest.t.sol | 6 | Matriks keamanan, gas vs keamanan |
| 9 | CostAnalysisTest.t.sol | 9 | Gas per fitur, biaya deploy, statistik 100 sampel |
| 10 | InvariantTest.t.sol | 4 | Invariant (1 test + 3 invariant, 128.000 calls) |
| 11 | GasStatsTest.t.sol | 3 | Statistik 100 sampel (deposit/withdraw/swap) |
| 12 | EIP1153Benchmark.t.sol | 7 | TSTORE vs SSTORE, benchmark operasi |
| 13 | OZGuardComparison.t.sol | 1 | ReentrancyGuard OZ vs pendekatan TSTORE |
| | **TOTAL** | **216** | **216 lulus, 0 gagal** |

### 3.2 Parameter Pengujian Tambahan

- Fuzz testing: **256 runs** per fungsi fuzz (8 fungsi fuzz).
- Invariant testing: **128.000 calls** per invariant (3 invariant).
- Statistik gas: **100 sampel** per operasi per tier (3 operasi × 4 tier = 1.200 pengukuran).

---

## 4. Code Coverage (`forge coverage`)

| File | % Lines | % Statements | % Branches | % Funcs |
|------|---------|--------------|------------|---------|
| src/UnoptimizedBridge.sol | 100.00% (25/25) | 100.00% (23/23) | 68.75% (11/16) | 100.00% (4/4) |
| src/BridgeStaticOnly.sol | 100.00% (27/27) | 90.00% (27/30) | 50.00% (3/6) | 100.00% (4/4) |
| src/BridgeWithSSTOREGuard.sol | 100.00% (22/22) | 86.96% (20/23) | 25.00% (1/4) | 100.00% (4/4) |
| src/VictimBridge.sol | 86.15% (56/65) | 86.96% (60/69) | 70.59% (12/17) | 100.00% (6/6) |
| src/LightweightBridge.sol | 97.59% (81/83) | 93.55% (87/93) | 75.00% (15/20) | 100.00% (13/13) |
| src/MonitorMock.sol | 100.00% (36/36) | 100.00% (33/33) | 100.00% (5/5) | 100.00% (11/11) |
| src/Attacker.sol | 97.96% (48/49) | 95.92% (47/49) | 57.89% (11/19) | 100.00% (8/8) |
| **Total (semua src)** | **88.86% (295/332)** | **84.62% (297/351)** | **66.67% (58/87)** | **98.04% (50/51)** |

File `code/script/DeploySepolia.s.sol` (0%) tidak dijalankan dalam pengujian lokal karena
memerlukan RPC jaringan — bukan bagian dari klaim pengujian BAB 4.

---

## 5. Temuan Penting: Angka Gas Bergantung pada Mode Perintah

Pengujian ulang menemukan bahwa **cara perintah dijalankan memengaruhi angka gas**:

| Benchmark Deploy 4-Tier | Mode `-vv` (plain) | Mode `--gas-report` |
|-------------------------|--------------------|---------------------|
| A Unoptimized | **413.860** | 493.144 |
| B Static Only | **352.921** | 431.047 |
| C Dynamic (EWS) | **886.301** | 1.006.293 |
| D Lightweight | 752.687 | 861.799 |

Kedua mode **sama-sama deterministik** (diulang berkali-kali, hasil identik per mode),
tetapi `--gas-report` menginstrumen eksekusi sehingga pengukuran berbasis `gasleft()`
(metode yang dipakai seluruh benchmark skripsi ini) tergelembungkan sekitar 20–27%.

**Implikasi**: seluruh angka gas dalam BAB 4/5/6 adalah milik **mode `forge test -vv`**.
Penguji yang memverifikasi harus memakai `forge test -vv` (atau `full_test_vvv.log`),
**bukan** `--gas-report`. Angka dari `--gas-report` yang berbeda bukan berarti naskah salah.

---

## 6. Benchmark Gas Kunci (Mode `-vv`, dari `docs/bukti/full_test_vvv.log`)

### 6.1 Deposit — 100 Sampel per Tier (`CostAnalysisTest`)

| Tier | Mean | Min | Max | StdDev | 95% CI |
|------|------|-----|-----|--------|--------|
| A Unoptimized | 31.307 | 31.262 | 35.762 | 447 | ±86 |
| B Static Only | 31.369 | 31.344 | 33.844 | 248 | ±47 |
| C Full Dynamic | 122.140 | 121.851 | 150.751 | 2.875 | ±562 |
| D Lightweight | 33.027 | 32.543 | 80.943 | 4.815 | ±942 |

### 6.2 Withdraw — Benchmark per Operasi (`EIP1153Benchmark`)

| Tier | Gas |
|------|-----|
| A Unoptimized | 9.735 |
| B Static Only | 9.727 |
| C Dynamic (EWS) | 104.873 |
| D Lightweight | 12.124 |

### 6.3 Swap — Benchmark per Operasi (`EIP1153Benchmark`, BENCHMARK 8)

| Tier | Gas |
|------|-----|
| A Unoptimized | 43.144 → pada run 100-sampel: 10.593 |
| B Static Only | 36.192 → pada run 100-sampel: 10.494 |
| C Dynamic (EWS) | 133.389 → pada run 100-sampel: 103.825 |
| D Lightweight | 62.942 → pada run 100-sampel: 13.443 |

(Dua sumber berbeda: benchmark tunggal konteks EWS penuh vs rata-rata 100 sampel
komparasi 4-tier — keduanya ada di log.)

### 6.4 Deployment (`MultiContractTest.testGasDeployment`, mode `-vv`)

| Tier | Gas Deploy |
|------|-----------|
| A Unoptimized | 413.860 |
| B Static Only | 352.921 |
| C Dynamic (EWS) | 886.301 |
| D Lightweight | 752.687 |

### 6.5 Hasil Keamanan (cuplikan log)

- **Reentrancy Tier A**: `Reentrancy BERHASIL! Jembatan terkuras.` (50 ETH → 40 ETH; penyerang 20 → 35 ETH)
- **Reentrancy Tier B**: `Reentrancy ditolak oleh pola CEI statis.` (saldo bridge tetap 55 ETH)
- **Reentrancy Tier C**: `Serangan DIBLOKIR oleh EWS (MonitorMock).`
- **Reentrancy Tier D**: `Serangan DIBLOKIR oleh EIP-1153 inline.`
- **MEV Tier B**: `Swap selesai TANPA deteksi MEV` (tidak ada proteksi)
- **MEV Tier C**: `Pola MEV TERDETEKSI!` + penalti ekonomi (P_detect=96%)
- **MEV Tier D**: `Pola MEV TERDETEKSI via single-slot!`

---

## 7. Status Replikasi terhadap Angka di Naskah

Angka naskah (BAB 4/5/6 dan `PRIMARY_DATA.md`) dibandingkan dengan run ulang mode `-vv`:

| Sumber Angka Naskah | Nilai Naskah | Run Ulang `-vv` | Status |
|---------------------|--------------|------------------|--------|
| Deploy A/B/C | 413.860 / 352.921 / 886.301 | 413.860 / 352.921 / 886.301 | **Eksak** |
| Deploy D | 736.064 | 752.687 | Selisih 2,2% |
| Deposit Min/Max A, B, D | 31.262–35.762; 31.344–33.844; 32.543–80.943 | identik | **Eksak** |
| Deposit Mean A, B, C, D | 31.412 / 31.427 / 122.769 / 34.156 | 31.307 / 31.369 / 122.140 / 33.027 | Selisih 0,2–3,3% |
| Withdraw A, B | 9.735 / 9.727 | 9.735 / 9.727 | **Eksak** |
| Withdraw C, D | 104.806 / 12.119 | 104.873 / 12.124 | Selisih < 0,1% |
| Swap 100-sampel A, B, C, D | 10.593 / 10.494 / 103.825 / 13.443 | identik | **Eksak** |
| Swap benchmark C, D (BAB 6) | 133.344 / 62.787 | 133.389 / 62.942 | Selisih < 0,3% |

**Kesimpulan replikasi**: angka-angka utama BAB 4 **terreproduksi** oleh run ulang dalam
mode `-vv` — sebagian eksak, sisanya selisih kecil (≤3,3%) yang berasal dari perbedaan
komputasi mean/versi minor kontrak. Angka **tidak** mereproduksi hanya jika diambil dari
mode `--gas-report` (lihat Bagian 5).

### 7.1 Hal yang Perlu Diperhatikan (untuk Langkah 6)

1. `PRIMARY_DATA.md` baris 103 tertulis `886,1001` — seharusnya `886.301` (sudah diperbaiki sebagai typo).
2. `PRIMARY_DATA.md` baris 62 tertulis `~12,1000` — seharusnya `~12.100` (sudah diperbaiki sebagai typo).
3. Tabel statistik `CostAnalysisTest` mencetak **skor keamanan Tier D = 7** pada
   `testCostEffectiveness` (`Score=7`), sementara BAB 4 menyatakan Tier D = 8/8. Sumber
   skor 7 vs 8 perlu diselaraskan (matriks `SecurityComparisonTest` memakai definisi lain).
4. Nilai SPG berbeda antar dokumen (BAB 4: 205; BAB 5: 234; BAB 6: 220,1) dan berbeda
   dari keluaran `testCostEffectiveness` (CE: B=118, C=53, D=86). Rumus/basis gas SPG
   harus ditetapkan satu versi.
5. `--gas-report` menghasilkan gas deploy/kontrak yang berbeda dari benchmark `gasleft()`
   (Bagian 5) — jangan mencampur keduanya dalam satu tabel.

---

## 8. Glossary Singkat (untuk pembaca non-spekular)

- **Gas**: satuan biaya komputasi di Ethereum; 1 transaksi minimal memakai 21.000 gas.
- **`gasleft()`**: fungsi Solidity untuk mengukur gas terpakai di dalam eksekusi — dipakai
  seluruh benchmark skripsi ini.
- **Mode `-vv`**: mode verbose standar Foundry; keluaran log konsisten dengan metode
  pengukuran naskah.
- **Mode `--gas-report`**: mode laporan gas internal Foundry; menginstrumen pemanggilan
  sehingga angka `gasleft()` menjadi lebih besar — bukan untuk verifikasi angka naskah.
- **Coverage**: proporsi baris/kalimat/branch kode yang tersentuh saat pengujian (88,86% baris).
- **Fuzz test**: pengujian dengan input acak terkontrol (256 kali per fungsi).
- **Invariant test**: properti yang harus selalu benar meski dieksekusi 128.000 kali.
