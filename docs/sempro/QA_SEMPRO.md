# PREDIKSI PERTANYAAN & JAWABAN SEMINAR PROPOSAL

## Kategori A: Pertanyaan Umum (Dosen Belum Awam)

### 1. Apa itu blockchain?

**Jawaban:** Blockchain adalah buku besar digital terdistribusi yang mencatat semua transaksi secara transparan dan tidak bisa diubah. Semua peserta jaringan bisa melihat data yang sama tanpa memerlukan perantara.

### 2. Apa itu smart contract?

**Jawaban:** Smart contract adalah kontrak otomatis berupa kode komputer yang dieksekusi ketika kondisi yang ditentukan terpenuhi. Tidak memerlukan perantara untuk menjalankannya.

### 3. Apa itu DeFi?

**Jawaban:** DeFi adalah sistem keuangan yang beroperasi tanpa bank atau lembaga keuangan konvensional. Semua transaksi dilakukan langsung antar pengguna melalui smart contract.

### 4. Apa itu bridge?

**Jawaban:** Bridge adalah jembatan penghubung antar blockchain. Seperti jembatan penghubung antardesa yang memungkinkan penduduk berpindah dari satu desa ke desa lain, bridge memungkinkan transfer aset dari satu jaringan ke jaringan lainnya.

### 5. Kenapa bridge penting?

**Jawaban:** Karena banyak blockchain yang tidak saling terhubung secara native. Tanpa bridge, aset di satu blockchain tidak bisa dipindahkan ke blockchain lain.

### 6. Apa itu gas?

**Jawaban:** Gas adalah biaya transaksi di Ethereum. Setiap operasi di blockchain membutuhkan biaya yang diukur dalam satuan gas.

### 7. Apa itu reentrancy?

**Jawaban:** Reentrancy adalah serangan di mana penyerang memanggil fungsi withdraw secara berulang kali sebelum saldo benar-benar diperbarui. Bayangkan seperti orang yang mondar-mandir di pintu keluar supermarket, mengambil barang berkali-kali sebelum sempat membayar.

### 8. Apa itu MEV?

**Jawaban:** MEV adalah Maximum Extractable Value, yaitu keuntungan yang bisa didapat dari manipulasi urutan transaksi. Analoginya seperti bot yang berdiri di antara transaksi Anda dan tujuannya, lalu memanfaatkan urutan transaksi untuk mengambil keuntungan dari selisih harga. Seperti ada orang yang memotong antrian di kasir.

### 9. Bedanya EIP-1153 dengan SSTORE?

**Jawaban:** EIP-1153 menggunakan TSTORE yang hanya butuh 100 gas per operasi. Data di transient storage otomatis ter-reset di akhir transaksi, jadi tidak perlu membersihkan secara manual. Sedangkan SSTORE konvensional membutuhkan 20.000 gas. Penghematannya mencapai 98,7 persen.

### 10. Apa yang akan dibuat dalam penelitian ini?

**Jawaban:** Penelitian ini akan membuat 4 versi bridge dengan tingkat optimasi yang berbeda, lalu membandingkan gas dan keamanannya untuk menemukan konfigurasi paling efisien.

---

## Kategori B: Pertanyaan Teknis (Dosen Awam)

### 1. Bagaimana TSTORE mencegah reentrancy?

**Jawaban:** TSTORE menulis nilai ke slot transient yang otomatis ter-reset di akhir transaksi. Jika reentrancy terjadi, TLOAD akan mendeteksi bahwa lock sudah aktif dan transaksi akan ditolak.

### 2. Mengapa menggunakan inline assembly?

**Jawaban:** Karena opcode TSTORE dan TLOAD belum tersedia di Solidity high-level. Untuk mengakses fitur ini, implementasi harus menggunakan inline assembly.

### 3. Apa bedanya Tier C dan Tier D?

**Jawaban:** Tier C menggunakan external calls ke kontrak terpisah (MonitorMock) untuk fitur keamanan (sumber: Zhang & Debono, 2024). Tier D memindahkan semua fitur keamanan ke dalam kontrak utama secara inline menggunakan assembly, sehingga tidak ada external calls (kontribusi penelitian).

