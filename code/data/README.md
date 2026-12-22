# Dataset Replay Insiden (`code/data/`)

Dataset **replay pola serangan yang diturunkan dari insiden nyata** pada
**blok kejadian insiden** (Ethereum / Fantom / Arbitrum, RPC archive publik
gratis). Seluruh angka **di-parse dari file log** oleh
`scripts/build_replay_dataset.ps1` — bukan angka ketikan.

## File

| File | Isi | Baris |
|---|---|---|
| `replay_dataset.csv` | Matriks 8 insiden × 4 tier: status + gas pada fork vs run lokal | 32 |
| `replay_runs.csv` | Metadata tiap run fork: blok, waktu, chainid, tx, korban, keccak | 8 |
| `checksums.sha256` | SHA-256 19 berkas sumber (log, sel, CSV) — cek integritas | 19 |

## Kamus data — `replay_dataset.csv`

| Kolom | Arti | Sumber |
|---|---|---|
| `no_insiden` | Kode insiden `01`–`08` | kop log |
| `insiden` | Label insiden (mis. `01 TheDAO2016`) | baris sel |
| `rantai` | Rantai tempat insiden terjadi | kop log |
| `blok` | Nomor blok kejadian insiden | kop log |
| `timestamp_utc` | Timestamp blok (detik Unix) — di-assert di dalam tes | kop log / `KONTEKS FORK` |
| `chainid` | Chain ID rantai — di-assert di dalam tes | kop log |
| `tx_hash` | Transaksi penyerang asli (provenance insiden) | kop log |
| `korban` | Alamat kontrak korban asli | kop log |
| `kode_byte` | Panjang bytecode korban pada blok insiden (bukan `0x`) | kop log / assert di dalam tes |
| `keccak_kode` | `keccak256` bytecode korban — dihitung 2× independen (`cast keccak` runner & `keccak256(korban.code)` di dalam tes) dan di-assert sama | kop log / assert di dalam tes |
| `tier` | Arsitektur uji: `Tier A Baseline`, `Tier B CEI`, `Tier C EWS-monitor`, `Tier D TSTORE-inline` | output tes |
| `status_fork` | Hasil serangan saat suite dijalankan pada fork blok insiden | `*_sel.txt` |
| `gas_fork` | Gas panggilan serangan pada fork | `*_sel.txt` |
| `status_lokal` | Hasil serangan pada run lokal tanpa fork (baseline) | `replay_sel_lokal.txt` |
| `gas_lokal` | Gas panggilan serangan pada run lokal | `replay_sel_lokal.txt` |
| `identik` | `ya` bila `status_fork`+`gas_fork` = `status_lokal`+`gas_lokal` | dihitung skrip |

## Kamus data — `replay_runs.csv`

| Kolom | Arti |
|---|---|
| `no`, `insiden`, `rantai`, `blok`, `timestamp_utc`, `chainid` | Konteks run fork |
| `forge` | Hasil suite pada run itu (`14/14` = 14 tes lulus) |
| `sel_identik_lokal` | `ya` bila ke-32 sel run = baseline lokal (dihitung skrip, bukan teks log) |
| `sel_identik_8_run` | `ya` bila file sel run ini identik baris-per-baris dengan 7 run lain (skrip berhenti bila beda) |
| `korban`, `kode_byte`, `keccak_kode`, `tx_hash` | Provenance korban pada blok insiden |
| `log` | File log bukti run |

## Cara regenerate

```powershell
# 1) jalankan replay 8 blok (menulis log + sel; butuh RPC archive)
powershell -ExecutionPolicy Bypass -File scripts\replay_blok_insiden.ps1

# 2) bangun dataset dari log tsb (menulis CSV + checksum; gagal bila
#    ada sel yang tidak identik / baris tidak 32 & 8)
powershell -ExecutionPolicy Bypass -File scripts\build_replay_dataset.ps1

# 3) verifikasi integritas — jalankan dari folder code/ (bukan root repo)
#    Semua baris wajib "OK" (19/19). Berkas bertanda LF oleh .gitattributes
#    (code/data/** & code/logs/** eol=lf), jadi hasilnya sama di Windows/
#    macOS/Linux — bukan karena kebetulan CRLF/LF mesin ini.
#
#    a) Git Bash / WSL / Linux (sha256sum bawaan Git):
sha256sum -c data/checksums.sha256
#    b) perl (shasum):
shasum -a 256 -c data/checksums.sha256
#    c) PowerShell murni (tanpa Git Bash):
Get-Content data\checksums.sha256 | ForEach-Object {
  $p = $_ -split '\s+', 2
  $h = (Get-FileHash -Algorithm SHA256 $p[1]).Hash.ToLower()
  '{0}  {1}' -f $(if ($h -eq $p[0]) { 'OK' } else { 'GAGAL' }), $p[1]
}
```

## Batas jujur (wajib dibaca)

- Yang di-*replay* adalah **pola serangan turunan** (urutan panggilan, jenis
  reentrancy, sasaran state) — **bukan** eksekusi ulang *tx hash* mainnet.
  Serangan berjalan pada implementasi 4-tier peneliti; kontrak korban hanya
  **dibaca** pada blok insiden (bytecode, hash, saldo di-assert), **bukan
  dipanggil**.
- Angka gas pada fork **identik** dengan run lokal (kolom `identik` = `ya`
  pada 32/32 sel): yang membuktikan "nyata" adalah state blok insiden yang
  di-assert di dalam tes — timestamp, `chainid`, bytecode + `keccak256` korban
  — bukan perbedaan angka gas.
- Angka gas per operasi per tier (31.307 / 31.347 / 122.549 / 33.027 dst.)
  bukan bagian dataset ini; angka tersebut berasal dari run
  `forge test --match-test testGasCost100SampleStat -vv` (BAB 4 Bagian 4.2).
