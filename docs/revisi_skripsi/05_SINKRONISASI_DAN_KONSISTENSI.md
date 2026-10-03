# 05 — Laporan Sinkronisasi & Konsistensi Angka

**Langkah:** 6 dari 6
**Status:** Selesai (perbaikan sinkron + temuan dilaporkan)
**Tanggal:** Oktober 2026

---

## 1. Perintah verifikasi akhir

```
forge test                 → 225 tests passed, 0 failed (14 test suites, 9,85s)
forge snapshot             → .gas-snapshot 225 entri
forge test --summary       → tabel per-suite (lihat §3)
```

---

## 2. Tindakan sinkronisasi yang SUDAH dikerjakan

### 2.1 Jumlah test: 216 → 225 dan 13 → 14 suites

Alasan: penambahan `code/test/CaseStudyRealWorld.t.sol` (9 test studi kasus, Langkah 5).

| File | Perubahan |
|------|-----------|
| `BAB1_PENDAHULUAN.md:41` | 216 → 225 test cases |
| `BAB3_METODOLOGI.md:532` | "225 tes di 14 test suites" |
| `BAB4_HASIL_PENELITIAN.md:5` | "225 test cases" |
| `BAB5_PEMBAHASAN.md:605, 692` | 216 → 225 tests |
| `BAB6_PENUTUP.md:5, 63, 87, 99` | 216 → 225; 13 → 14 suites |
| `COMPARATIVE_ANALYSIS.md:140, 152` | 225/225 pass; 225 tests |
| `PRIMARY_DATA.md:3, 15, 16, 17, 220` | 225 tests; 14 suites |
| `SECURITY_IMPROVEMENT_PERCENTAGE.md §5.1` | baris `CaseStudyRealWorld 9` ditambahkan; TOTAL 216 → 225 |
| `SUMMARY_PENELITIAN.md:72` | 225 test cases |
| `TIER_COMPARISON_ANALYSIS.md:56` | 225 Tests |
| `LIMITATIONS.md:20, 237` | 86 → 225 tests |
| `ARCHITECTURE.md:331`, `IMPLEMENTATION_CHECKLIST.md:89` | 86 → 225 tests |
| `docs/sempro/EVIDENCE_TEST.md` (9, 12, 226, 382, 394, 436) | 216/13 → 225/14; runtime 80,70s → 9,85s sesuai run terkini |

### 2.2 Klaim "Tier B exploitable cross-function" dibetulkan

Hasil test Langkah 5 (`04_STUDI_KASUS_REPLIKASI.md`): reentry withdraw lintas fungsi **diblokir B/C/D (profit 0)**; hanya Tier A yang menguntungkan.

| File | Tindakan |
|------|----------|
| `BAB4_HASIL_PENELITIAN.md §4.3.1` | Baris Cross-function & Consecutive kolom B: BERHASIL → **DIBLOKIR**; paragraf penjelas ditulis ulang |
| `SECURITY_IMPROVEMENT_PERCENTAGE.md:136` | B: ❌ Exploitable → ✅ Blocked |
| `COMPARATIVE_ANALYSIS.md:110-111` | B: ❌ BERHASIL → ✅ CEI |
| `TIER_COMPARISON_ANALYSIS.md:243` | B: ⚠️ Partial → ✅ CEI |
| `SUMMARY_PENELITIAN.md:166-167` | Prose kelemahan B ditulis ulang (CEI memblokir; deposit/swap tetap bisa dipanggil saat callback tanpa profit) |
| `PRIMARY_DATA.md:115-116` | Tabel hasil serangan: B `❌ Exploitable`/`❌` → `✅ Blocked`/`✅ All blocked` (sesuai `assertFalse(wB, ...CEI)`) |
| `TIER_COMPARISON_ANALYSIS.md:100, 105` | "CEI bisa gagal di cross-function" / "CEI hanya single-function" → CEI memblokir reentry withdraw (termasuk lintas fungsi, profit 0) tanpa guard lintas fungsi khusus |
| `BAB5_PEMBAHASAN.md:95` | "CEI hanya melindungi single-function" → CEI memblokir reentry withdraw apa pun bentuknya; deposit/swap selama callback tetap berjalan tanpa guard tersendiri |
| `THREAT_MODEL.md:45` | Ronin diklarifikasi: kompromi private key validator (bukan reentrancy) |
| Footnote semantik (kehadiran fitur vs hasil serangan) | Ditambahkan di bawah matriks `BAB3 §3.6.1`, `BAB5:91`, `SUMMARY:292`, `SECURITY §2:37` — skor B 2/8 & 4/8 tetap (tanpa perubahan persentase), dengan rujukan BAB4 §4.3.1 |
| Sel matriks BAB3:409-416 & BAB5:83-90 | 28 sel negatif rusak (`U+FFFD,` → tampil `?,`) dipulihkan ke `✗` (pasangan `✓` sudah benar) |

