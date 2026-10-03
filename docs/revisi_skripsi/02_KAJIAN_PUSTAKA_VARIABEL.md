# 02 — Kajian Pustaka & Peta Variabel

**Langkah:** 2 dari 6
**Status:** Selesai
**Tanggal:** Oktober 2026
**Fungsi dokumen:** Dekomposisi naskah menjadi struktur variabel + peta literatur yang seluruhnya dirujuk ke `DAFTAR_PUSTAKA.md` (sudah diverifikasi pada Langkah 1, lihat `01_VERIFIKASI_SITASI.md`).

---

## 1. Tujuan dokumen

Menjelaskan, bahasa sederhana, empat hal untuk pembaca non-spesialis:

1. **Apa yang diteliti** — empat tier bridge dan EIP-1153.
2. **Apa yang dimanipulasi** — variabel independen (VI1–VI5).
3. **Apa yang diukur** — variabel terikat (VD1–VD4).
4. **Mengapa penting** — lima fenomena nyata pemicu riset, peta literatur per variabel, dan *gap* yang dijawab.

---

## 2. Objek penelitian

### 2.1 Empat tier bridge (skenario perbandingan)

Semua tier memodelkan bridge dengan fungsi yang sama (`deposit`, `withdraw`, `swapETHForTokens`); yang berbeda adalah **cara mengamankannya** dan **konsekuensi gasnya**.

| Tier | Kontrak | Pola keamanan | Ciri gas | Peran dalam riset |
|------|---------|---------------|----------|-------------------|
| **A** | `UnoptimizedBridge` | Tidak ada guard; transfer ether **sebelum** pengurangan saldo | Baseline murah saat deploy, tetapi rentan reentrancy | Kontrol lemah (wajib ada untuk membuktikan metode bisa mendeteksi kerentanan) |
| **B** | `BridgeStaticOnly` | Pola **CEI** (Checks-Effects-Interactions): saldo dikurangi sebelum transfer | Hemat (variabel dikemas, deploy terkecil) | Menunjukkan keamanan statis berbiaya rendah |
| **C** | `VictimBridge` | Dinamis penuh: `txRecords[]` (array dinamis) + monitor eksternal `MonitorMock` | Mahal (SSTORE 22.100 gas per push) | Batas atas biaya keamanan dinamis |
| **D** | `LightweightBridge` | Single-slot `LastTx` + **guard inline EIP-1153** (`TSTORE`/`TLOAD`) + depth check | Ringan tetapi tetap dinamis | Kontribusi utama: kandidat keseimbangan gas–keamanan |

### 2.2 EIP-1153 (transient storage) dalam bahasa sederhana

- EVM punya dua jenis "penyimpanan": **permanen** (`SSTORE`/`SLOAD`, mahal dan bertahan selamanya) dan **sementara/transient** (`TSTORE`/`TLOAD`, hanya berlaku dalam satu transaksi dan otomatis kosong di akhir transaksi) [23][29].
- Dampaknya: penanda "saya sedang berada di dalam callback" bisa disimpan dengan biaya jauh lebih murah dan **otomatis ter-reset**, sehingga tidak perlu dibersihkan manual [31][32].
- Implementasi praktis: OpenZeppelin menyediakan `ReentrancyGuardTransient` [13]; perlu diingat bahwa ChainSecurity (2023) juga menemukan bahwa TSTORE membuat serangan reentrancy bergas makin murah — jadi transien storage adalah **pedang bermata dua**: murah untuk penjaga *dan* penyerang [39].

---

## 3. Variabel penelitian

### 3.1 Variabel Independen (apa yang dimanipulasi)

| Kode | Variabel | Level / nilai | Dasar di naskah |
|------|----------|---------------|-----------------|
| **VI1** | Arsitektur tier bridge | A, B, C, D | BAB3 §3.4.1 ("Bridge tier"); objek utama seluruh pengukuran |
| **VI2** | Tipe operasi | `deposit`, `withdraw`, `swap`, `deploy` | BAB3 §3.4.1 ("Tipe transaksi"); setiap operasi diukur 100 sampel |
| **VI3** | Skenario & kelas serangan | (a) reentrancy same-function, (b) cross-function, (c) consecutive 3×, (d) drain gaya The DAO, (e) call-spray ala Li.Fi, (f) MEV sandwich/frontrun | BAB3 §3.4.1 ("Tipe serangan"); konkretisasi pada test suite (lihat `03_BAB4_BUKTI_FOUNDRY.md`, `04_STUDI_KASUS_REPLIKASI.md`) |
| **VI4** | Mekanisme penyimpanan & penempatan guard | (A) tanpa guard; (B) CEI + packing; (C) array dinamis + monitor eksternal; (D) single-slot + `TSTORE/TLOAD` inline | Lapisan mekanisme di balik VI1 — dipakai untuk menjelaskan *mengapa* gas berbeda (BAB4 §4.2, §4.3.2) |
| **VI5** | Parameter early-warning & skala beban | `P_detect`, `lambda`, threshold penalty; ukuran pool 100 ETH/100.000 token; 100 sampel/operasi | BAB3 §3.4.2–§3.4.3; divariasikan pada `testPenalty_AtVariousScores`, `testMonitorParam_HigherLambda_MorePenalty` |

