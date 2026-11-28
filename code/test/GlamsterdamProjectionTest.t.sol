// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/UnoptimizedBridge.sol";
import "../src/BridgeStaticOnly.sol";
import "../src/VictimBridge.sol";
import "../src/LightweightBridge.sol";
import "../src/MonitorMock.sol";

/**
 * @title GlamsterdamProjectionTest
 * @dev Pengukuran pendukung proyeksi biaya gas Glamsterdam (EIP-8007/8037/8038).
 *      Probe menghitung dua komponen yang di-*reprice* pada Glamsterdam:
 *      (1) code deposit per byte saat deploy, dan (2) jumlah slot storage yang
 *      ditulis (slot baru vs pembaruan) pada tiap operasi.
 *      Baris log berformat:
 *        GAS|DEPLOY|<tier>|<gas>
 *        PROBE|DEPLOY|<tier>|<runtimeBytes>|<newSlots>|<updSlots>|<extraWrites>|<reads>
 *        PROBE|OP|<tier>|<op>|<gas>|<newSlots>|<updSlots>|<extraWrites>|<reads>
 *      Gas diukur tanpa perekaman (gasleft); jumlah slot dihitung pada
 *      pengulangan skenario yang sama DENGAN perekaman state diff.
 *      Skrip tools/glamsterdam_projection.py --check membaca keluaran ini
 *      (baris PROBE| dan GAS|DEPLOY) dan menggagalkan diri bila jumlah slot
 *      menyimpang dari baseline; gas resmi diambil dari CostAnalysisTest
 *      dan MultiContractTest (konteks pengukuran berbeda dari probe).
 */