### 4. Bagaimana MEV sandwich dideteksi?

**Jawaban:** Menggunakan single-slot LastTx struct yang menyimpan informasi transaksi sebelumnya. Jika terdeteksi pola frontrun-victim dalam blok yang sama, transaksi akan ditandai sebagai mencurigakan.

### 5. Apa itu SPG?

**Jawaban:** SPG adalah Security Points per Gas, yaitu metrik untuk mengukur efisiensi bridge dalam mengubah biaya gas menjadi keamanan. Rumusnya: (Skor Keamanan / Gas Deposit) x 1.000.000.

### 6. Bagaimana validasi statistik dilakukan?

**Jawaban:** Menggunakan Welch's t-test untuk menentukan signifikansi perbedaan gas antar tier, serta Cohen's d untuk mengukur effect size atau besarnya perbedaan.

### 7. Mengapa menggunakan Welch's t-test?

**Jawaban:** Karena Welch's t-test tidak memerlukan asumsi homogenitas variansi. Lebih robust dan cocok untuk data dengan variansi yang berbeda antar grup.

### 8. Apa itu fuzz testing?

**Jawaban:** Fuzz testing adalah property-based testing dengan input acak. Tujuannya untuk menemukan edge cases atau kondisi batas yang mungkin terlewatkan.

### 9. Bagaimana economic penalty dihitung?

**Jawaban:** Rumusnya: Penalty = Amount x (Lambda x P_detect / 100.000.000). Lambda adalah faktor penalti risiko, P_detect adalah probabilitas deteksi.

### 10. Mengapa memilih 4 tier?

**Jawaban:** Empat tier merepresentasikan spektrum optimasi dari yang paling dasar (tanpa optimasi) hingga yang paling canggih (inline dynamic). Memungkinkan perbandingan yang komprehensif.

---

## Kategori C: Pertanyaan Metodologi

### 1. Metode penelitian apa yang digunakan?

**Jawaban:** Penelitian empiris-kuantitatif. Pengukuran fakta objektif melalui eksperimen terkontrol pada lingkungan EVM simulasi.

### 2. Mengapa menggunakan metode empiris?

**Jawaban:** Karena penelitian berfokus pada pengukuran gas dan keamanan secara objektif, bukan opini atau interpretasi subjektif. Semua data diperoleh dari pengukuran langsung.

### 3. Data apa saja yang dikumpulkan?

**Jawaban:**
- **Data Primer**: Pengukuran gas dan pengujian keamanan pada 4 kontrak bridge
- **Data Sekunder**: Studi literatur dari 20 penelitian terdahulu

### 4. Berapa jumlah test yang dilakukan?

**Jawaban:** 13 file test dengan total 216 test cases:
| Metode Pengujian | Jumlah | Keterangan |
|------------------|--------|------------|
| Unit Test | ~100 | Fungsi individual |
| Integration Test | ~50 | Interaksi antar komponen |
| Fuzz Testing | 8 | Input acak untuk edge case |
| Invariant Testing | 3 | Properti yang harus selalu benar |
| Gas Benchmark | ~25 | Pengukuran gas detail |
| Attack Simulation | ~30 | Simulasi serangan nyata |
| Economic Simulation | ~8 | Analisis profitabilitas serangan |
| Edge Case Testing | 28 | Kondisi batas dan error handling |

### 5. Bagaimana gas diukur?

**Jawaban:** Gas diukur menggunakan forge test --gas-report pada environment EVM simulasi dengan Foundry. Setiap operasi diukur 100 kali untuk mendapatkan statistik yang akurat.

### 6. Mengapa menggunakan Foundry?

**Jawaban:** Foundry memiliki keunggulan dalam kecepatan eksekusi dan fitur fuzz testing bawaan. Selain itu, Foundry lebih cocok untuk pengukuran gas yang akurat.

