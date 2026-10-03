# 01 — VERIFIKASI SITASI

> Status: **SELESAI** (Langkah 1 dari Rencana Eksekusi Lengkap)
> Metode: web search per entri (≥2 pencarian untuk status FIKTIF), cokotkan ke sumber otoritatif (arXiv, ACM DL, IEEE Xplore, Springer, docs resmi).
> Cakupan: `DAFTAR_PUSTAKA.md` (45 entri, bukan 44) + seluruh sitasi inline author–year di BAB 1–BAB 6.

## Ringkasan Skor

| Status | Jumlah | Keterangan |
|---|---|---|
| TERVERIFIKASI | 16 | Judul + penulis benar, langsung dapat dipakai |
| KOREKSI | 25 | Nyata, tapi tahun/venue/judul salah — sudah diberi bentuk koreksi |
| FIKTIF | 4 | Tidak ditemukan setelah ≥2 pencarian — **wajib diganti** |

**Skor entri daftar pustaka: 16 terverifikasi / 25 koreksi / 4 fiktif (45 total).**

## Tabel 1 — DAFTAR_PUSTAKA.md

| # | Entri (ringkas) | Status | Koreksi / Catatan |
|---|---|---|---|
| [1] | Adams et al. (2021) Uniswap V3 Core | TERVERIFIKASI | Whitepaper Mar 2021 (Adams, Zinsmeister, Salem, Keefer, Robinson) |
| [2] | Albert et al., *Running on Fumes*, PACMPL | KOREKSI | VECoS 2019, LNCS 11847, hlm. 63–78, Springer (arXiv:1811.10403) — bukan PACMPL |
| [3] | Benedetti et al. (2024) *Gas Cost Analysis of EIP-1153* | **FIKTIF** | Ganti: Zhang & Debono (2024) Dedaub [31], atau Chainsecurity "TSTORE Low Gas Reentrancy" (2023) |
| [4] | Benedetti, Henry & Tucci-Piergiovanni, Proxy vs Diamond | KOREKSI | Tambah (2023), arXiv:2312.08945 |
| [5] | Buterin (2014) Ethereum Whitepaper | TERVERIFIKASI | — |
| [6] | Buterin (2021) An Incomplete Guide to Rollups | TERVERIFIKASI | — |
| [7] | Casale-Brunet & Mattavelli, dataflow | KOREKSI | Tambah (2023), arXiv:2309.17200; "Blockchain Research Lab" bukan venue |
| [8] | Daian et al. (2020) Flash Boys 2.0 | TERVERIFIKASI | — |
| [9] | Di Sorbo et al. (2022) Profiling Gas Consumption | KOREKSI | *Journal of Systems and Software*, vol. 186, art. 111193, 2022 (Sannio = afiliasi) |
| [10] | Ethereum Foundation (2022) Rollups docs | TERVERIFIKASI | ethereum.org/developers/docs/scaling/ |
| [11] | Ethereum Foundation (2024) "Blob Fee Market" | KOREKSI | Tidak ada halaman berjudul itu → ethereum.org/roadmap/danksharding/ |
| [12] | Lagouvardos et al. (2020) Precise Static Modeling | TERVERIFIKASI | PACMPL 4(OOPSLA) |
| [13] | OpenZeppelin (2024) "Transient Storage Security Model" | **FIKTIF** | Ganti: OZ *Web3 Security Auditor's 2024 Rewind* (2025-02-04) + dok `ReentrancyGuardTransient` v5.1 |
| [14] | Park et al., *Impact of EIP-4844* | KOREKSI | arXiv:2405.03183 (**2024**); terbit IEEE Trans. Network Science & Engineering |
| [15] | Qin et al. (2021) Quantifying BEV | TERVERIFIKASI | arXiv:2101.09515 |
| [16] | Salzano et al. (2026) Bridging the gap, EMSE | TERVERIFIKASI | — |
| [17] | Samreen & Alalfi (2020) Reentrancy | KOREKSI | Venue = **IEEE IWBOSE 2020**, bukan ICSME |
| [18] | Shou et al. (2023) ItyFuzz | KOREKSI | Judul: *ItyFuzz: Snapshot-Based Fuzzer for Smart Contract*, ISSTA 2023, hlm. 322–333, DOI 10.1145/3597926.3598059 |
| [19] | Wang et al. (2024a) Unity is Strength | KOREKSI | Venue = IEEE Trans. Software Engineering (2025), DOI 10.1109/TSE.2024.3427321 |
| [20] | Wang et al. (2024b) SliSE | KOREKSI | Venue = Proc. ACM Softw. Eng. 1(FSE), Art. 8, hlm. 161–181, 2024, DOI 10.1145/3643734 |
| [21] | Zheng et al. (2023) Turn the Rudder, IEEE TSE | KOREKSI | Venue = **ICSE 2023**, hlm. 295–306, DOI 10.1109/ICSE48619.2023.00036 |
| [22] | Zheng et al., GasAgent | KOREKSI | Tambah (**2025**), arXiv:2507.15761 |
| [23] | EIP-1153 (2021) Transient Storage Opcodes | KOREKSI | Dibuat **2018-06-15**, Final 2023 — 2021 salah |
| [24] | EIP-1967 (2020) Proxy Storage Slots | KOREKSI | Dibuat **2019-04-24** (Palladino, Giordano, Croubois) |
| [25] | EIP-4844 (2023) Shard Blob Transactions | KOREKSI | Dibuat **2022-02-25** (aktivasi Dencun Mar 2024) |
| [26] | Ethereum StackExchange (2023) "Storage Layout" | KOREKSI | Tidak ada — pakai sumber kanonik: Solidity docs, *Layout of State Variables in Storage* |
| [27] | Solidity Documentation (2023) "Unchecked Blocks" | KOREKSI | Bagian resmi: *Checked or Unchecked Arithmetic* |
| [28] | Solidity 0.8.4 (2021) Custom Errors | TERVERIFIKASI | 0.8.4 (2021-04-27) |
| [29] | Solidity Blog (2024) Transient Storage | TERVERIFIKASI | Judul asli: *Transient Storage Opcodes in Solidity 0.8.24* (2024-01-26) |
| [30] | Ethereum Magicians (2018) EIP-1153 thread | TERVERIFIKASI | Thread #553 |
| [31] | Zhang & Debono (2024) Dedaub impact study | TERVERIFIKASI | — |
| [32] | Paradigm (2023) "EIP-1153 Deep Dive" | **FIKTIF** | Ganti: Dedaub (2024) [31]; Chainsecurity (2023); Consensys *Ethereum Evolved: Dencun Pt. 4* (2024) |
| [33] | Flashbots (2021) "MEV Research" | KOREKSI | Tidak ada halaman itu → flashbots.net (Research) / docs.flashbots.net |
| [34] | Hop Protocol (2024) docs | KOREKSI | Dokumen kini = docs.hop.exchange |
| [35] | LayerZero, Stargate Finance Docs | TERVERIFIKASI | docs.layerzero.network/v2/... |
| [36] | Optimism (2024) "Blob Integration Guide" | KOREKSI | Halaman nyata: *Using Blobs* — docs.optimism.io/chain-operators/guides/features/blobs |
| [37] | StarkWare (2023) StarkNet Documentation | KOREKSI | Docs di docs.starknet.io (starkware.co = situs perusahaan) |
| [38] | Trail of Bits (2022) "Wormhole Report" | KOREKSI | *Wormhole Governors and Watchers*, Mar 2023 — trailofbits.com/library/wormhole-governors-and-watchers |
| [39] | Trail of Bits (2024) "EIP-1153 Security Assessment" | **FIKTIF** | Ganti: Dedaub (2024) [31] atau Chainsecurity TSTORE post (2023) |
| [40] | Uniswap V3 (2021) TWAP Oracle | TERVERIFIKASI | developers.uniswap.org *Price Oracles* + whitepaper §5 |
| [41] | zkSync (2024) Era Architecture | KOREKSI | docs.zksync.io |
| [42] | CoW Protocol, Batch Auctions | KOREKSI | *Fair Combinatorial Batch Auction* — docs.cow.fi |
| [43] | Rekt.news (2024) "Top DeFi Hacks" | KOREKSI | Sumber nyata: *Leaderboard*, rekt.news/leaderboard |
| [44] | Solady (2023) "TransientStorageLock" | KOREKSI | Penulis = **Vectorized**; kutip `ReentrancyGuardTransient.sol` / `LibTransient.sol` |
| [45] | Antonopoulos et al. (2018) Mastering Ethereum | TERVERIFIKASI | + Gavin Wood, O'Reilly, ISBN 9781491971932 |

