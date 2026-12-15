# Logs Replay Insiden (bukti on-chain)

Folder ini menyimpan **log bukti** replay pola serangan yang diturunkan dari
insiden nyata, dijalankan pada **blok kejadian insiden** lewat RPC archive
publik gratis (Ethereum / Fantom / Arbitrum).

## File yang di-commit

| File | Isi |
|---|---|
| `replay_blok_01.log` | Log lengkap replay **The DAO** (blok 1.718.497, 17 Juni 2016) |
| `replay_blok_01_sel.txt` | 32 sel gas (8 insiden x 4 tier) pada run tersebut |

File lain (`replay_blok_02..08.log`, `*_sel.txt`, `replay_sel_lokal.txt`)
dihasilkan di mesin lokal dan **tidak** di-commit (lihat `.gitignore`) —
semuanya dapat diregenerasi dengan perintah di bawah.

## Yang dibuktikan log

1. **Kop provenance** (di atas garis `====`): alamat korban asli, panjang
   bytecode pada blok insiden (bukan `0x`), dan `keccak256` bytecode —
   dihitung dua kali secara independen (`cast keccak` di runner dan
   `keccak256(korban.code)` **di dalam tes**), dan keduanya wajib cocok.
2. **`KONTEKS FORK`**: `block`, `chainid`, dan `timestamp` dicetak tes lalu
   di-assert sama persis dengan waktu & rantai insiden (delta 0 detik).
3. **14/14 tes lulus** + **32 sel gas identik** dengan run lokal tanpa fork
   (status dan gas panggilan serangan per tier).

## Cara regenerasi

```powershell
# semua 8 insiden (butuh RPC archive; ulang otomatis bila kena rate-limit 429)
powershell -ExecutionPolicy Bypass -File scripts\replay_blok_insiden.ps1

# hanya The DAO
powershell -ExecutionPolicy Bypass -File scripts\replay_blok_insiden.ps1 -Only 1
```

RPC archive yang sudah diverifikasi: `eth-mainnet.public.blastapi.io`,
`arbitrum-one.public.blastapi.io`, `rpc.fantom.network`.

**Catatan jujur:** yang di-*replay* adalah **pola serangan turunan**
(urutan panggilan, jenis reentrancy, sasaran state) — bukan eksekusi ulang
*tx hash* mainnet. Yang nyata dan terverifikasi adalah: blok/waktu/rantai
insiden, bytecode & state korban pada blok itu, dan provenance protokol
dataset Qian et al. (2023).
