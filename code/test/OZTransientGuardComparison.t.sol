// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuardTransient.sol";
import "../src/BridgeWithSSTOREGuard.sol";
import "../src/VictimBridge.sol";
import "../src/LightweightBridge.sol";
import "../src/MonitorMock.sol";

// ============================================================================
// FASE 1 - Pembanding resmi OpenZeppelin ReentrancyGuardTransient
//
// Menjawab komentar pembimbing (4/12/2026, poin 1):
//   "Bandingkan kontrak kamu dengan ReentrancyGuardTransient dari
//    OpenZeppelin, bukan hanya dengan versi yang kamu tulis sendiri.
//    Apa yang berbeda dari sisi cakupan dan biaya?"
//
// Sumber pembanding: lib/openzeppelin-contracts v5.7.0 (tag resmi,
// lisensi MIT) - kontrak asli OpenZeppelin, BUKAN tulisan peneliti.
//
// Dua aspek diukur:
//   A. BIAYA   - gas deploy/deposit/withdraw/swap dengan protokol yang sama
//                dengan pengukuran tier (100 alamat unik per operasi).
//   B. CAKUPAN - matriks 4 kelas reentrancy:
//                K1 single-function, K2 cross-function, K3 cross-contract,
//                K4 read-only - pada konfigurasi praktik standar OZ
//                (modifier hanya pada fungsi bersangkutan) dan konfigurasi
//                penuh (modifier pada seluruh fungsi kritis).
//
// Angka resmi Tier A–D TIDAK berubah; suite ini menambahkan pembanding.
// ============================================================================

interface IOZBridge {
    function deposit() external payable;
    function withdraw(uint96 amount) external;
    function swapETHForTokens(uint96 minTokensOut) external payable;
    function getBalance(address user) external view returns (uint96);
}

/// @dev Bridge pembanding #1 - memakai ReentrancyGuardTransient ASLI
///      OpenZeppelin (v5.7.0) dengan KONFIGURASI PRAKTIK STANDAR OZ:
///      modifier nonReentrant HANYA pada withdraw (satu-satunya fungsi yang
///      melakukan call eksternal, mengikuti panduan resmi OZ ReentrancyGuard).
contract OZBridgeStandar is ReentrancyGuardTransient, IOZBridge {
    struct UserBalance {
        address userAddress;
        uint96 balance;
    }

    mapping(address => UserBalance) public userBalances;
    uint256 public totalDeposits;

    struct PoolReserves {
        uint96 ethReserve;
        uint96 tokenReserve;
    }

    PoolReserves public reserves;

    event Deposit(address indexed user, uint96 amount);
    event Withdraw(address indexed user, uint96 amount);
    event Swap(address indexed user, uint96 amountETHIn, uint96 amountTokenOut);

    error InsufficientBalance();
    error TransferFailed();
    error ZeroAmount();
    error SlippageTooHigh();
    error InsufficientLiquidity();

    constructor() {
        reserves = PoolReserves({ethReserve: 100 ether, tokenReserve: 100000 * 10 ** 18});
    }

    function deposit() public payable override {
        uint96 amount = uint96(msg.value);
        if (amount == 0) revert ZeroAmount();

        UserBalance storage u = userBalances[msg.sender];
        u.userAddress = msg.sender;
        unchecked {
            u.balance += amount;
            totalDeposits += amount;
        }

        emit Deposit(msg.sender, amount);
    }

    function withdraw(uint96 amount) public override nonReentrant {
        UserBalance storage u = userBalances[msg.sender];
        if (u.balance < amount) revert InsufficientBalance();

        unchecked {
            u.balance -= amount;
            totalDeposits -= amount;
        }

        (bool success, ) = msg.sender.call{value: amount}("");
        if (!success) revert TransferFailed();

        emit Withdraw(msg.sender, amount);
    }

    /// @dev Swap TANPA modifier pada konfigurasi standar: tidak ada call
    ///      eksternal, sehingga mengikuti panduan OZ fungsi ini tidak wajib
    ///      dipasangi. Konsekuensi kelas-2 (cross-function) terukur pada
    ///      testCakupanK2_* di bawah.
    function swapETHForTokens(uint96 minTokensOut) public payable override {
        uint96 amountIn = uint96(msg.value);
        if (amountIn == 0) revert ZeroAmount();

        PoolReserves memory r = reserves;
        uint96 amountOut = uint96(
            (uint256(r.tokenReserve) * uint256(amountIn)) /
            (uint256(r.ethReserve) + uint256(amountIn))
        );
        if (amountOut < minTokensOut) revert SlippageTooHigh();
        if (amountOut >= r.tokenReserve) revert InsufficientLiquidity();

        unchecked {
            reserves = PoolReserves(r.ethReserve + amountIn, r.tokenReserve - amountOut);
        }

        emit Swap(msg.sender, amountIn, amountOut);
    }

    function getBalance(address user) external view override returns (uint96) {
        return userBalances[user].balance;
    }

    receive() external payable {}
}

