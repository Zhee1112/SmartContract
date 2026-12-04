// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../src/UnoptimizedBridge.sol";
import "../src/BridgeStaticOnly.sol";
import "../src/VictimBridge.sol";
import "../src/LightweightBridge.sol";
import "../src/MonitorMock.sol";

// ============================================================================
// FASE 3 - Protokol gas: ULANGAN x KONDISI STATE
//
// Menjawab komentar pembimbing (4/12/2026, poin 3):
//   "satu input per fungsi belum cukup untuk klaim gas, harus nentuin dulu
//    berapa ulangan dan kondisi state yang akan kamu uji"
//
// Protokol (BAB3 Bagian 3.4.4):
//   - n = 100 alamat unik per sel (keccak256(abi.encode(cond, tier, i)))
//   - 4 kondisi state: K1 dingin (baseline), K2 hangat ke-n,
//     K3 terisi 50 pengguna, K4 pasca-pause/unpause
//   - 3 operasi: deposit, withdraw, swap  x  4 tier (A-D)
//
// Catatan kondisi:
//   - K4 hanya berlaku untuk Tier C & D; Tier A/B TIDAK memiliki mekanisme
//     pause (UnoptimizedBridge.isPaused selalu false tanpa setter;
//     BridgeStaticOnly tidak punya pause) sehingga sel K4-nya dilaporkan N/A.
//   - Angka resmi tier (Bagian 4.2) = kondisi K1 (dingin). K2-K4 adalah
//     uji ketahanan klaim, bukan pengganti angka resmi.
// ============================================================================

