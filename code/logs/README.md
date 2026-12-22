# Logs Replay Insiden (bukti on-chain)

Folder ini menyimpan **log bukti** replay pola serangan yang diturunkan dari
insiden nyata, dijalankan pada **blok kejadian insiden** lewat RPC archive
publik gratis (Ethereum / Fantom / Arbitrum).

## File yang di-commit

| File | Isi |
|---|---|
| `replay_blok_01..08.log` | Log lengkap replay per insiden (kop blok/tx/korban/keccak + `KONTEKS FORK` + 14/14 tes + 32 sel) |
| `replay_blok_01..08_sel.txt` | 32 sel gas (8 insiden × 4 tier) pada run tersebut |
| `replay_sel_lokal.txt` | Baseline run **lokal tanpa fork** (pembanding) |
| `README.md` | Berkas ini |

Semua file di atas ikut di-commit agar dataset (`../data/`) bisa diregenerasi
dan diperiksa ulang langsung dari GitHub.

## Yang dibuktikan log

1. **Kop provenance** (di atas garis `====`): alamat korban asli, panjang
   bytecode pada blok insiden (bukan `0x`), dan `keccak256` bytecode —
   dihitung dua kali secara independen (`cast keccak` di runner dan
   `keccak256(korban.code)` **di dalam tes**), dan keduanya wajib cocok.
2. **`KONTEKS FORK`**: `block`, `chainid`, dan `timestamp` dicetak tes lalu
   di-assert sama persis dengan waktu & rantai insiden (delta 0 detik).
3. **14/14 tes lulus** + **32 sel gas identik** dengan run lokal tanpa fork
   (status dan gas panggilan serangan per tier).

## Dataset

Dataset terpadu (CSV 32 baris + 8 run + checksum) ada di **`code/data/`** —
lihat `code/data/README.md` untuk kamus kolom dan cara regenerate.

## Cara regenerasi

```powershell
# semua 8 insiden (butuh RPC archive; ulang otomatis bila kena rate-limit 429)
powershell -ExecutionPolicy Bypass -File scripts\replay_blok_insiden.ps1

# hanya The DAO
powershell -ExecutionPolicy Bypass -File scripts\replay_blok_insiden.ps1 -Only 1

# bangun dataset dari log di atas (gagal bila sel tidak identik / baris != 32 & 8)
powershell -ExecutionPolicy Bypass -File scripts\build_replay_dataset.ps1
```

RPC archive yang sudah diverifikasi: `eth-mainnet.public.blastapi.io`,
`arbitrum-one.public.blastapi.io`, `rpc.fantom.network`.

**Catatan jujur:** yang di-*replay* adalah **pola serangan turunan**
(urutan panggilan, jenis reentrancy, sasaran state) — bukan eksekusi ulang
*tx hash* mainnet. Serangan berjalan pada **implementasi 4-tier peneliti**;
kontrak korban hanya **dibaca** pada blok insiden (alamat, panjang kode,
`keccak256`, saldo di-assert), **bukan dipanggil**. Yang nyata dan terverifikasi
adalah: blok/waktu/rantai insiden, bytecode & state korban pada blok itu, dan
provenance protokol dataset Qian et al. (2023).
