# 04 — Studi Kasus Serangan Nyata: Replikasi Empiris

**Langkah:** 5 dari 6
**Status:** Selesai
**Tanggal:** Oktober 2026
**Bukti utama:** `code/test/CaseStudyRealWorld.t.sol` (9 test, 9 PASS), log `docs/bukti/casestudy_vvv.log`

---

## 1. Tujuan

Memastikan bahwa klaim keamanan terhadap serangan **nyata yang pernah terjadi** (bukan hanya skenario sintetis) benar-benar terverifikasi oleh test yang berjalan, bukan sekadar tertulis di naskah. Sebelum langkah ini, **tidak ada satu pun test cross-function di seluruh suite** — padahal BAB4 §4.3.1 memuat baris hasil cross-function.

---

## 2. Kasus yang direplikasi vs hanya dibahas

| Kasus | Status | Alasan |
|-------|--------|--------|
| **The DAO (2016)** — drain reentrancy | **DIREPLIKASI** di Tier A | Pola withdraw-kirim-duluan identik dengan `UnoptimizedBridge.withdraw` |
| Pola The DAO pada Tier B/C/D | **DIREPLIKASI** | Verifikasi blokir + profit ≤ 0 |
| **Cross-function reentrancy** | **DIVERIFIKASI** (4 tier × 3 aksi) | Sebelumnya tidak pernah diuji sama sekali |
| **Li.Fi (2024)** — abuse kontrol alur | **ANALOG direplikasi** sebagai *call spray* selama callback | Li.Fi asli membutuhkan layer arbitrary-call/kompromi relayer yang tidak ada di kontrak ini |
| Ronin (2022, $620 jt) | Hanya dibahas (BAB5 §5.8.3) | Serangan = kompromi private key validator, bukan kelemahan kontrak bridge |
| Wormhole (2022, $320 jt) | Hanya dibahas (BAB5 §5.8.4) | Serangan = bypass verifikasi signature; bridge ini tidak punya layer signature/validator |
| Nomad (2022, $190 jt) | Hanya dibahas (BAB2) | Serangan = kesalahan konfigurasi pembaruan kontrak (implementasi initializer) |

---

## 3. Metodologi

- **File test:** `code/test/CaseStudyRealWorld.t.sol` — kontrak penyerang didefinisikan **di dalam file test** (`CaseStudyAttacker`), `code/src/` tidak disentuh.
- **Dua gaya reentry:**
  - *Gaya The DAO*: panggilan `withdraw` langsung dari `receive()` (revert bubble) + loop drain — mereproduksi mekanisme asli 2016.
  - *Gaya penyerang modern*: reentry ditelan via low-level call (`(ok,) = br.call(...)`) — kegagalan dicatat tanpa membatalkan transaksi luar, sehingga profit diukur apa adanya.
- **Skema profit:** `profit() = saldo_akhir_penyerang − saldo_awal` (saldo awal **termasuk** dana serangan dari test), sehingga dana uji tidak pernah tercatat sebagai keuntungan.
- **Lingkungan:** Forge 1.7.1, solc 0.8.28, optimizer 200, EVM Cancun (sama dengan suite utama).

**Perintah reproduksi:**

```
forge test --match-path test/CaseStudyRealWorld.t.sol -vvv   # 9/9 PASS
forge test                                                    # 225/225 PASS (216 + 9 baru)
forge snapshot                                                # .gas-snapshot: 225 entri
```

---

## 4. Hasil empiris

### 4.1 The DAO (2016) pada Tier A — DRAIN TOTAL

Skema: dua pengguna menyetor 5 ETH (total 10 ETH); penyerang menyetor 1 ETH lalu menarik berulang selama callback (kedalaman 5), kemudian loop menguras sisa saldo.

| Metrik | Nilai |
|--------|-------|
| Saldo bridge sebelum | 10 ETH (dana korban) + 1 ETH (deposit penyerang) |
| Saldo bridge sesudah | **0 ETH (kuras total)** |
| Keuntungan penyerang | **+10 ETH** (dana korban; deposit sendiri kembali) |