## Tabel 2 — Sitasi inline BAB 1–6

| Sitasi (sebagaimana tertulis) | Lokasi | Status | Bentuk koreksi |
|---|---|---|---|
| Salzano et al. (2026) | BAB1, BAB2 | TERVERIFIKASI | — |
| Daian et al. (2020) | BAB1 | TERVERIFIKASI | — |
| Qin et al. (2021) | BAB1, BAB2 | TERVERIFIKASI | — |
| Buterin (2014/2021), EF (2022), Antonopoulos (2018) | BAB1–2 | TERVERIFIKASI | — |
| Lagouvardos et al. (2024) | BAB1:41, BAB5:692, BAB4:5 | KOREKSI | → **2020** (konsisten dengan [12]) |
| Di Sorbo et al. (2021) | BAB1 | KOREKSI | → **2022** |
| Pofcher & Ellul (2025) | BAB1, BAB5:605/692 | TERVERIFIKASI | Nyata (arXiv:2505.19059) — **belum ada di DAFTAR_PUSTAKA, tambahkan** |
| Zheng et al. (2025) GasAgent | BAB1, BAB5 | TERVERIFIKASI | Cocok dengan [22]; pastikan tahun 2025 di bibliografi |
| Wang et al. (2024) SliSE | BAB1 | TERVERIFIKASI | Kutip sebagai FSE 2024 |
| Casale-Brunet (2024) | BAB1, BAB4:5 | KOREKSI | → **2023** (arXiv:2309.17200) |
| Park et al. (2025) | BAB1 | KOREKSI | → **2024** (arXiv:2405.03183) |
| Samreen & Alalfi (2020) | BAB1, BAB4:54 | KOREKSI | Venue → IEEE IWBOSE 2020 |
| Shou et al. (2023) | BAB1, BAB4:5, BAB5:352/605/692 | KOREKSI | Judul → *Snapshot-Based Fuzzer for Smart Contract* |
| Zheng et al. (2023) Turn the Rudder | BAB1, BAB4:54, BAB5:352 | KOREKSI | Venue → ICSE 2023 |
| Nassirzadeh et al. (2023) | BAB1:37, BAB4:67, BAB5:692 | KOREKSI | Judul "Gas-based DoS Attacks, IEEE TDSC" **tidak ada** → nyata: *Gas Gauge: A Static Analysis Tool for Detecting Out-of-Gas Vulnerabilities in Smart Contracts* (MARBLE 2022 / LNOR 2023, hlm. 143–167). **Mismatch klaim**: dipakai untuk rumus penalti MEV |
| Zhou et al. (2026) | BAB1:39 | KOREKSI | Judul nyata: *Towards Compositional Generalization in LLMs for Smart Contract Security: A Case Study on Reentrancy Vulnerabilities*, arXiv:2601.06914. **Mismatch klaim**: dipakai untuk Dynamic Rollup Submission Engine |
| EIP-1153 (2021) | BAB1, BAB5 | KOREKSI | → 2018 (dibuat) / 2023 (final) |
| OpenZeppelin (2023) | BAB1 | KOREKSI | Terlalu umum — sebutkan dokumen persis (lihat [13]) |
| Feng et al. (2023) "Survey on Bug Search, ACM CSUR" | BAB3:223, BAB5 | KOREKSI | Tidak ada → nyata: Feng et al. (2019) *Bug Searching in Smart Contract*, arXiv:1905.00799 |
| Rodler et al. (2023) | BAB5:143 | TERVERIFIKASI | = EF/CF (EuroS&P 2023, arXiv:2304.06341) — cek kesesuaian klaim (metrik SPG) |
| Consensys (2024) | BAB5:123 | TERVERIFIKASI | *Ethereum Evolved: Dencun Upgrade Part 4* — belum ada di DAFTAR_PUSTAKA |
| Zhang & Debono (2024) | via [31] | TERVERIFIKASI | — |
| **Rodler et al. (2021)** "Ethereum Function Clustering" | BAB4:67, BAB5 | **FIKTIF** | Tak ada paper 2021 → ganti Sereum (Rodler et al., NDSS 2019) atau EF/CF (Rodler et al., EuroS&P 2023) sesuai klaim |
| **Zhang et al. (2022)** "Smart Contract Test Generation, IEEE TSE" | BAB1:43, BAB3:13/462, BAB5 | **FIKTIF** | Ganti: Olsthoorn et al. (2022) SynTest-Solidity; Jiang et al. (2018) ContractFuzzer; atau Chen et al. (2024) invariant testing (FSE) |
| **Li et al. (2025)** "Metamorphic Testing, IEEE TSE" | BAB1:37/43, BAB5 | **FIKTIF** | Terdekat: Jiahao Li et al., arXiv:2303.03179 (2023). **Mismatch klaim**: juga dipakai untuk rumus penalti MEV |
| **Wang et al. (2026)** "Reentrancy + Program Slicing, IEEE TSE" | BAB1:28, BAB5 | **FIKTIF** | Ganti: SliSE (Wang et al., FSE 2024); klaim blob → *A First Look at Ethereum Blob Revolution* (arXiv:2411.03892) |
| Benedetti et al. (2024) | BAB1:15, BAB2, BAB4:5 | **FIKTIF** | = [3]; ganti Dedaub 2024 / Chainsecurity 2023 |
| `(Zheng et al., jurnal_18)` | BAB2:125, BAB2:402 | Placeholder rusak | → (Zheng et al., 2025) |
| Narrative: `Bits (2024/2022)`, `Protocol (2024)`, `Analytics (2024)`, `Finance (2024)`, `Bridge (2022)`, `Spearbit (2023)`, `Foundation (2022)` | BAB2, BAB4, BAB5 | KOREKSI (vague) | Tanpa nama depan/singkatan — beri penulis/judul nyata atau jadikan entri bibliografi |