### 7. Apakah simulasi sama dengan production?

**Jawaban:** Tidak sama persis, tapi cukup representatif untuk perbandingan relatif antar tier. Yang penting adalah konsistensi pengukuran dalam environment yang sama.

### 8. Mengapa hanya 3 operasi yang diuji?

**Jawaban:** Deposit, withdraw, dan swap adalah operasi utama bridge yang paling representatif untuk mengukur kinerja dan keamanan smart contract bridge.

### 9. Bagaimana cara menghitung Welch's t-test?

**Jawaban:** Rumusnya: t = (x̄₁ - x̄₂) / √(s₁²/n₁ + s₂²/n₂). Welch's t-test dipilih karena tidak memerlukan asumsi homogenitas variansi. Jika p-value < 0,05, maka H0 ditolak dan perbedaan gas antar tier signifikan secara statistik.

### 10. Apa itu Cohen's d?

**Jawaban:** Cohen's d adalah ukuran effect size untuk mengukur besarnya perbedaan secara praktis. Rumusnya: d = (x̄₁ - x̄₂) / s_pooled. Interpretasi: d < 0,2 (negligible), 0,2-0,5 (small), 0,5-0,8 (medium), d ≥ 0,8 (large).

### 11. Apa itu SPG?

**Jawaban:** SPG (Security Points per Gas) adalah metrik cost-effectiveness untuk mengukur efisiensi bridge dalam mengubah biaya gas menjadi keamanan. Rumusnya: SPG = (Skor Keamanan / Gas Deposit) × 1.000.000. Semakin tinggi SPG, semakin efisien bridge.

---

## Kategori D: Pertanyaan Penelitian Terdahulu

### 1. Siapa saja peneliti yang sudah menulis tentang EIP-1153?

**Jawaban:** Zhang dan Debono (2024) menganalisis adopsi EIP-1153, Chainsecurity (2023) menulis tentang keamanan TSTORE, dan Benedetti et al. (2024) menganalisis gas cost EIP-1153.

### 2. Apa yang menjadi gap dari penelitian sebelumnya?

**Jawaban:** Belum ada penelitian yang menggabungkan optimasi gas statis dan dinamis secara inline dalam satu arsitektur bridge dengan pengukuran cost-effectiveness.

### 3. Apa novelty dari penelitian ini?

**Jawaban:** Implementasi EIP-1153 secara inline untuk 5 mekanisme keamanan sekaligus (bukan hanya reentrancy guard) dalam satu kontrak tanpa external calls.

### 4. Bagaimana penelitian ini berbeda dari OpenZeppelin?

**Jawaban:** OpenZeppelin hanya mengimplementasikan reentrancy guard. Penelitian ini mengembangkan 5 mekanisme keamanan: reentrancy guard, MEV detection, economic penalty, emergency pause, dan block tracking.

### 5. Referensi utama yang digunakan?

**Jawaban:** Zhang & Debono (2024) untuk adopsi EIP-1153, Di Sorbo et al. (2022) untuk optimasi gas (code smells), dan Benedetti et al. (2024) untuk framework komparatif.

### 6. Jelaskan tentang 4 tier dan jurnal rujukannya

**Jawaban:**
- **Tier A (Baseline)** — Tanpa optimasi, baseline murni sebagai kontrol eksperimen
- **Tier B (Static Only)** — Optimasi statis: CEI + variable packing + custom errors. Sumber: Di Sorbo et al. (2022)
- **Tier C (Dynamic Full)** — EIP-1153 via external call ke MonitorMock. Sumber: Zhang & Debono (2024)
- **Tier D (Dynamic Inline)** — EIP-1153 via inline assembly. Kontribusi penelitian

---

## Kategori E: Pertanyaan Kritis/Trik

### 1. Kenapa mengambil penelitian ini?

**Jawaban:** Karena bridge blockchain merupakan komponen kritis dalam ekosistem DeFi yang telah menyebabkan kerugian lebih dari $1 miliar akibat serangan. Selain itu, EIP-1153 transient storage yang baru diaktifkan di Fork Cancun (Maret 2024) memiliki potensi besar untuk mengoptimalkan biaya gas keamanan, namun belum dimanfaatkan secara optimal oleh pengembang.