/// @dev Bridge pembanding #2 - konfigurasi PENUH: modifier nonReentrant
///      pada seluruh fungsi kritis (withdraw + swap) dan nonReentrantView
///      pada pembacaan view. Menunjukkan cakupan maksimum yang mampu
///      dicapai guard OZ bila dipasang menyeluruh.
contract OZBridgePenuh is ReentrancyGuardTransient, IOZBridge {
    struct UserBalance {
        address userAddress;
        uint96 balance;
    }

    mapping(address => UserBalance) public userBalances;
    uint256 public totalDeposits;

    struct PoolReserves {
        uint96 ethReserve;
        uint96 tokenReserve;
    }

    PoolReserves public reserves;

    event Deposit(address indexed user, uint96 amount);
    event Withdraw(address indexed user, uint96 amount);
    event Swap(address indexed user, uint96 amountETHIn, uint96 amountTokenOut);

    error InsufficientBalance();
    error TransferFailed();
    error ZeroAmount();
    error SlippageTooHigh();
    error InsufficientLiquidity();

    constructor() {
        reserves = PoolReserves({ethReserve: 100 ether, tokenReserve: 100000 * 10 ** 18});
    }

    function deposit() public payable override {
        uint96 amount = uint96(msg.value);
        if (amount == 0) revert ZeroAmount();

        UserBalance storage u = userBalances[msg.sender];
        u.userAddress = msg.sender;
        unchecked {
            u.balance += amount;
            totalDeposits += amount;
        }

        emit Deposit(msg.sender, amount);
    }

    function withdraw(uint96 amount) public override nonReentrant {
        UserBalance storage u = userBalances[msg.sender];
        if (u.balance < amount) revert InsufficientBalance();

        unchecked {
            u.balance -= amount;
            totalDeposits -= amount;
        }

        (bool success, ) = msg.sender.call{value: amount}("");
        if (!success) revert TransferFailed();

        emit Withdraw(msg.sender, amount);
    }

    function swapETHForTokens(uint96 minTokensOut) public payable override nonReentrant {
        uint96 amountIn = uint96(msg.value);
        if (amountIn == 0) revert ZeroAmount();

        PoolReserves memory r = reserves;
        uint96 amountOut = uint96(
            (uint256(r.tokenReserve) * uint256(amountIn)) /
            (uint256(r.ethReserve) + uint256(amountIn))
        );
        if (amountOut < minTokensOut) revert SlippageTooHigh();
        if (amountOut >= r.tokenReserve) revert InsufficientLiquidity();

        unchecked {
            reserves = PoolReserves(r.ethReserve + amountIn, r.tokenReserve - amountOut);
        }

        emit Swap(msg.sender, amountIn, amountOut);
    }

    function getBalance(address user) external view override nonReentrantView returns (uint96) {
        return userBalances[user].balance;
    }

    receive() external payable {}
}

/// @dev Penjelajah (probe) untuk matriks cakupan: menyerang bridge A dari
///      dalam callback receive() dengan empat mode sesuai kelas reentrancy.
contract OZProbeAttacker {
    IOZBridge public target; // bridge A yang diserang
    IOZBridge public peer; // bridge lain (kelas 3)
    uint8 public mode; // 1=withdraw ulang, 2=swap, 3=view, 4=peer withdraw
    bool public armed;

    bool public callOk;
    bool public callReverted;
    bytes public lastReason;

    constructor(address payable _target) {
        target = IOZBridge(_target);
    }

    function setMode(uint8 _mode) external {
        mode = _mode;
        armed = true;
    }

    function setPeer(address payable _peer) external {
        peer = IOZBridge(_peer);
    }

    /// @dev Deposit + withdraw ke bridge A; withdraw memicu receive() di
    ///      tengah jendela kunci (in-transaction guard aktif).
    function start(uint96 amount) external payable {
        require(msg.value >= amount, "need funds");
        target.deposit{value: amount}();
        target.withdraw(amount);
    }

    function depositKe(address payable b, uint96 amount) external payable {
        IOZBridge(b).deposit{value: amount}();
    }

    receive() external payable {
        if (!armed) return;
        armed = false; // cegah rekursi tak terbatas dari hasil transfer

        if (mode == 1) {
            // K1: deposit kecil lalu coba withdraw lagi di dalam callback
            target.deposit{value: 1 ether}();
            try target.withdraw(uint96(1 ether)) {
                callOk = true;
            } catch (bytes memory reason) {
                callReverted = true;
                lastReason = reason;
            }
        } else if (mode == 2) {
            // K2: fungsi lain (swap) dipanggil selama callback withdraw
            try target.swapETHForTokens{value: 0.01 ether}(0) {
                callOk = true;
            } catch (bytes memory reason) {
                callReverted = true;
                lastReason = reason;
            }
        } else if (mode == 3) {
            // K4: pembacaan view selama callback withdraw
            try target.getBalance(address(this)) {
                callOk = true;
            } catch (bytes memory reason) {
                callReverted = true;
                lastReason = reason;
            }
        } else if (mode == 4) {
            // K3: menarik dari bridge LAIN selama callback bridge A
            try peer.withdraw(uint96(1 ether)) {
                callOk = true;
            } catch (bytes memory reason) {
                callReverted = true;
                lastReason = reason;
            }
        }
    }
}