> Catatan pembacaan: VI1 adalah "paket" tier; VI4 adalah sudut pandang mekanisme di balik paket tersebut (analisis lintas-tier), VI5 adalah parameter di dalam komponen keamanan (monitor).

### 3.2 Variabel Terikat (apa yang diukur)

| Kode | Variabel | Cara diukur | Sumber bukti |
|------|----------|-------------|--------------|
| **VD1** | **Gas cost** | Rata-rata 100 sampel `gasleft()` per operasi + gas deploy + benchmark | `PRIMARY_DATA.md`, `docs/revisi_skripsi/03_BAB4_BUKTI_FOUNDRY.md` (mode `-vv`) |
| **VD2** | **Status keamanan reentrancy** | BERHASIL/DIBLOKIR per kelas serangan + profit penyerang (ETH) | Test suite (khususnya `code/test/CaseStudyRealWorld.t.sol`), tabel BAB4 §4.3.1 |
| **VD3** | **Dampak ekonomi serangan** | Penalty (ETH), skor anomali, ROI penyerang (untung/rugi %) | `code/test/EconomicDeterrenceTest.t.sol`, BAB4 §4.3.2–§4.3.3 |
| **VD4** | **Efektivitas verifikasi** | Jumlah test (225), cakupan kode (coverage 88,86% baris), konsistensi angka antar-dokumen | `docs/bukti/coverage.log`, laporan Langkah 6 |

### 3.3 Variabel Terkontrol (ringkas)

Solc 0.8.28, optimizer 200, EVM Cancun, block gas limit 30 juta, kondisi jaringan normal, pool 100 ETH/100.000 token (BAB3 §3.4.2). Kontrol ini memastikan perbedaan hasil berasal dari VI, bukan dari lingkungan [9][12].

---

## 4. Lima fenomena pemicu penelitian

| # | Fenomena | Insiden/rujukan nyata | Literatur | Terhubung ke |
|---|----------|----------------------|-----------|--------------|
| 1 | **Reentrancy klasik** — penyerang menarik dana berulang dari dalam callback | The DAO (2016) | [17][19][20][21][3][39] | VI3, VD2 |
| 2 | **Insiden bridge skala besar** — keamanan bridge jadi isu sentral ekosistem | Ronin 2022 ($620 jt, kompromi kunci), Wormhole 2022 ($320 jt, bypass signature), Nomad 2022 ($190 jt, konfigurasi kontrak) | [38][18][43] | Motivasi umum; dua di antaranya **di luar celah kontrak** (batasan dibahas di BAB5 §5.8 dan `04_STUDI_KASUS_REPLIKASI.md` §2) |
| 3 | **MEV sandwich/frontrunning** — nilai dicuri lewat pengaturan urutan transaksi | Flash Boys 2.0; kuantifikasi BEV | [8][15][33][42] | VI3(e), VD3 |
| 4 | **Beban biaya keamanan dinamis** — makin banyak cek/storage, makin mahal gas | Profiling gas Solidity; pemodelan memori EVM; studi gas proxy/diamond | [9][12][2][4] | VI4, VD1 |
| 5 | **Trade-off deteksi vs biaya** — monitor/deteksi bisa mahal dan bisa salah tuduh (false positive), sementara guard inline harus murah | Beacon reentrancy detection; deteksi presisi tool; auto-reset transient storage | [21][19][20][31] | VI5, VD3, VD4 |

---

## 5. Peta literatur per variabel

Seluruh nomor `[n]` merujuk ke `DAFTAR_PUSTAKA.md` (angka sama).

