// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./LockHub.sol";

/**
 * @title PeerVault
 * @author Skripsi - Optimasi Smart Contract
 * @notice Kontrak PEER (pihak ketiga) untuk replay pola reentrancy LINTAS KONTRAK.
 * @dev Fixture replay — mensimulasikan korban lintas-kontrak pada insiden
 *      Lendf.me (2020) dan Orbit Bridge (2022): kontrak kedua yang
 *      berinteraksi dengan jembatan TANPA mengetahui operasi jembatan
 *      sedang berjalan, dengan akuntansi yang dilanggar CEI-nya.
 *
 *  Dua mode penjagaan (diatur test per varian guard):
 *   - hub == address(0) : TANPA kunci bersama — menggambarkan kontrak pihak
 *     ketiga yang tidak bisa diubah pengguna (situasi nyata Lendf.me).
 *     Guard per-kontrak pada jembatan TIDAK menyeberang ke sini.
 *   - hub != address(0) : memakai LockHub yang sama dengan jembatan —
 *     varian guard ke-4/ke-5 — sehingga kunci jembatan ikut menutup peer.
 *
 *  Akuntansi withdraw sengaja melanggar CEI (transfer dulu, baru kurangi
 *  kredit) — seperti korban nyata — agar kerugian dapat diukur bila reentry
 *  berhasil (double-draw). Kredit dip clamp (bukan panic) agar rantai
 *  reentry terukur sampai batas maxDepth.
 */
contract PeerVault {
    error InsufficientCredit();
    error TransferFailed();
    error ViewBlocked();
    error NoBridge();

    /// @dev Kunci bersama (kosong = tanpa kunci bersama / varian 0-3).
    LockHub public hub;

    /// @dev Jembatan yang dibaca fungsi syncFrom (pembaca nilai selama callback).
    address public bridge;
    uint8 public bridgeVariant; // 0..5 — menentukan getter view yang dipanggil

    /// @dev Kredit penyerang pada peer (deposit).
    mapping(address => uint256) public credit;

    event PeerDeposit(address indexed user, uint256 amount);
    event PeerWithdraw(address indexed user, uint256 amount);
    event SyncCredit(address indexed who, uint256 value);

    function setHub(address h) external {
        hub = LockHub(h);
    }

    function setBridge(address b, uint8 v) external {
        bridge = b;
        bridgeVariant = v;
    }

    function deposit() public payable {
        if (msg.value == 0) revert InsufficientCredit();
        credit[msg.sender] += msg.value;
        emit PeerDeposit(msg.sender, msg.value);
    }

    /**
     * @notice Kontrak dependen membaca VIEW jembatan dan mengkredit hasilnya.
     * @dev Replikasi rantai read-only reentrancy (insiden Curve/Vyper 2023):
     *      selama jendela callback, view jembatan bisa mengembalikan nilai
     *      BASI (varian tanpa CEI), nilai SEGAR (varian CEI), atau REVERT
     *      (varian view-guard). Yang diukur adalah ketiga kemungkinan itu.
     */
    function syncFrom(address who) external {
        if (address(bridge) == address(0)) revert NoBridge();

        bytes memory data;
        if (bridgeVariant == 0) {
            data = abi.encodeWithSignature("balances(address)", who);
        } else if (bridgeVariant == 5) {
            data = abi.encodeWithSignature("balanceOf(address)", who);
        } else {
            data = abi.encodeWithSignature("userBalances(address)", who);
        }

        (bool ok, bytes memory ret) = bridge.staticcall(data);
        if (!ok) revert ViewBlocked();

        uint256 val;
        if (bridgeVariant == 0) {
            val = abi.decode(ret, (uint256));
        } else if (bridgeVariant == 5) {
            val = abi.decode(ret, (uint96));
        } else {
            (, uint96 b) = abi.decode(ret, (address, uint96));
            val = b;
        }

        credit[who] = val;
        emit SyncCredit(who, val);
    }

    /**
     * @notice Penarikan kredit — sengaja tanpa CEI (kirim dulu, kurangi sesudahnya).
     * @dev Jika hub terpasang, kunci bersama dicek DULU sehingga reentry dari
     *      jembatan yang sedang memegang kunci langsung ditolak (varian 4-5).
     */
    function withdraw(uint256 amount) public {
        if (address(hub) != address(0)) hub.enter();

        if (credit[msg.sender] < amount) revert InsufficientCredit();

        (bool ok, ) = msg.sender.call{value: amount}("");
        if (!ok) revert TransferFailed();

        // Clamp, bukan panic: memodelkan akuntansi korban nyata yang tetap
        // berjalan saat reentry terjadi (sehingga double-draw terukur).
        unchecked {
            uint256 c = credit[msg.sender];
            credit[msg.sender] = c >= amount ? c - amount : 0;
        }

        if (address(hub) != address(0)) hub.exit();

        emit PeerWithdraw(msg.sender, amount);
    }

    receive() external payable {}
}
