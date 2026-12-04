// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../src/UnoptimizedBridge.sol";
import "../src/BridgeStaticOnly.sol";
import "../src/VictimBridge.sol";
import "../src/LightweightBridge.sol";
import "../src/BridgeWithSSTOREGuard.sol";
import "../src/ViewGuardedBridge.sol";
import "../src/LockHub.sol";
import "../src/MonitorMock.sol";
import "./OZTransientGuardComparison.t.sol";

// ============================================================================
// FASE 2 - Transaksi SAH yang ikut terblokir (metrik sebanding Chen et al., 2024)
//
// Menjawab komentar pembimbing (4/12/2026, poin 2):
//   "Paper Chen et al. (FSE 2024) mengukur berapa transaksi sah ikut
//    terblokir. Guard-mu juga perlu angka itu."
//
// Definisi Chen et al. (2024, PACM SEM 6(2), Art. 162; Trace2Inv):
//   - True Positive  = transaksi eksploit yang berhasil diblokir guard
//                      ("# Hacks Blocked": 18 dari 27 pada guard terbaik).
//   - False Positive = transaksi NON-eksploit (sah) yang ikut terblokir,
//                      dilaporkan sebagai "average FP rate (%)" per guard.
//   - Kategori bypass FP: D1 (terblokir penuh), D2 (bisa dielakkan dengan
//     memecah transaksi), D3 (bisa dielakkan dengan menurunkan gas/menunggu).
//
// Skripsi ini melaporkan angka setara dengan format "x dari N skenario sah
// terblokir" untuk TIAP penjaga, plus penalti ekonomi (transaksi sah lolos
// tetapi dipotong) sebagai kategori terpisah - karena EWS hanya menandai dan
// memungut, bukan merevert (lihat Bagian 4.3.2).
//
// Penjaga yang diuji (7):
//   [0] Tier A - UnoptimizedBridge
//   [1] Tier B - BridgeStaticOnly (CEI statis)
//   [2] Tier C - VictimBridge (TSTORE + EWS external)
//   [3] Tier D - LightweightBridge (TSTORE inline + EWS inline)
//   [4] OZ     - OZBridgeStandar (ReentrancyGuardTransient v5.7.0 asli)
//   [5] SSTORE - BridgeWithSSTOREGuard (mutex tulisan peneliti)
//   [6] Var5   - ViewGuardedBridge + LockHub (kunci bersama + view-guard)
//
// Protokol: n = 100 alamat unik per skenario per penjaga (keccak(i)),
// konsisten dengan protokol 100 sampel Bagian 3.4.
// ============================================================================

/// @dev Dompet pengguna SAH yang melakukan operasi beruntun - termasuk
///      memanggil kembali bridge dari dalam callback receive() (pola
///      bisnis sah: auto-compound, rebalance, batch withdrawal, baca saldo).
///      Semua panggilan memakai low-level call agar satu dompet dapat
///      melayani ketujuh penjaga dengan signature berbeda.
contract LegitWallet {
    address public target;
    uint8 public mode; // 1=deposit ulang, 2=swap, 3=withdraw ulang, 4=baca view
    bool public armed;
    bool public nestedOk;
    bool public nestedBlocked;
    uint96 public nestedAmount;
    string public wSig = "withdraw(uint96)";
    string public swapSig = "swapETHForTokens(uint96)";
    bool public swapHasArg = true;
    string public viewSig = "userBalances(address)";

    function configure(address t, uint8 m, string memory w, string memory s, bool hasArg, string memory v) external {
        target = t;
        mode = m;
        armed = true;
        nestedOk = false;
        nestedBlocked = false;
        wSig = w;
        swapSig = s;
        swapHasArg = hasArg;
        viewSig = v;
    }

    function setNestedAmount(uint96 amt) external {
        nestedAmount = amt;
    }

    function runDepositWithdraw(uint96 dep, uint96 wd1) external {
        (bool ok, ) = target.call{value: dep}(abi.encodeWithSignature("deposit()"));
        require(ok, "top-level deposit gagal");
        (ok, ) = target.call(abi.encodeWithSignature(wSig, uint256(wd1)));
        require(ok, "top-level withdraw gagal");
    }

    receive() external payable {
        if (!armed) return;
        armed = false; // cegah rekursi dari transfer hasil withdraw
        bool ok;
        if (mode == 1) {
            (ok, ) = target.call{value: 1 ether}(abi.encodeWithSignature("deposit()"));
        } else if (mode == 2) {
            if (swapHasArg) {
                (ok, ) = target.call{value: 0.01 ether}(abi.encodeWithSignature(swapSig, uint256(0)));
            } else {
                (ok, ) = target.call{value: 0.01 ether}(abi.encodeWithSignature(swapSig));
            }
        } else if (mode == 3) {
            (ok, ) = target.call(abi.encodeWithSignature(wSig, uint256(nestedAmount)));
        } else if (mode == 4) {
            (ok, ) = target.call(abi.encodeWithSignature(viewSig, address(this)));
        }
        nestedOk = ok;
        nestedBlocked = !ok;
    }
}