→ Tier A **terkonfirmasi rentan** — ini baseline yang membuktikan metode test mampu mendeteksi kerentanan bila ada (bukan test yang selalu "lulus").

### 4.2 Serangan yang sama pada Tier B/C/D — DIBLOKIR

| Tier | Reentry dicoba? | Reentry berhasil? | Profit | Saldo bridge |
|------|-----------------|-------------------|--------|--------------|
| B (Static CEI) | Ya | **Tidak** (`InsufficientBalance`) | **0** | Tidak berubah |
| C (Victim/EWS) | Ya | **Tidak** (`InsufficientBalance`) | **0** | Tidak berubah |
| D (Lightweight) | Ya | **Tidak** (`InsufficientBalance`) | **0** | Tidak berubah |

### 4.3 Matriks cross-function (4 tier × 3 aksi selama callback withdraw)

```
Action      | TierA | TierB | TierC | TierD
withdraw    |    YES |    NO |    NO |    NO
deposit     |    YES |    YES |    YES |    YES
swap        |    YES |    YES |    YES |    NO
```

- **withdraw-reentry**: hanya Tier A yang mengizinkan (celah The DAO). B/C/D diblokir pola CEI (saldo sudah dikurangi sebelum transfer).
- **deposit selama callback**: diizinkan semua tier — **tidak berbahaya**, hanya menambah dana penyerang sendiri.
- **swap selama callback**: A/B/C mengizinkan (memang tidak ada guard lintas fungsi); **D memblokir** via depth check EIP-1153 (`ReentrancyDetected`).
- **Profit dari reentry withdraw: hanya Tier A > 0; B/C/D = 0** (test `test_CrossFunction_Profit_OnlyTierA`).

### 4.4 Depth guard Tier D terbukti bekerja (bukan sekadar CEI)

Skenario: penyerang punya kredit 2 ETH, menarik 1 ETH, lalu mencoba tarik 1 ETH lagi selama callback — **saldo masih tersisa**, sehingga lolos pemeriksaan CEI:

- Reentry berakhir: `ReentrancyDetected()` (depth check `TLOAD` slot 1 menangkap, test `test_TierD_DepthGuard_PartialWithdrawReentry`).

### 4.5 Analog Li.Fi (2024): call spray fungsi kritis selama callback

| Fungsi disemprot | Tier C | Tier D |
|------------------|--------|--------|
| `withdraw` | Diblokir (CEI) | Diblokir (CEI) |
| `deposit` | Berhasil¹ | Berhasil¹ |
| `swapETHForTokens` | Berhasil¹ | **Diblokir** (`ReentrancyDetected`) |
| `pause` | Diblokir (`NotAdmin`) | Diblokir (`NotAdmin`) |
| `monitor.updateParameters` | Diblokir (`NotAdmin`) | Diblokir (`NotAdmin`) |

¹ Berhasil tetapi **tanpa profit ETH** — hanya memindahkan dana/tukar milik penyerang sendiri (diverifikasi `assertLe(profit, 0)`).

**Kesimpulan:** fungsi kritis (penarikan, pause, parameter monitor) tidak dapat dieksploitasi lewat spray; celah yang tersisa pada C (swap/deposit tanpa guard) tidak memberi keuntungan ekonomi.

---

## 5. Dampak pada naskah — tindakan yang dilakukan

### 5.1 Diperbaiki (Langkah 5)

**`docs/BAB4_HASIL_PENELITIAN.md` §4.3.1:**

| Baris tabel | Sebelum | Sesudah (terverifikasi test) |
|-------------|---------|------------------------------|
| Cross-function — Tier B | BERHASIL | **DIBLOKIR** |
| Consecutive (3x) — Tier B | BERHASIL | **DIBLOKIR** |
| Paragraf penjelas | "Cross-function masih bisa mengeksploitasi Tier B" | Ditulis ulang sesuai hasil test (CEI memblokir semua reentry; deposit/swap lintas fungsi dieksekusi tapi profit 0; D memblokir via depth check) |
| Jumlah test (baris 5) | 216 test cases | **225 test cases** (216 + 9 studi kasus) |