### 2. Apakah penelitian ini masih relevan?

**Jawaban:** Sangat relevan. EIP-1153 baru diaktifkan pada Maret 2024, dan berdasarkan Zhang & Debono (2024), lebih dari 50% kontrak yang sudah mengadopsi EIP-1153 hanya menggunakannya untuk reentrancy guard saja. Potensi pemanfaatan EIP-1153 untuk mekanisme keamanan lain masih sangat besar.

### 3. Kenapa menggunakan metode empiris-kuantitatif?

**Jawaban:** Karena penelitian ini berfokus pada pengukuran gas dan keamanan secara objektif. Metode empiris memungkinkan pengukuran langsung terhadap implementasi kontrak bridge pada lingkungan EVM simulasi, sehingga data yang diperoleh dapat diverifikasi dan direplikasi oleh pihak lain.

### 4. Kenapa tidak menggunakan metode lain (kualitatif, formal verification)?

**Jawaban:** Metode kualitatif tidak cocok karena penelitian ini membutuhkan data numerik yang objektif. Formal verification memang penting, namun membutuhkan waktu dan sumber daya yang sangat besar. Pendekatan empiris dipilih karena lebih praktis dan tetap memberikan data yang valid untuk perbandingan komparatif.

### 5. Variabel apa yang diuji dalam penelitian ini?

**Jawaban:**
- **Variabel Bebas (Independent)**: 4 tier arsitektur bridge (A, B, C, D) dengan tingkat optimasi berbeda
- **Variabel Terikat (Dependent)**: Gas consumption dan Skor Keamanan
- **Variabel Kontrol**: Solidity 0.8.28, EVM Cancun, optimizer 200 runs, 100 sampel per operasi

### 6. Kenapa memilih gap penelitian ini?

**Jawaban:** Berdasarkan kajian literatur, belum ada penelitian yang menggabungkan optimasi gas statis dan dinamis secara inline dalam satu arsitektur bridge dengan pengukuran cost-effectiveness menggunakan metrik SPG. Penelitian sebelumnya masih terpisah-pisah antara optimasi gas dan keamanan.

### 7. Apakah ada novelty dari penelitian ini?

**Jawaban:** Ya, ada 3 novelty utama:
1. **Modifikasi EIP-1153** dari sekadar reentrancy guard menjadi 5 mekanisme keamanan (reentrancy, MEV detection, penalty, pause, block tracking)
2. **Inline assembly** untuk semua mekanisme keamanan tanpa external calls
3. **Metrik SPG** untuk mengukur cost-effectiveness antara gas dan keamanan

### 8. Bagaimana penelitian ini berbeda dari penelitian sebelumnya?

**Jawaban:**
| Aspek | Penelitian Sebelumnya | Penelitian Ini |
|-------|----------------------|----------------|
| Fokus | Optimasi gas ATAU keamanan | Menggabungkan keduanya |
| Implementasi EIP-1153 | External calls ke kontrak terpisah | Inline assembly (0 external calls) |
| Mekanisme keamanan | 1 fungsi (reentrancy guard) | 5 fungsi sekaligus |
| Metrik evaluasi | Gas cost saja | Gas + Keamanan + SPG |

### 9. Apakah penelitian ini hanya mengulang penelitian lain?

**Jawaban:** Tidak. Penelitian ini memiliki novelty dalam pendekatan inline untuk multi-mechanism defense, yang belum ada di penelitian sebelumnya.

### 2. Apakah EIP-1153 sudah stabil?

**Jawaban:** Ya, EIP-1153 sudah diaktifkan di Fork Cancun pada April 2024 dan sudah final di Ethereum.

### 3. Mengapa tidak langsung ke implementasi production?

**Jawaban:** Karena tahapan penelitian yang benar adalah: proposal → implementasi → pengujian → validasi → publikasi. Saat ini masih dalam tahap proposal.