contract OZTransientGuardComparison is Test {
    OZBridgeStandar public ozStandar;
    OZBridgePenuh public ozPenuh;
    BridgeWithSSTOREGuard public sstoreBridge;
    VictimBridge public tierC;
    LightweightBridge public tierD;
    MonitorMock public monitor;

    bytes32 constant GUARD_ERR = keccak256(abi.encodeWithSignature("ReentrancyGuardReentrantCall()"));

    function setUp() public {
        monitor = new MonitorMock();
        ozStandar = new OZBridgeStandar();
        ozPenuh = new OZBridgePenuh();
        sstoreBridge = new BridgeWithSSTOREGuard();
        tierC = new VictimBridge(address(monitor));
        monitor.registerRecorder(address(tierC));
        tierD = new LightweightBridge();

        vm.deal(address(ozStandar), 10000 ether);
        vm.deal(address(ozPenuh), 10000 ether);
        vm.deal(address(sstoreBridge), 10000 ether);
        vm.deal(address(tierC), 10000 ether);
        vm.deal(address(tierD), 10000 ether);
    }

    // ------------------------------------------------------------------
    // A. BIAYA - protokol 100 alamat unik per operasi (sama dengan
    //    GasStatsTest: keccak(abi.encode(i)), beda offset per operasi).
    // ------------------------------------------------------------------

    function _mean(uint256[] memory arr) internal pure returns (uint256) {
        uint256 sum = 0;
        for (uint256 i = 0; i < arr.length; i++) {
            sum += arr[i];
        }
        return sum / arr.length;
    }

    function _logSet(string memory label, uint256[] memory oz, uint256[] memory st, uint256[] memory c, uint256[] memory d) internal view {
        console.log("==================================================");
        console.log(label);
        console.log(string.concat("  OZ ReentrancyGuardTransient v5.7.0: ", vm.toString(_mean(oz)), " gas"));
        console.log(string.concat("  SSTORE guard (tulisan peneliti)    : ", vm.toString(_mean(st)), " gas"));
        console.log(string.concat("  Tier C (VictimBridge)              : ", vm.toString(_mean(c)), " gas"));
        console.log(string.concat("  Tier D (LightweightBridge)         : ", vm.toString(_mean(d)), " gas"));
        console.log(string.concat("  Delta OZ - SSTORE                 : ", vm.toString(int256(_mean(oz)) - int256(_mean(st))), " gas"));
        console.log("==================================================");
    }

    function testGas_Deposit_OZ_SSTORE_TierC_TierD_100Samples() public {
        uint256 N = 100;
        uint256[] memory oz = new uint256[](N);
        uint256[] memory st = new uint256[](N);
        uint256[] memory c = new uint256[](N);
        uint256[] memory d = new uint256[](N);

        for (uint256 i = 0; i < N; i++) {
            address user = address(uint160(uint256(keccak256(abi.encode("ozdep", i)))));
            vm.deal(user, 10 ether);

            vm.startPrank(user);
            uint256 g = gasleft();
            ozStandar.deposit{value: 1 ether}();
            oz[i] = g - gasleft();

            g = gasleft();
            sstoreBridge.deposit{value: 1 ether}();
            st[i] = g - gasleft();

            g = gasleft();
            tierC.deposit{value: 1 ether}();
            c[i] = g - gasleft();

            g = gasleft();
            tierD.deposit{value: 1 ether}();
            d[i] = g - gasleft();
            vm.stopPrank();
        }

        _logSet("GAS DEPOSIT - OZ vs pembanding internal (n=100 per kontrak)", oz, st, c, d);
        assertTrue(_mean(oz) > 0, "mean gas deposit OZ harus positif");
    }

    function testGas_Withdraw_OZ_SSTORE_TierC_TierD_100Samples() public {
        uint256 N = 100;
        uint256[] memory oz = new uint256[](N);
        uint256[] memory st = new uint256[](N);
        uint256[] memory c = new uint256[](N);
        uint256[] memory d = new uint256[](N);

        for (uint256 i = 0; i < N; i++) {
            address user = address(uint160(uint256(keccak256(abi.encode("ozwd", i)))));
            vm.deal(user, 50 ether);

            vm.prank(user);
            ozStandar.deposit{value: 5 ether}();
            vm.prank(user);
            sstoreBridge.deposit{value: 5 ether}();
            vm.prank(user);
            tierC.deposit{value: 5 ether}();
            vm.prank(user);
            tierD.deposit{value: 5 ether}();

            vm.startPrank(user);
            uint256 g = gasleft();
            ozStandar.withdraw(1 ether);
            oz[i] = g - gasleft();

            g = gasleft();
            sstoreBridge.withdraw(1 ether);
            st[i] = g - gasleft();

            g = gasleft();
            tierC.withdraw(1 ether);
            c[i] = g - gasleft();

            g = gasleft();
            tierD.withdraw(1 ether);
            d[i] = g - gasleft();
            vm.stopPrank();
        }

        _logSet("GAS WITHDRAW - OZ vs pembanding internal (n=100 per kontrak)", oz, st, c, d);
        assertTrue(_mean(oz) > 0, "mean gas withdraw OZ harus positif");
    }

    function testGas_Swap_OZ_SSTORE_TierC_TierD_100Samples() public {
        uint256 N = 100;
        uint256[] memory oz = new uint256[](N);
        uint256[] memory st = new uint256[](N);
        uint256[] memory c = new uint256[](N);
        uint256[] memory d = new uint256[](N);

        for (uint256 i = 0; i < N; i++) {
            address user = address(uint160(uint256(keccak256(abi.encode("ozswap", i)))));
            vm.deal(user, 10 ether);

            vm.startPrank(user);
            uint256 g = gasleft();
            ozStandar.swapETHForTokens{value: 0.1 ether}(0);
            oz[i] = g - gasleft();

            g = gasleft();
            sstoreBridge.swapETHForTokens{value: 0.1 ether}(0);
            st[i] = g - gasleft();

            g = gasleft();
            tierC.swapETHForTokens{value: 0.1 ether}(0);
            c[i] = g - gasleft();

            g = gasleft();
            tierD.swapETHForTokens{value: 0.1 ether}(0);
            d[i] = g - gasleft();
            vm.stopPrank();
        }

        _logSet("GAS SWAP - OZ vs pembanding internal (n=100 per kontrak)", oz, st, c, d);
        assertTrue(_mean(oz) > 0, "mean gas swap OZ harus positif");
    }

    function testGas_Deploy_OZ_SSTORE_TierC_TierD_100Samples() public {
        uint256 N = 100;
        uint256[] memory oz = new uint256[](N);
        uint256[] memory st = new uint256[](N);
        uint256[] memory c = new uint256[](N);
        uint256[] memory d = new uint256[](N);

        for (uint256 i = 0; i < N; i++) {
            uint256 g = gasleft();
            new OZBridgeStandar();
            oz[i] = g - gasleft();

            g = gasleft();
            new BridgeWithSSTOREGuard();
            st[i] = g - gasleft();

            g = gasleft();
            new VictimBridge(address(monitor));
            c[i] = g - gasleft();

            g = gasleft();
            new LightweightBridge();
            d[i] = g - gasleft();
        }

        _logSet("GAS DEPLOY (creation) - OZ vs pembanding internal (n=100)", oz, st, c, d);

        // ECS / initcode: panjang creation code + biaya initcode EIP-3860
        // (32.000 base + 2 gas per 32-byte word) sebagai konteks on-chain.
        uint256 ozLen = type(OZBridgeStandar).creationCode.length;
        uint256 stLen = type(BridgeWithSSTOREGuard).creationCode.length;
        console.log(string.concat("Initcode OZ: ", vm.toString(ozLen), " bytes"));
        console.log(string.concat("Initcode SSTORE: ", vm.toString(stLen), " bytes"));
        console.log(string.concat("ECS OZ (EIP-3860): ", vm.toString(32000 + 2 * ((ozLen + 31) / 32)), " gas"));
        console.log(string.concat("ECS SSTORE (EIP-3860): ", vm.toString(32000 + 2 * ((stLen + 31) / 32)), " gas"));
        assertTrue(ozLen > 0 && stLen > 0, "creation code terbaca");
    }

    // ------------------------------------------------------------------
    // B. CAKUPAN - matriks 4 kelas reentrancy (K1–K4)
    // ------------------------------------------------------------------

    function testCakupanK1_SingleFunction_OZ_Memblokir() public {
        OZProbeAttacker atk = new OZProbeAttacker(payable(address(ozStandar)));
        atk.setMode(1);
        vm.deal(address(atk), 20 ether);

        atk.start{value: 5 ether}(uint96(5 ether));

        assertTrue(atk.callReverted(), "K1: withdraw ulang di callback harus ditolak guard OZ");
        assertFalse(atk.callOk(), "K1: withdraw ulang tidak boleh lolos");
        assertEq(keccak256(atk.lastReason()), GUARD_ERR, "K1: revert harus ReentrancyGuardReentrantCall()");
        console.log("K1 single-function : DIBLOKIR guard OZ (ReentrancyGuardReentrantCall)");
    }

    function testCakupanK2_CrossFunction_Standar_Lolos() public {
        OZProbeAttacker atk = new OZProbeAttacker(payable(address(ozStandar)));
        atk.setMode(2);
        vm.deal(address(atk), 20 ether);

        atk.start{value: 5 ether}(uint96(5 ether));

        assertTrue(atk.callOk(), "K2 (standar): swap tanpa modifier lolos selama callback withdraw");
        console.log("K2 cross-function, konfig standar : LOLOS (swap tak dipasangi modifier)");
    }

    function testCakupanK2_CrossFunction_Penuh_Terblokir() public {
        OZProbeAttacker atk = new OZProbeAttacker(payable(address(ozPenuh)));
        atk.setMode(2);
        vm.deal(address(atk), 20 ether);

        atk.start{value: 5 ether}(uint96(5 ether));

        assertTrue(atk.callReverted(), "K2 (penuh): swap dengan modifier harus ditolak");
        assertEq(keccak256(atk.lastReason()), GUARD_ERR, "K2 (penuh): revert harus guard OZ");
        console.log("K2 cross-function, konfig penuh : DIBLOKIR (semua fungsi kritis dipasangi)");
    }

    function testCakupanK3_CrossContract_OZ_Lolos() public {
        OZBridgeStandar peerBridge = new OZBridgeStandar();
        OZProbeAttacker atk = new OZProbeAttacker(payable(address(ozStandar)));
        atk.setPeer(payable(address(peerBridge)));
        vm.deal(address(atk), 20 ether);

        // attacker menyetor dana ke bridge B (peer) lebih dulu
        vm.startPrank(address(atk));
        atk.depositKe{value: 1 ether}(payable(address(peerBridge)), uint96(1 ether));
        vm.stopPrank();

        atk.setMode(4);
        atk.start{value: 5 ether}(uint96(5 ether));

        assertTrue(atk.callOk(), "K3: kunci OZ bersifat per-kontrak - panggilan ke bridge lain lolos");
        console.log("K3 cross-contract : LOLOS (mutex OZ tidak berlaku lintas kontrak)");
        console.log("  -> pembanding Tier D shared-lock (LockHub) terblokir: IncidentReplay baris 06/07");
    }

    function testCakupanK4_ReadOnly_Standar_Lolos() public {
        OZProbeAttacker atk = new OZProbeAttacker(payable(address(ozStandar)));
        atk.setMode(3);
        vm.deal(address(atk), 20 ether);

        atk.start{value: 5 ether}(uint96(5 ether));

        assertTrue(atk.callOk(), "K4 (standar): pembacaan view lolos selama callback");
        console.log("K4 read-only, konfig standar : LOLOS (view tanpa nonReentrantView)");
    }

    function testCakupanK4_ReadOnly_Penuh_Terblokir() public {
        OZProbeAttacker atk = new OZProbeAttacker(payable(address(ozPenuh)));
        atk.setMode(3);
        vm.deal(address(atk), 20 ether);

        atk.start{value: 5 ether}(uint96(5 ether));

        assertTrue(atk.callReverted(), "K4 (penuh): view dengan nonReentrantView harus ditolak");
        assertEq(keccak256(atk.lastReason()), GUARD_ERR, "K4 (penuh): revert harus guard OZ");
        console.log("K4 read-only, konfig penuh : DIBLOKIR (nonReentrantView dipasang manual)");
    }
}