## TOP RISIKO (perbaikan berurutan prioritas)

1. **4 entri FIKTIF di DAFTAR_PUSTAKA** — [3] Benedetti gas-cost, [13] OZ "Transient Storage Security Model", [32] Paradigm "Deep Dive", [39] Trail of Bits "EIP-1153 Assessment". Keempatnya adalah penyangga utama tesis EIP-1153 — **paling mencolok jika diperiksa penguji**.
2. **Sitasi inline FIKTIF**: `Zhang et al. 2022`, `Li et al. 2025`, `Wang etal 2026`, `Rodler et al. 2021` — berulang di BAB1/3/4/5; masing-masing sudah punya pengganti nyata.
3. **Placeholder rusak** `jurnal_18` di BAB2:125 dan BAB2:402 — akan tampil mencolok di PDF.
4. **Mismatch klaim–sumber**: Nassirzadeh 2023 & Li 2025 untuk rumus penalti MEV (BAB1:37); Zhou 2026 untuk rollup engine (BAB1:39).
5. **Venue salah pada referensi unggulan**: [21] Turn the Rudder (ICSE, bukan TSE), [17] Samreen (IWBOSE, bukan ICSME), [2] Running on Fumes (VECoS, bukan PACMPL), [18] ItyFuzz judul salah — perbaikan mudah, visibilitas tinggi.
6. **Daftar referensi mini per-bab** (BAB2:416+, BAB3:566+, BAB4:222+, BAB5:696+, BAB6:159+) bertentangan dengan DAFTAR_PUSTAKA — selaraskan atau hapus.
7. **Entri hilang** untuk sitasi yang ada: Pofcher & Ellul 2025, Consensys 2024, Dedaub via "Debono 2024", plus string vague `Bits/Protocol/Analytics/Finance/Bridge/Spearbit`.

## Status tindakan di naskah

- ✅ 4 entri FIKTIF DAFTAR_PUSTAKA diganti referensi nyata (dikerjakan bersama Langkah 1).
- ✅ Placeholder `jurnal_18` di BAB2 diperbaiki.
- ✅ Koreksi tahun inline massal (215→216, Lagouvardos 2020, Casale-Brunet 2023, Park 2024) dikerjakan bersama Langkah 1 & 3.
- ⏳ Koreksi venue/judul per entri (Tabel 1, kolom KOREKSI) & mismatch klaim — pilih mana yang dieksekusi penuh, mana yang cukup dicatat di dokumen ini.