### 4. Apakah ada risiko dari penelitian ini?

**Jawaban:** Risiko utama adalah jika EIP-1153 mengalami perubahan di masa depan. Namun, karena sudah final, risiko ini sangat kecil.

### 5. Bagaimana dengan keterbatasan penelitian?

**Jawaban:** Keterbatasan meliputi: belum formal verification, belum testnet, dan baru simulasi. Semua ini menjadi rencana pengembangan selanjutnya.

---

## Kategori F: Pertanyaan yang Perlu Dijawab dengan Hati-hati

### 1. "Mengapa tidak menggunakan formal verification?"

**Jawaban:** Formal verification memang penting untuk keamanan smart contract. Saat ini masih dalam tahap proposal. Formal verification using Halmos atau Certora menjadi rencana pengembangan selanjutnya.

### 2. "Apakah sudah diuji di testnet?"

**Jawaban:** Belum, ini menjadi rencana pengembangan selanjutnya setelah proposal disetujui. Pengujian akan dilakukan di Sepolia atau Arbitrum testnet.

### 3. "Apa saja batasan penelitian ini?"

**Jawaban:** Batasan penelitian meliputi:
- **Lingkungan simulasi**: Pengujian dilakukan di Foundry (EVM simulasi), bukan di jaringan Ethereum mainnet yang sesungguhnya
- **Belum formal verification**: Belum dilakukan verifikasi formal menggunakan alat seperti Halmos atau Certora
- **Belum testnet**: Belum diuji di testnet seperti Sepolia atau Arbitrum
- **Biaya gas aktual**: Gas cost yang diukur adalah estimasi, biaya aktual di mainnet bisa berbeda karena faktor congestion
- **Skor keamanan**: Skor keamanan berdasarkan fitur yang diimplementasikan, bukan berdasarkan audit keamanan pihak ketiga

### 4. "Mengapa hanya menguji 3 operasi (deposit, withdraw, swap)?"

**Jawaban:** Karena ketiga operasi tersebut merupakan operasi utama bridge yang paling representatif. Operasi lain seperti approve dan claim bisa diturunkan dari pola yang sama. Pengujian terlalu banyak operasi akan memperpanjang waktu penelitian tanpa menambah signifikan terhadap temuan.

### 5. "Apakah hasil simulasi bisa diandalkan untuk production?"

**Jawaban:** Hasil simulasi cukup representatif untuk perbandingan relatif antar tier. Namun, biaya gas aktual di mainnet bisa berbeda karena faktor network congestion dan gas price yang fluktuatif. Yang penting adalah konsistensi pengukuran dalam environment yang sama.

### 6. "Mengapa tidak menguji di blockchain lain (Polygon, BSC)?"

**Jawaban:** Penelitian ini berfokus pada EVM-compatible blockchain dengan EIP-1153 (Cancun fork). Polygon dan BSC memiliki karakteristik gas yang berbeda. Ekspansi ke blockchain lain menjadi rencana pengembangan selanjutnya.

### 7. "Bagaimana dengan reproducibility penelitian ini?"

**Jawaban:** Seluruh kode sumber dan test tersedia di repository. Pengujian dapat direplikasi menggunakan Foundry dengan perintah `forge test --gas-report`. Environment pengujian menggunakan spesifikasi yang tetap: Solidity 0.8.28, EVM Cancun, optimizer 200 runs.

---

## TIPS MENJAWAB PERTANYAAN

1. **Dengarkan pertanyaan dengan seksama** sebelum menjawab
2. **Jawab secara singkat dan langsung** pada inti pertanyaan
3. **Gunakan analogi** untuk menjelaskan konsep teknis
4. **Akui keterbatasan** dengan jujur dan sebutkan rencana pengembangan
5. **Sebutkan referensi** untuk memperkuat jawaban
6. **Tetap tenang** jika ditanya pertanyaan yang sulit
7. **Siapkan backup data** dari dokumen proposal jika diperlukan