### 2.3 Sisa Langkah 1 (sitasi)

`LITERATURE_REVIEW.md` (7 baris), `DAFTAR_PUSTAKA.md:91`, `TIER_COMPARISON_ANALYSIS.md` daftar pustaka (entri fiktif "Benedetti EIP-1153" → ChainSecurity 2023; tahun EIP-1153 2018, EIP-4844 2022), `COMPARATIVE_ANALYSIS.md:184-185`, `SECURITY_IMPROVEMENT_PERCENTAGE.md:181` (tahun EIP diseragamkan).

---

## 3. Ringkasan per-suite (bukti `forge test --summary`)

| Test Suite | Passed |
|------------|--------|
| CaseStudyRealWorld | **9 (baru)** |
| CostAnalysisTest | 9 |
| EIP1153Benchmark | 7 |
| EconomicDeterrenceTest | 25 |
| EdgeCaseTest | 41 |
| FuzzTest | 8 |
| GasStatsTest | 3 |
| InvariantTest | 4 |
| MEVSimulationTest | 25 |
| MultiContractTest | 14 |
| OZGuardComparison | 1 |
| SecurityComparisonTest | 6 |
| TierComparisonTest | 50 |
| VictimBridgeSecurityTest | 23 |
| **TOTAL** | **225 — 0 gagal** |

---

## 4. Temuan ketidakkonsistenan — DILAPORKAN (belum diubah, butuh keputusan penyunting)

### 4.1 DUA VARIAN SKOR KEAMANAN (temuan terbesar)

**Varian X — dikodekan di test** (`CostAnalysisTest.t.sol:102-105`: `scoreA=0, scoreB=4, scoreC=8, scoreD=7`), dipakai oleh: `BAB4` (§SPG), `SECURITY_IMPROVEMENT_PERCENTAGE`, `COMPARATIVE_ANALYSIS`, `TIER_COMPARISON_ANALYSIS`.

**Varian Y — dipakai narasi**: `BAB3:27-28 & :417`, `BAB5 §5.2.1` ("Tier D 8/8"), `BAB6:25` ("dari 2/8 menjadi 8/8 = 300%"), `SUMMARY_PENELITIAN:285-292, 340`.

| Sumber | A | B | C | D | Klaim peningkatan D vs B |
|--------|---|---|---|---|-----|
| Test (`CostAnalysisTest`) | 0/8 | **4/8** | 8/8 | **7/8** | (7−4)/8 = 37,5%; relatif 75% |
| BAB5/BAB6/BAB3/SUMMARY | 0/8 | **2/8** | 8/8 | **8/8** | (8−2)/2 = **300%** |
| `SUMMARY:340` | — | 2/8 | 8/8 | 8/8 | **"+75% dari Tier B (2/8 → 8/8)"** — campur kedua varian; salah secara aritmetika |