contract GasConditionsTest is Test {
    UnoptimizedBridge public tierA;
    BridgeStaticOnly public tierB;
    VictimBridge public tierC;
    LightweightBridge public tierD;
    MonitorMock public monitor;

    string[4] internal tierNames;
    string[4] internal condNames;

    function setUp() public {
        monitor = new MonitorMock();
        tierA = new UnoptimizedBridge();
        tierB = new BridgeStaticOnly();
        tierC = new VictimBridge(address(monitor));
        monitor.registerRecorder(address(tierC));
        tierD = new LightweightBridge();

        vm.deal(address(tierA), 100000 ether);
        vm.deal(address(tierB), 100000 ether);
        vm.deal(address(tierC), 100000 ether);
        vm.deal(address(tierD), 100000 ether);

        tierNames = ["Tier A", "Tier B", "Tier C", "Tier D"];
        condNames = ["K1 dingin     ", "K2 hangat ke-n", "K3 terisi-50  ", "K4 pasca-pause"];
    }

    // ---------------- target & operasi ----------------

    function _addr(uint256 t) internal view returns (address) {
        if (t == 0) return address(tierA);
        if (t == 1) return address(tierB);
        if (t == 2) return address(tierC);
        return address(tierD);
    }

    function _dep(uint256 t, address u, uint256 v) internal returns (bool) {
        vm.prank(u);
        (bool ok, ) = _addr(t).call{value: v}(abi.encodeWithSignature("deposit()"));
        return ok;
    }

    function _wd(uint256 t, address u, uint256 v) internal returns (bool) {
        vm.prank(u);
        bytes memory data = (t == 0)
            ? abi.encodeWithSignature("withdraw(uint256)", v)
            : abi.encodeWithSignature("withdraw(uint96)", v);
        (bool ok, ) = _addr(t).call(data);
        return ok;
    }

    function _swap(uint256 t, address u, uint256 v) internal returns (bool) {
        vm.prank(u);
        bytes memory data = (t == 0)
            ? abi.encodeWithSignature("swapETHForTokens()")
            : abi.encodeWithSignature("swapETHForTokens(uint96)", uint256(0));
        (bool ok, ) = _addr(t).call{value: v}(data);
        return ok;
    }

    function _user(uint256 cond, uint256 t, uint256 i) internal pure returns (address) {
        return address(uint160(uint256(keccak256(abi.encode("gc", cond, t, i)))));
    }

    /// @dev Menyiapkan kondisi state non-dingin sekali per (kondisi, tier).
    function _prepCond3(uint256 t) internal {
        // K3: 50 pengguna berbeda menyetor dahulu
        for (uint256 k = 0; k < 50; k++) {
            address filler = address(uint160(uint256(keccak256(abi.encode("fill", t, k)))));
            vm.deal(filler, 10 ether);
            require(_dep(t, filler, 1 ether), "filler gagal");
        }
    }

    function _prepCond4(uint256 t) internal {
        // K4: pause lalu unpause pada blok yang sama (hanya C & D)
        if (t == 2) {
            victimPause();
            victimUnpause();
        } else if (t == 3) {
            litePause();
            liteUnpause();
        }
    }

    function victimPause() internal {
        vm.prank(address(this));
        tierC.pause();
    }

    function victimUnpause() internal {
        vm.prank(address(this));
        tierC.unpause();
    }

    function litePause() internal {
        vm.prank(address(this));
        tierD.pause();
    }

    function liteUnpause() internal {
        vm.prank(address(this));
        tierD.unpause();
    }

    function _logGrid(string memory op, uint256[4][4] memory meanGas, uint256[4][4] memory selCount) internal view {
        console.log("========================================================");
        console.log(string.concat("GAS ", op, " (mean per sel, n=100/sel)"));
        console.log("  kondisi      |     Tier A |     Tier B |     Tier C |     Tier D");
        for (uint256 c = 0; c < 4; c++) {
            string memory line = string.concat("  ", condNames[c], " | ");
            for (uint256 t = 0; t < 4; t++) {
                if (selCount[c][t] == 0) {
                    line = string.concat(line, "        N/A |");
                } else {
                    line = string.concat(line, _pad(vm.toString(meanGas[c][t])), "|");
                }
            }
            console.log(line);
        }
        console.log("========================================================");
    }

    function _pad(string memory s) internal pure returns (string memory) {
        // rata kanan lebar 12
        bytes memory b = bytes(s);
        if (b.length >= 12) return string.concat(" ", s);
        uint256 sp = 12 - b.length;
        bytes memory out = new bytes(12);
        for (uint256 k = 0; k < sp; k++) {
            out[k] = 0x20;
        }
        for (uint256 k = 0; k < b.length; k++) {
            out[sp + k] = b[k];
        }
        return string(out);
    }

    // ==================================================================
    // DEPOSIT: 4 kondisi x 4 tier x 100 sampel
    // ==================================================================
    function testGasPerKondisi_Deposit_100PerSel() public {
        uint256 N = 100;
        uint256[4][4] memory sum;
        uint256[4][4] memory cnt;
        bool[4] memory prepped3;
        bool[4] memory prepped4;

        for (uint256 c = 0; c < 4; c++) {
            for (uint256 t = 0; t < 4; t++) {
                if (c == 3 && t < 2) continue; // K4 N/A utk Tier A/B
                if (c == 2 && !prepped3[t]) {
                    _prepCond3(t);
                    prepped3[t] = true;
                }
                if (c == 3 && !prepped4[t]) {
                    _prepCond4(t);
                    prepped4[t] = true;
                }
                for (uint256 i = 0; i < N; i++) {
                    address u = _user(c, t, i);
                    vm.deal(u, 20 ether);
                    if (c == 1) {
                        // K2: 9x deposit tanpa ukur -> ukur yang ke-10
                        for (uint256 k = 0; k < 9; k++) {
                            require(_dep(t, u, 1 ether), "warmup deposit gagal");
                        }
                    }
                    uint256 g = gasleft();
                    bool ok = _dep(t, u, 1 ether);
                    sum[c][t] += g - gasleft();
                    if (ok) cnt[c][t]++;
                    else sum[c][t] = sum[c][t]; // tetap terhitung 0-ok? tidak: revert menggagalkan sel
                }
                if (cnt[c][t] > 0) sum[c][t] /= N;
            }
        }
        _logGrid("DEPOSIT", sum, cnt);
        assertTrue(cnt[0][0] == N, "sel K1 Tier A harus penuh");
        assertTrue(cnt[1][3] == N, "sel K2 Tier D harus penuh");
    }

    // ==================================================================
    // WITHDRAW: 4 kondisi x 4 tier x 100 sampel
    // ==================================================================
    function testGasPerKondisi_Withdraw_100PerSel() public {
        uint256 N = 100;
        uint256[4][4] memory sum;
        uint256[4][4] memory cnt;
        bool[4] memory prepped3;
        bool[4] memory prepped4;

        for (uint256 c = 0; c < 4; c++) {
            for (uint256 t = 0; t < 4; t++) {
                if (c == 3 && t < 2) continue;
                if (c == 2 && !prepped3[t]) {
                    _prepCond3(t);
                    prepped3[t] = true;
                }
                if (c == 3 && !prepped4[t]) {
                    _prepCond4(t);
                    prepped4[t] = true;
                }
                for (uint256 i = 0; i < N; i++) {
                    address u = _user(c, t, i);
                    vm.deal(u, 20 ether);
                    if (c == 1) {
                        // K2: 9x (deposit 1 + withdraw 1), lalu deposit -> withdraw ke-10
                        for (uint256 k = 0; k < 9; k++) {
                            require(_dep(t, u, 1 ether), "warmup dep");
                            require(_wd(t, u, 1 ether), "warmup wd");
                        }
                        require(_dep(t, u, 1 ether), "dep ke-10");
                    } else {
                        require(_dep(t, u, 5 ether), "deposit awal");
                    }
                    uint256 g = gasleft();
                    bool ok = _wd(t, u, 1 ether);
                    sum[c][t] += g - gasleft();
                    if (ok) cnt[c][t]++;
                }
                if (cnt[c][t] > 0) sum[c][t] /= N;
            }
        }
        _logGrid("WITHDRAW", sum, cnt);
        assertTrue(cnt[0][3] == N, "sel K1 Tier D harus penuh");
        assertTrue(cnt[3][2] == N, "sel K4 Tier C harus penuh");
    }

    // ==================================================================
    // SWAP: 4 kondisi x 4 tier x 100 sampel
    // ==================================================================
    function testGasPerKondisi_Swap_100PerSel() public {
        uint256 N = 100;
        uint256[4][4] memory sum;
        uint256[4][4] memory cnt;
        bool[4] memory prepped3;
        bool[4] memory prepped4;

        for (uint256 c = 0; c < 4; c++) {
            for (uint256 t = 0; t < 4; t++) {
                if (c == 3 && t < 2) continue;
                if (c == 2 && !prepped3[t]) {
                    _prepCond3(t);
                    prepped3[t] = true;
                }
                if (c == 3 && !prepped4[t]) {
                    _prepCond4(t);
                    prepped4[t] = true;
                }
                for (uint256 i = 0; i < N; i++) {
                    address u = _user(c, t, i);
                    vm.deal(u, 20 ether);
                    if (c == 1) {
                        // K2: 9x swap tanpa ukur -> ukur yang ke-10
                        for (uint256 k = 0; k < 9; k++) {
                            require(_swap(t, u, 0.1 ether), "warmup swap");
                        }
                    }
                    uint256 g = gasleft();
                    bool ok = _swap(t, u, 0.1 ether);
                    sum[c][t] += g - gasleft();
                    if (ok) cnt[c][t]++;
                }
                if (cnt[c][t] > 0) sum[c][t] /= N;
            }
        }
        _logGrid("SWAP", sum, cnt);
        assertTrue(cnt[0][1] == N, "sel K1 Tier B harus penuh");
        assertTrue(cnt[2][3] == N, "sel K3 Tier D harus penuh");
    }
}