contract GlamsterdamProjectionTest is Test {
    MonitorMock public monitor;
    UnoptimizedBridge public unoptBridge;
    BridgeStaticOnly public staticBridge;
    VictimBridge public victimBridge;
    LightweightBridge public lightweightBridge;

    function setUp() public {
        monitor = new MonitorMock();
        unoptBridge = new UnoptimizedBridge();
        staticBridge = new BridgeStaticOnly();
        victimBridge = new VictimBridge(address(monitor));
        monitor.registerRecorder(address(victimBridge));
        lightweightBridge = new LightweightBridge();

        vm.deal(address(unoptBridge), 100 ether);
        vm.deal(address(staticBridge), 100 ether);
        vm.deal(address(victimBridge), 100 ether);
        vm.deal(address(lightweightBridge), 100 ether);
    }

    // ------------------------------------------------------------------
    // Utilitas
    // ------------------------------------------------------------------
    struct Tally {
        uint256 nNew; // first write: prev == 0 -> new != 0 (slot baru)
        uint256 nUpd; // first write: prev != 0 (pembaruan slot lama)
        uint256 nExtra; // write berikutnya pada slot yang sama dalam sesi
        uint256 nRead;
    }

    function _tally(Vm.AccountAccess[] memory accs) internal view returns (Tally memory t) {
        bytes32[] memory seenSlot = new bytes32[](256);
        address[] memory seenAcc = new address[](256);
        uint256 nSeen = 0;
        for (uint256 i = 0; i < accs.length; i++) {
            Vm.StorageAccess[] memory sa = accs[i].storageAccesses;
            for (uint256 j = 0; j < sa.length; j++) {
                if (sa[j].reverted) continue;
                if (sa[j].account == address(this)) continue;
                if (!sa[j].isWrite) {
                    t.nRead++;
                    continue;
                }
                uint256 k = type(uint256).max;
                for (uint256 m = 0; m < nSeen; m++) {
                    if (seenSlot[m] == sa[j].slot && seenAcc[m] == sa[j].account) {
                        k = m;
                        break;
                    }
                }
                if (k == type(uint256).max) {
                    if (nSeen < seenSlot.length) {
                        seenSlot[nSeen] = sa[j].slot;
                        seenAcc[nSeen] = sa[j].account;
                        nSeen++;
                    }
                    if (sa[j].previousValue == bytes32(0) && sa[j].newValue != bytes32(0)) {
                        t.nNew++;
                    } else {
                        t.nUpd++;
                    }
                } else {
                    t.nExtra++;
                }
            }
        }
    }

    function _log(string memory tag, string memory tier, string memory op, uint256 gasUsed, Tally memory t)
        internal
        pure
    {
        console.log(
            string.concat(
                "PROBE|", tag, "|", tier, op, "|", vm.toString(gasUsed), "|", vm.toString(t.nNew), "|",
                vm.toString(t.nUpd), "|", vm.toString(t.nExtra), "|", vm.toString(t.nRead)
            )
        );
    }

    uint256 private _nonce;

    function _fresh() internal returns (address u) {
        _nonce++;
        u = address(uint160(uint256(keccak256(abi.encode(_nonce, block.timestamp))) | 1));
        vm.deal(u, 50 ether);
    }

    // ------------------------------------------------------------------
    // DEPLOY
    // ------------------------------------------------------------------
    function test_ProbeDeploy() public {
        // --- ukuran runtime code + jumlah slot (dengan perekaman) ---
        _probeCreate("A", type(uint256).max);
        _probeCreate("B", 1);
        _probeCreate("C", 2);
        _probeCreate("D", 3);

        // --- gas deploy (tanpa perekaman, persis metode testGasDeployment) ---
        uint256 g0 = gasleft();
        new UnoptimizedBridge();
        uint256 gasA = g0 - gasleft();

        uint256 g1 = gasleft();
        new BridgeStaticOnly();
        uint256 gasB = g1 - gasleft();

        uint256 g2 = gasleft();
        new VictimBridge(address(monitor));
        uint256 gasC = g2 - gasleft();

        uint256 g3 = gasleft();
        new LightweightBridge();
        uint256 gasD = g3 - gasleft();

        console.log(string.concat("GAS|DEPLOY|A|", vm.toString(gasA)));
        console.log(string.concat("GAS|DEPLOY|B|", vm.toString(gasB)));
        console.log(string.concat("GAS|DEPLOY|C|", vm.toString(gasC)));
        console.log(string.concat("GAS|DEPLOY|D|", vm.toString(gasD)));
        assertTrue(gasA > 0 && gasB > 0 && gasC > 0 && gasD > 0);
    }

    function _probeCreate(string memory tier, uint256 marker) internal {
        marker;
        vm.startStateDiffRecording();
        address a;
        if (keccak256(bytes(tier)) == keccak256(bytes("A"))) {
            a = address(new UnoptimizedBridge());
        } else if (keccak256(bytes(tier)) == keccak256(bytes("B"))) {
            a = address(new BridgeStaticOnly());
        } else if (keccak256(bytes(tier)) == keccak256(bytes("C"))) {
            a = address(new VictimBridge(address(monitor)));
        } else {
            a = address(new LightweightBridge());
        }
        Vm.AccountAccess[] memory accs = vm.stopAndReturnStateDiff();
        Tally memory t = _tally(accs);
        console.log(
            string.concat("PROBE|DEPLOY|", tier, "|", vm.toString(a.code.length), "|", vm.toString(t.nNew), "|",
                vm.toString(t.nUpd), "|", vm.toString(t.nExtra), "|", vm.toString(t.nRead))
        );
    }

    // ------------------------------------------------------------------
    // OPERASI: deposit (user baru), withdraw (user terdaftar), swap
    // ------------------------------------------------------------------
    function test_ProbeOps() public {
        _probeTier("A", false);
        _probeTier("B", false);
        _probeTier("C", false);
        _probeTier("D", false);
        assertTrue(true);
    }

    function _probeTier(string memory tier, bool withMonitor) internal {
        withMonitor;
        _probeDeposit(tier);
        _probeWithdraw(tier);
        _probeSwap(tier);
    }

    function _probeDeposit(string memory tier) internal {
        // ---- DEPOSIT (user baru) : gas ----
        address u = _fresh();
        vm.startPrank(u);
        uint256 g = gasleft();
        _deposit(tier, u, 1 ether);
        uint256 gasDep = g - gasleft();
        vm.stopPrank();

        // ---- DEPOSIT (user baru) : counts ----
        address u2 = _fresh();
        vm.startStateDiffRecording();
        vm.startPrank(u2);
        _deposit(tier, u2, 1 ether);
        vm.stopPrank();
        Tally memory tDep = _tally(vm.stopAndReturnStateDiff());
        _log("OP", tier, "|deposit", gasDep, tDep);
    }

    function _probeWithdraw(string memory tier) internal {
        // ---- WITHDRAW : setup + gas ----
        address w = _fresh();
        vm.startPrank(w);
        _deposit(tier, w, 5 ether);
        vm.stopPrank();
        vm.startPrank(w);
        uint256 g = gasleft();
        _withdraw(tier, w, 1 ether);
        uint256 gasWd = g - gasleft();
        vm.stopPrank();

        // ---- WITHDRAW : counts ----
        address w2 = _fresh();
        vm.startPrank(w2);
        _deposit(tier, w2, 5 ether);
        vm.stopPrank();
        vm.startStateDiffRecording();
        vm.startPrank(w2);
        _withdraw(tier, w2, 1 ether);
        vm.stopPrank();
        Tally memory tWd = _tally(vm.stopAndReturnStateDiff());
        _log("OP", tier, "|withdraw", gasWd, tWd);
    }

    function _probeSwap(string memory tier) internal {
        // ---- SWAP : gas ----
        address s = _fresh();
        vm.startPrank(s);
        uint256 g = gasleft();
        _swap(tier, s, 1 ether);
        uint256 gasSw = g - gasleft();
        vm.stopPrank();

        // ---- SWAP : counts ----
        address s2 = _fresh();
        vm.startStateDiffRecording();
        vm.startPrank(s2);
        _swap(tier, s2, 1 ether);
        vm.stopPrank();
        Tally memory tSw = _tally(vm.stopAndReturnStateDiff());
        _log("OP", tier, "|swap", gasSw, tSw);
    }

    function _deposit(string memory tier, address, uint256 amt) internal {
        if (keccak256(bytes(tier)) == keccak256(bytes("A"))) {
            unoptBridge.deposit{value: amt}();
        } else if (keccak256(bytes(tier)) == keccak256(bytes("B"))) {
            staticBridge.deposit{value: amt}();
        } else if (keccak256(bytes(tier)) == keccak256(bytes("C"))) {
            victimBridge.deposit{value: amt}();
        } else {
            lightweightBridge.deposit{value: amt}();
        }
    }

    function _withdraw(string memory tier, address, uint256 amt) internal {
        if (keccak256(bytes(tier)) == keccak256(bytes("A"))) {
            unoptBridge.withdraw(amt);
        } else if (keccak256(bytes(tier)) == keccak256(bytes("B"))) {
            staticBridge.withdraw(uint96(amt));
        } else if (keccak256(bytes(tier)) == keccak256(bytes("C"))) {
            victimBridge.withdraw(uint96(amt));
        } else {
            lightweightBridge.withdraw(uint96(amt));
        }
    }

    function _swap(string memory tier, address, uint256 amt) internal {
        if (keccak256(bytes(tier)) == keccak256(bytes("A"))) {
            unoptBridge.swapETHForTokens{value: amt}();
        } else if (keccak256(bytes(tier)) == keccak256(bytes("B"))) {
            staticBridge.swapETHForTokens{value: amt}(0);
        } else if (keccak256(bytes(tier)) == keccak256(bytes("C"))) {
            victimBridge.swapETHForTokens{value: amt}(0);
        } else {
            lightweightBridge.swapETHForTokens{value: amt}(0);
        }
    }
}