Alasan perbaikan: baris "Cross-function B = BERHASIL" bertentangan bahkan dengan baris "Profit attacker B = 0 ETH" di tabel yang sama, dan tidak didukung test mana pun (suite sebelumnya tidak punya test cross-function sama sekali).

### 5.2 Daftar kerja Langkah 6 — klaim serupa di dokumen lain

Klaim "Tier B exploitable cross-function" masih ada di (belum diubah, menunggu sinkronisasi Langkah 6):

- `docs/COMPARATIVE_ANALYSIS.md:110-111` (baris Cross-function & Consecutive, kolom Tier B "BERHASIL")
- `docs/PRIMARY_DATA.md:115` (B "Exploitable" cross-function)
- `docs/SECURITY_IMPROVEMENT_PERCENTAGE.md:136` (B "Exploitable")
- `docs/SUMMARY_PENELITIAN.md:167` ("Cross-function reentrancy masih bisa mengeksploitasi")
- `docs/TIER_COMPARISON_ANALYSIS.md:243` (B "BERHASIL"/"Partial")

Temuan lain untuk Langkah 6:

- `docs/THREAT_MODEL.md:45` menyebut Ronin sebagai "Reentrancy pada validator set withdrawal" — bertentangan dengan BAB2/BAB5 yang benar (kompromi private key).
- Angka "216" di berbagai dokumen kini harus menjadi **225**.
- `docs/DAFTAR_PUSTAKA.md:91` masih memuat "Trail of Bits (2022). Wormhole Bridge Security Report" — BAB2 menggunakan "Wormhole Governors and Watchers (2023)" — perlu diseragamkan/ diverifikasi.

---

## 6. Bukti & reproduksi

| Artefak | Isi |
|---------|-----|
| `code/test/CaseStudyRealWorld.t.sol` | 9 test: DAO drain, same-attack B/C/D, matriks cross-function, profit, depth guard D, spray C & D |
| `docs/bukti/casestudy_vvv.log` | Output `-vvv` lengkap, 9/9 PASS |
| `forge test` (penuh) | **225 tests passed, 0 failed** (14 suite) |
| `code/.gas-snapshot` | 225 entri (dari 215 → 216 → 225) |
| `docs/BAB4_HASIL_PENELITIAN.md` | Tabel §4.3.1 & paragraf penjelas sudah disesuaikan |

---

## 7. Glossary

- **Reentrancy**: penyerang memanggil ulang fungsi bridge dari dalam callback (fungsi `receive`) sebelum transaksi luar selesai.
- **CEI (Checks-Effects-Interactions)**: pola mengurangi saldo (effect) **sebelum** mengirim ether (interaksi) — membuat reentry gagal dengan `InsufficientBalance`.
- **Cross-function reentrancy**: dari callback satu fungsi, penyerang memanggil fungsi **berbeda** (mis. `swap`/`deposit`).
- **Consecutive reentrancy**: upaya reentry berulang (mis. 3 kali berturut-turut) dalam satu rantai callback.
- **Call spray**: menyemprotkan banyak calldata fungsi berbeda selama callback (analog Li.Fi) untuk mencari fungsi yang bisa dieksekusi.
- **Depth check (EIP-1153)**: penanda `TSTORE/TLOAD` pada slot transient; jika `depth > 0` saat fungsi dimulai, transaksi dianggap reentrancy (`ReentrancyDetected`).
- **Profit**: selisih saldo ETH penyerang akhir vs awal (saldo awal mencakup dana uji — dana uji bukan keuntungan).
- **Bubble revert**: revert dari panggilan bersarang menerus ke atas dan membatalkan seluruh transaksi (gaya asli The DAO).
- **Swallow**: kegagalan panggilan bersarang ditelan dengan low-level call agar transaksi luar tetap selesai (gaya penyerang modern).