| Variabel | Literatur utama | Peran |
|----------|-----------------|-------|
| **VI1 — Tier arsitektur** | [9] Di Sorbo 2022; [4] Benedetti 2023; [22] GasAgent | Konteks pembanding tingkat optimasi/arsitektur |
| **VI2 — Tipe operasi** | [12] Lagouvardos 2020; [2] Albert 2021; [1] Uniswap V3 | Model operasi/EVM & sumber transaksi khas bridge/DEX |
| **VI3 — Kelas serangan** | [17] Samreen & Alalfi 2020; [21] Zheng 2023; [19][20] Wang 2024a/b; [46] Sereum 2019; [8][15] MEV; [18] ItyFuzz | Definisi kelas serangan & metodologi deteksi |
| **VI4 — Mekanisme guard** | [23] EIP-1153; [29] Solidity Blog 2024; [31] Zhang & Debono 2024; [32] EF Dencun 2024; [13] OZ; [3] Verichains; [39] ChainSecurity; [44] Solady | Bahan bakar teknis: transient storage, implementasi, risiko |
| **VI5 — Parameter EWS/beban** | [21] Zheng 2023 (beacon); [19] Wang 2024a (presisi deteksi); [16] Salzano 2026 (kerentanan menurut akademik vs developer) | Desain parameter & konteks kesalahan deteksi |
| **VD1 — Gas cost** | [9][12][2][4][22] | Metodologi pengukuran & baseline literatur |
| **VD2 — Keamanan reentrancy** | [17][21][19][20][46][39] | Kriteria blokir/izinkan & celah bayangan-bilah |
| **VD3 — Ekonomi serangan** | [8][15] (MEV); [21] (deteksi/penalty); [33][42] (mitigasi) | Penalty, ROI, false positive |
| **VD4 — Efektivitas verifikasi** | [47] Chen 2024 (invariant); [48] Pofcher & Ellul 2025 (deteksi kerentanan); [18] Shou 2023 (audit on-chain) | Praktik pengujian & verifikasi berbasis bukti |

---

## 6. Gap dan posisi kontribusi

**Gap 1 — Perbandingan gas bridge 4-tier dengan guard EIP-1153 inline.** Literatur gas bersifat umum lintas pola Solidity/proxy [9][12][4], dan studi dampak EIP-1153 bersifat lintas-aplikasi [31]. Belum ada kuantifikasi gas–keamanan empat arsitektur bridge pada skenario yang sama.

**Gap 2 — Harga keamanan per mekanisme, bukan per fitur.** Literatur reentrancy berfokus pada *deteksi* [17][19][20][21] atau *proteksi tunggal* [46]. Belum ada pembandingan biaya-blokir antara CEI, array-dinamis+monitor, dan TSTORE-inline pada fungsi bridge yang identik.

**Gap 3 — Verifikasi klaim cross-function.** Sebelum Langkah 5, tidak ada satu pun test cross-function di suite ini meski naskah memuat tabel hasilnya — klaim "Tier B exploitable" sama sekali tidak berbasis bukti. Kini diverifikasi dan BAB4 diperbaiki (`04_STUDI_KASUS_REPLIKASI.md` §5).

**Gap 4 — Konsistasi bukti.** Angka hasil tersebar di banyak dokumen dengan selisih yang tidak selalu dijelaskan (mis. skor keamanan, mode pengukuran gas). Langkah 6 menyusun laporan konsistensi (VD4).

**Pernyataan gap (ringkas):**
> Literatur menyediakan pemahaman terpisah tentang gas Solidity, deteksi reentrancy, dan EIP-1153; namun belum menyediakan perbandingan empiris empat arsitektur bridge yang mengukur secara bersamaan biaya gas (VD1), keefektifan blokir serangan (VD2), dan dampak ekonominya (VD3) — yang menjadi fokus penelitian ini.

---

## 7. Glossary

- **VI (Variabel Independen):** faktor yang sengaja diubah dalam eksperimen.
- **VD (Variabel Terikat):** hasil yang diukur sebagai akibat perubahan VI.
- **Tier:** tingkatan arsitektur bridge (A = paling dasar … D = kontribusi).
- **CEI:** urutan aman *Checks-Effects-Interactions* — cek dulu, ubah saldo, baru kirim ether.
- **EWS (*Early Warning System*):** sistem pemantau yang mendeteksi anomali (pola serangan) dan memberi penalti.
- **Transient storage:** penyimpanan yang hanya hidup selama satu transaksi (EIP-1153).
- **MEV:** nilai yang bisa diambil pembawa/penyusun transaksi dari kendali atas urutan transaksi.
- **Penalty:** denda otomatis pada penarikan yang terindikasi serangan.
- **ROI penyerang:** rasio keuntungan dikurangi biaya dibanding modal serangan.
- **Gap:** celah pengetahuan yang belum dijawab literatur.
- **Sampel (n = 100):** jumlah pengulangan pengukuran per operasi agar rata-rata stabil (CLT, BAB3 §3.4.3).

---

## 8. Relasi dengan dokumen lain

| Dokumen | Isi |
|---------|-----|
| `01_VERIFIKASI_SITASI.md` | Bukti seluruh nomor `[n]` di atas valid (Langkah 1) |
| `03_BAB4_BUKTI_FOUNDRY.md` | Bukti VD1–VD4 dari jalannya test (Langkah 4) |
| `04_STUDI_KASUS_REPLIKASI.md` | Bukti VI3 & VD2 dari replikasi serangan nyata (Langkah 5) |
| Langkah 6 (laporan konsistensi) | Sinkronisasi angka VD di seluruh naskah |
