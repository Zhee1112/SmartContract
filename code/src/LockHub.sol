// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @title LockHub
 * @author Skripsi - Optimasi Smart Contract
 * @notice Kunci reentrancy BERSAMA antar-kontrak berbasis EIP-1153 transient storage.
 * @dev Varian guard ke-4/ke-5 pada IncidentReplayTest (replay pola di blok insiden).
 *
 *  Motivasi (replay pola serangan yang diturunkan dari insiden nyata):
 *   - Lendf.me (2020) & Orbit Bridge (2022): reentrancy LINTAS KONTRAK —
 *     penyerang menyeberangi callback dari kontrak A ke kontrak B yang
 *     tidak mengetahui operasi A sedang berjalan. Guard per-kontrak
 *     (CEI, SSTORE mutex, TSTORE inline) tidak menutup celah ini.
 *   - Solusi terukur: satu kunci yang dibagi semua kontrak yang terlibat.
 *     EIP-1153 transient storage bersifat per-transaksi dan GLOBAL di seluruh
 *     kontrak dalam satu transaksi, sehingga satu slot TSTORE cukup.
 *
 *  Semantik:
 *   - enter() hanya bisa dipanggil anggota (member) dan hanya saat kunci bebas.
 *   - exit()  hanya anggota dan hanya saat kunci terkunci.
 *   - Kunci otomatis lepas di akhir transaksi (EIP-1153) DAN dibatalkan
 *     otomatis jika ada revert (transient storage ikut revert).
 *
 *  Label jujur: kontrak ini adalah FIXTURE replay (alat ukur riset),
 *  bukan library produksi — parameter keanggotaan tidak diaudit.
 */
contract LockHub {
    error NotMember();
    error AlreadyLocked();
    error NotLocked();

    /// @dev Pemilik boleh menambah anggota (dipakai test sebagai admin).
    address public immutable owner;

    /// @dev Anggota yang boleh enter/exit (kontrak jembatan + peer).
    mapping(address => bool) public member;

    /// @dev Slot transient LockHub. Catatan EIP-1153: transient storage
    ///      bersifat PER-KONTRAK (ruang LockHub sendiri) + per-transaksi,
    ///      sehingga angka literal aman dari tabrakan dengan kontrak lain.
    uint256 private constant LOCK_SLOT = 0;

    constructor() {
        owner = msg.sender;
    }

    function addMember(address m) external {
        if (msg.sender != owner) revert NotMember();
        member[m] = true;
    }

    function enter() external {
        if (!member[msg.sender]) revert NotMember();
        if (isLocked()) revert AlreadyLocked();
        assembly {
            tstore(LOCK_SLOT, 1)
        }
    }

    function exit() external {
        if (!member[msg.sender]) revert NotMember();
        if (!isLocked()) revert NotLocked();
        assembly {
            tstore(LOCK_SLOT, 0)
        }
    }

    /// @notice true jika ada anggota yang sedang memegang kunci pada transaksi ini.
    function isLocked() public view returns (bool) {
        uint256 v;
        assembly {
            v := tload(LOCK_SLOT)
        }
        return v != 0;
    }
}