**Selain itu:**
- `SECURITY_IMPROVEMENT_PERCENTAGE.md §2`: baris Tier D menampilkan 8 tanda ✅ tetapi TOTAL menulis **7/8** (penjumlahan baris tidak cocok dengan total; test memakai 7).
- `SUMMARY:170` & `BAB5:342`: "Tier B 25% keamanan" — tidak konsisten dengan 4/8 (50%) maupun 2/8 (25% hanya cocok dengan varian Y untuk B).
- **Rekomendasi**: pilih SATU varian (disarankan **varian X = hasil test**, karena dikodekan dan dapat dijalankan ulang), lalu seragamkan BAB3/BAB5/BAB6/SUMMARY + perbaiki persentase turunannya (300%/75%/25%).

### 4.2 TIGA VARIAN SPG (Security Points per Gas)

| Sumber | Formula input | A | B | C | D |
|--------|---------------|---|---|---|-----|
| `BAB4:101-104`, `SECURITY §4.1`, `TIER:263-266` | skor ×1e6 / **mean** gas deposit (angka GAS_DATA lama: 31.412 / 31.427 / 122.769 / 34.156) | 0 | **127** | 65 | **205** |
| `BAB5:153-156`, `BAB6:33-36`, `SUMMARY:298-301` | skor 8 / mean gas (varian Y) | 0 | ? | 65,2 | **220,1** |
| Test `testCostEffectiveness` (dijalankan ulang) | skor ×1e6 / **MAX** gas deposit (33.846 / 150.753 / 80.945) | 0 | **118** | 53 | **86** |

Catatan:
- Test memakai **maksimum** (bukan mean) → hasil CE berbeda dari semua tabel naskah.
- Output test: `Ranking: D > B > C > A (higher CE = better)` — **bertentangan dengan angkanya sendiri** (B=118 > D=86).
- **Rekomendasi**: sepakati satu formula (skor varian X + gas mean + mode `-vv`) dan samakan test dengan naskah, atau dokumentasikan dua formula secara eksplisit.

### 4.3 MODE PENGUKURAN GAS (sudah didokumentasikan di `03_BAB4_BUKTI_FOUNDRY.md` §7.1)

- `forge test -vv` (metode `gasleft()`) = mode yang mereproduksi angka naskah; `--gas-report` menginstrumen eksekusi → **20–27% lebih tinggi**. Jangan campur dalam satu tabel.
- Deploy Tier D: **736.064** (klaim naskah) vs **752.687** (run `-vv` terkini) vs **861.799** (`--gas-report`) → selisih 2,3% (naskah vs run terkini) perlu dijelaskan atau diperbarui.
- Mean deposit run terkini vs tabel naskah (GAS_DATA lama `code/scripts/tier_analysis.py` commit `b8ad6fb`): A 31.307 vs 31.412; B 31.369 vs 31.427; C 122.140 vs 122.769; D 33.027 vs 34.156 (selisih 0,2–3,3% — run historis vs run sekarang, metode sama).

### 4.4 Label mekanisme pada tabel perbandingan

- `COMPARATIVE_ANALYSIS.md:109-111` dan `TIER_COMPARISON_ANALYSIS.md:242-243`: kolom **Tier C** berlabel "EIP-1153" — padahal C memakai array dinamis + monitor eksternal (EIP-1153 inline hanya di **Tier D**). Hasil (DIBLOKIR) benar, label mekanismenya keliru → koreksi jika penyuntingan lanjutan.
- Matriks fitur `BAB3:410-411`, `BAB5:84-85`, `SUMMARY:285-286`, `SECURITY §2 baris 2`: B tetap ✗/❌ (0 poin) untuk cross-function/consecutive — **keputusan diterapkan**: dipertahankan sebagai semantik *kehadiran fitur* (B tidak punya guard khusus) + **footnote ditambahkan** di keempat matriks yang merujuk ke hasil serangan BAB4 §4.3.1 (diblokir CEI, profit 0). Persentase §3–§4 tidak berubah.