contract LegitimateTrafficTest is Test {
    UnoptimizedBridge public tierA;
    BridgeStaticOnly public tierB;
    VictimBridge public tierC;
    LightweightBridge public tierD;
    OZBridgeStandar public oz;
    BridgeWithSSTOREGuard public sstore;
    ViewGuardedBridge public v5;
    LockHub public hub;
    MonitorMock public monitor;
    LegitWallet public wallet;

    string[7] internal gNames;

    function setUp() public {
        monitor = new MonitorMock();
        tierA = new UnoptimizedBridge();
        tierB = new BridgeStaticOnly();
        tierC = new VictimBridge(address(monitor));
        monitor.registerRecorder(address(tierC));
        tierD = new LightweightBridge();
        oz = new OZBridgeStandar();
        sstore = new BridgeWithSSTOREGuard();
        hub = new LockHub();
        v5 = new ViewGuardedBridge(address(hub));
        hub.addMember(address(v5));
        wallet = new LegitWallet();

        vm.deal(address(wallet), 10000 ether);
        vm.deal(address(tierC), 10000 ether);
        vm.deal(address(tierD), 10000 ether);

        gNames = ["Tier A (tanpa guard) ", "Tier B (CEI statis)  ", "Tier C (TSTORE+EWS)  ", "Tier D (inline TSTORE)", "OZ ReentrancyTransient", "SSTORE guard (peneliti)", "Var5 (ViewGuard+Hub) "];
    }

    // ---------------- helpers ----------------

    function _guardAddr(uint256 g) internal view returns (address) {
        if (g == 0) return address(tierA);
        if (g == 1) return address(tierB);
        if (g == 2) return address(tierC);
        if (g == 3) return address(tierD);
        if (g == 4) return address(oz);
        if (g == 5) return address(sstore);
        return address(v5);
    }

    function _wdSig(address t) internal view returns (string memory) {
        if (t == address(tierA)) return "withdraw(uint256)";
        return "withdraw(uint96)";
    }

    function _swapSig(address t) internal view returns (string memory) {
        if (t == address(tierA)) return "swapETHForTokens()";
        return "swapETHForTokens(uint96)";
    }

    function _viewSig(address t) internal view returns (string memory) {
        if (t == address(tierA)) return "balances(address)";
        if (t == address(v5)) return "balanceOf(address)";
        return "userBalances(address)";
    }

    function _dep(address t, address u, uint256 v) internal returns (bool) {
        vm.prank(u);
        (bool ok, ) = t.call{value: v}(abi.encodeWithSignature("deposit()"));
        return ok;
    }

    function _wd(address t, address u, uint256 v) internal returns (bool) {
        vm.prank(u);
        (bool ok, ) = t.call(abi.encodeWithSignature(_wdSig(t), v));
        return ok;
    }

    function _logTally(string memory sid, string memory desc, uint256[7] memory blocked, uint256[7] memory penalized, uint256 n) internal view {
        console.log("==================================================");
        console.log(string.concat(sid, " - ", desc, "  (n=", vm.toString(n), " per penjaga)"));
        for (uint256 g = 0; g < 7; g++) {
            console.log(string.concat(
                "  ", gNames[g], " | terblokir: ", vm.toString(blocked[g]),
                "/", vm.toString(n),
                " | terkena penalti: ", vm.toString(penalized[g]),
                "/", vm.toString(n)
            ));
        }
        console.log("==================================================");
    }

    // ==================================================================
    // S1 - Alur bening dua transaksi: deposit -> withdraw (blok sama).
    // Skenario paling dasar; penjaga TIDAK BOLEH memblokir.
    // ==================================================================
    function testSah1_AlurBening_DepositWithdraw_100x() public {
        uint256 N = 100;
        uint256[7] memory blocked;
        uint256[7] memory penalized;

        for (uint256 i = 0; i < N; i++) {
            address user = address(uint160(uint256(keccak256(abi.encode("s1", i)))));
            vm.deal(user, 20 ether);
            for (uint256 g = 0; g < 7; g++) {
                address t = _guardAddr(g);
                bool ok1 = _dep(t, user, 1 ether);
                bool ok2 = _wd(t, user, 1 ether);
                if (!ok1 || !ok2) blocked[g]++;
            }
        }
        _logTally("S1", "Alur bening deposit->withdraw (2 transaksi)", blocked, penalized, N);
    }

    // ==================================================================
    // S2 - Auto-compound: dari dalam callback withdraw, deposit KEMBALI
    //      (pola bisnis sah: reinvest otomatis oleh kontrak dompet).
    // ==================================================================
    function testSah2_AutoCompound_NestedDeposit_100x() public {
        uint256 N = 100;
        uint256[7] memory blocked;
        uint256[7] memory penalized;

        for (uint256 i = 0; i < N; i++) {
            for (uint256 g = 0; g < 7; g++) {
                address t = _guardAddr(g);
                vm.deal(address(wallet), 100 ether);
                wallet.configure(t, 1, _wdSig(t), _swapSig(t), t != address(tierA), _viewSig(t));
                vm.prank(address(0xABCD));
                wallet.runDepositWithdraw(uint96(10 ether), uint96(10 ether));
                if (wallet.nestedBlocked()) blocked[g]++;
            }
        }
        _logTally("S2", "Auto-compound: deposit ulang dari dalam callback withdraw", blocked, penalized, N);
    }

    // ==================================================================
    // S3 - Rebalance: dari dalam callback withdraw, lakukan SWAP
    //      (pola sah: bot rebalance portofolio dalam satu transaksi).
    // ==================================================================
    function testSah3_Rebalance_NestedSwap_100x() public {
        uint256 N = 100;
        uint256[7] memory blocked;
        uint256[7] memory penalized;

        for (uint256 i = 0; i < N; i++) {
            for (uint256 g = 0; g < 7; g++) {
                address t = _guardAddr(g);
                vm.deal(address(wallet), 100 ether);
                wallet.configure(t, 2, _wdSig(t), _swapSig(t), t != address(tierA), _viewSig(t));
                vm.prank(address(0xABCD));
                wallet.runDepositWithdraw(uint96(10 ether), uint96(10 ether));
                if (wallet.nestedBlocked()) blocked[g]++;
            }
        }
        _logTally("S3", "Rebalance: swap dari dalam callback withdraw", blocked, penalized, N);
    }

    // ==================================================================
    // S4 - Batch withdrawal: dua penarikan dalam satu transaksi
    //      (kontrak dompet menarik dua alokasi berurutan - sah secara bisnis).
    // ==================================================================
    function testSah4_BatchWithdraw_NestedWithdraw_100x() public {
        uint256 N = 100;
        uint256[7] memory blocked;
        uint256[7] memory penalized;

        for (uint256 i = 0; i < N; i++) {
            for (uint256 g = 0; g < 7; g++) {
                address t = _guardAddr(g);
                vm.deal(address(wallet), 100 ether);
                wallet.configure(t, 3, _wdSig(t), _swapSig(t), t != address(tierA), _viewSig(t));
                wallet.setNestedAmount(uint96(1 ether));
                vm.prank(address(0xABCD));
                // withdraw pertama SEBAGIAN (5 dari 10) agar saldo tersisa
                // untuk penarikan kedua — mengukur guard, bukan saldo.
                wallet.runDepositWithdraw(uint96(10 ether), uint96(5 ether));
                if (wallet.nestedBlocked()) blocked[g]++;
            }
        }
        _logTally("S4", "Batch withdrawal: withdraw kedua dari dalam callback", blocked, penalized, N);
    }

    // ==================================================================
    // S5 - Integrator membaca saldo view dari dalam callback withdraw
    //      (pola sah: kontrak dependen memeriksa saldo di tengah transaksi).
    // ==================================================================
    function testSah5_ViewRead_InsideCallback_100x() public {
        uint256 N = 100;
        uint256[7] memory blocked;
        uint256[7] memory penalized;

        for (uint256 i = 0; i < N; i++) {
            for (uint256 g = 0; g < 7; g++) {
                address t = _guardAddr(g);
                vm.deal(address(wallet), 100 ether);
                wallet.configure(t, 4, _wdSig(t), _swapSig(t), t != address(tierA), _viewSig(t));
                vm.prank(address(0xABCD));
                wallet.runDepositWithdraw(uint96(10 ether), uint96(10 ether));
                if (wallet.nestedBlocked()) blocked[g]++;
            }
        }
        _logTally("S5", "Baca view (saldo) dari dalam callback withdraw", blocked, penalized, N);
    }

    // ==================================================================
    // S6 - DCA bot: lima deposit beruntun dalam blok yang sama
    //      (pola sah; tidak boleh diblokir maupun dipenalti).
    // ==================================================================
    function testSah6_DCA_DepositBeruntun_SameBlock_100x() public {
        uint256 N = 100;
        uint256[7] memory blocked;
        uint256[7] memory penalized;

        for (uint256 i = 0; i < N; i++) {
            address user = address(uint160(uint256(keccak256(abi.encode("s6", i)))));
            vm.deal(user, 50 ether);
            for (uint256 g = 0; g < 7; g++) {
                address t = _guardAddr(g);
                for (uint256 k = 0; k < 5; k++) {
                    if (!_dep(t, user, 1 ether)) {
                        blocked[g]++;
                        break;
                    }
                }
            }
        }
        _logTally("S6", "DCA: 5x deposit beruntun dalam blok yang sama", blocked, penalized, N);
    }

    // ==================================================================
    // S7 - FP penalti EWS same-block (kini TERUKUR):
    //      relayer menandai alamat pengguna sebagai frontrun pada blok
    //      yang sama, lalu pengguna SAH itu menarik dana - EWS menandai
    //      dan memotong penalti tanpa revert. Ukuran: berapa dari 100
    //      penarikan sah menerima dana kurang dari jumlah penuh.
    //      (Tier A/B/OZ/SSTORE/Var5 tidak memiliki EWS -> pembanding 0.)
    // ==================================================================
    function testSah7_PenaltiEWS_SameBlock_TransaksiSah_100x() public {
        uint256 N = 100;
        uint256[7] memory blocked;
        uint256[7] memory penalized;

        for (uint256 i = 0; i < N; i++) {
            address user = address(uint160(uint256(keccak256(abi.encode("s7", i)))));
            vm.deal(user, 50 ether);

            // --- Tier C: flag frontrun via MonitorMock (hak admin) ---
            _dep(address(tierC), user, 5 ether);
            monitor.recordTransaction(user, 1 ether, 0); // Ta1: frontrun tercatat di blok sama
            uint256 before = user.balance;
            _wd(address(tierC), user, 1 ether);
            uint256 gained = user.balance - before;
            if (gained < 1 ether) penalized[2]++;

            // --- Tier D: flag frontrun via recordFrontrun (hak admin) ---
            _dep(address(tierD), user, 5 ether);
            tierD.recordFrontrun(user, 1 ether);
            before = user.balance;
            _wd(address(tierD), user, 1 ether);
            gained = user.balance - before;
            if (gained < 1 ether) penalized[3]++;

            // --- Pembanding tanpa EWS: penarikan sah polos (tanpa flag) ---
            _dep(address(tierA), user, 5 ether);
            before = user.balance;
            _wd(address(tierA), user, 1 ether);
            if (user.balance - before < 1 ether) penalized[0]++;

            _dep(address(tierB), user, 5 ether);
            before = user.balance;
            _wd(address(tierB), user, 1 ether);
            if (user.balance - before < 1 ether) penalized[1]++;

            _dep(address(oz), user, 5 ether);
            before = user.balance;
            _wd(address(oz), user, 1 ether);
            if (user.balance - before < 1 ether) penalized[4]++;

            _dep(address(sstore), user, 5 ether);
            before = user.balance;
            _wd(address(sstore), user, 1 ether);
            if (user.balance - before < 1 ether) penalized[5]++;

            _dep(address(v5), user, 5 ether);
            before = user.balance;
            _wd(address(v5), user, 1 ether);
            if (user.balance - before < 1 ether) penalized[6]++;
        }
        _logTally("S7", "Penalti EWS same-block pada transaksi sah (FP ekonomi)", blocked, penalized, N);
    }
}