### 4.5 Lain-lain

- **API Key terekspos**: `BAB3_METODOLOGI.md:483` memuat API key Etherscan (`HXVGEWVKM3EZZ6X334B7TUMC1DDZU4HXHM`). **HARUS dirotasi** dan dihapus/di-redact dari naskah sebelum publikasi.
- `docs/DAFTAR_PUSTAKA.md:11` (Benedetti) tidak mencantumkan tahun; `BAB2:426` memakai 2023 (arXiv:2312) — disarankan tambahkan (2023).
- File di luar scope (`docs/sempro/*` selain `EVIDENCE_TEST.md`, `journal/`, `revisi_jurnal/`) masih memuat angka lama 216/86 — sengaja tidak disentuh sesuai kesepakatan scope.
- `docs/CODEBASE_IMPROVEMENT_PLAN.md` ada tetapi tidak memuat rencana 6 langkah (rencana berasal dari sesi percakapan).

### 4.6 Karakter rusak (mojibake) di rumus & tabel — BELUM diperbaiki

- Repo di **HEAD sudah rusak** sebelum sesi ini: sel tabel negatif berisi mojibake `Ô£,` dan rumus berisi karakter kotak `├,`/`╛╗` (sisa konversi encoding lama). Sesi sebelumnya mengganti sebagian dengan `U+FFFD` (tampil `?`).
- **Sudah diperbaiki**: 28 sel matriks fitur BAB3/BAB5 → `✗` (pasangan `✓` sudah benar).
- **BELUM (butuh rekonstruksi manual — jangan dicetak sebelum diperbaiki)**: ±126 `U+FFFD` tersisa di 14 file, mayoritas di rumus. Berdasarkan semantik, hampir semua adalah `×` (perkalian): `SPG = (Skor/Gas) × 1.000.000` (BAB3:394, BAB5:148/153), `SLOAD × 2`, `p-value 2,25 × 10⁻²²²` (BAB5:288/295), `Penalty = amount × (η × P_detect/…)` (BAB3:157, BAB5:474), `C_calldata = beff_bytes × 16 × L1_fee` (BAB3:167-170), `U(a) = … × Profit − … × Penalty` (BAB3:197-198). **Hati-hati**: posisi lain bisa jadi `η`, `−`, atau `≥` — verifikasi satu per satu per rumus, jangan replace massal. Sebaran: METHODOLOGY 40, BAB3 20, BAB2 16, BAB5 8, SECURITY 10, LIMITATIONS 5, PRIMARY_DATA 6, BAB4/BAB6 4, SUMMARY 5, TIER 3, BAB1/THREAT 2, COMPARATIVE 1.

### 4.7 Bonus: ranking printout test CE

`testCostEffectiveness` mencetak `Ranking: D > B > C > A` padahal angkanya sendiri B=118 > D=86 — teks ranking tampak hardcode dan salah urut (terkait §4.2).

---

## 5. Checklist penutup Langkah 6

| Item | Status |
|------|--------|
| Re-count test → semua dokumen in-scope menyebut 225/14 | ✅ |
| `code/.gas-snapshot` 225 entri | ✅ |
| `EVIDENCE_TEST.md` sinkron | ✅ |
| Klaim B cross-function (kualitatif) dibetulkan | ✅ |
| `PRIMARY_DATA:115-116` disesuaikan hasil test | ✅ |
| Footnote semantik di 4 matriks fitur | ✅ |
| Sel matriks BAB3/BAB5 dipulihkan ke `✗` | ✅ |
| Sitasi sisa LITERATURE_REVIEW/DAFTAR/EIP years | ✅ |
| Temuan skor/SPG/gas didokumentasikan (§4) | ✅ |
| Temuan mojibake rumus didokumentasikan (§4.6) | ✅ |
| API key dilaporkan ke pemilik repo | ✅ (dilaporkan pada sesi) |
