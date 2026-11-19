// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./LockHub.sol";

/**
 * @title ViewGuardedBridge
 * @author Skripsi - Optimasi Smart Contract
 * @notice Varian guard ke-5: kunci TSTORE bersama + VIEW-GUARD (baca-saja terkunci).
 * @dev Sama dengan SharedLockBridge, tetapi semua fungsi view yang membaca
 *      state jembatan REVERT saat kunci terkunci (error ViewLocked).
 *
 *  Mengatasi reentrancy READ-ONLY (insiden Curve/Vyper 2023): kontrak dependen
 *  membaca view korban di jendela callback dan menerima nilai basi. Dengan
 *  view-guard, bacaan selama jendela DITOLAK sehingga tidak ada nilai basi
 *  yang bisa diamati atau dikonsumsi kontrak lain.
 *
 *  Trade-off (jujur): guard juga menolak pembacaan sah selama jendela callback
 *  (integrator yang membaca di dalam transaksi akan revert) — inilah biaya
 *  pencegahan pada dimensi baca-saja.
 *
 *  Catatan: mapping sengaja PRIVATE agar tidak ada getter otomatis yang
 *  membocorkan state tanpa guard — semua bacaan melewati balanceOf/totalAssets.
 */
contract ViewGuardedBridge {
    error InsufficientBalance();
    error TransferFailed();
    error ZeroAmount();
    error InsufficientLiquidity();
    error SlippageTooHigh();
    error ViewLocked();

    struct UserBalance {
        address userAddress; // 20 bytes
        uint96 balance;      // 12 bytes
    }

    struct PoolReserves {
        uint96 ethReserve;
        uint96 tokenReserve;
    }

    mapping(address => UserBalance) private _userBalances;
    PoolReserves public reserves;

    LockHub public immutable hub;
    address public immutable admin;

    event Deposit(address indexed user, uint96 amount);
    event Withdraw(address indexed user, uint96 amount);
    event Swap(address indexed user, uint96 amountETHIn, uint96 amountTokenOut);

    constructor(address _hub) {
        admin = msg.sender;
        hub = LockHub(_hub);
        reserves = PoolReserves({ethReserve: 100 ether, tokenReserve: 100000 * 10 ** 18});
    }

    function deposit() public payable {
        uint96 amount = uint96(msg.value);
        if (amount == 0) revert ZeroAmount();

        UserBalance storage u = _userBalances[msg.sender];
        u.userAddress = msg.sender;
        unchecked {
            u.balance += amount;
        }

        emit Deposit(msg.sender, amount);
    }

    function withdraw(uint96 amount) public {
        hub.enter();

        UserBalance storage u = _userBalances[msg.sender];
        if (u.balance < amount) revert InsufficientBalance();
        unchecked {
            u.balance -= amount;
        }

        (bool success, ) = msg.sender.call{value: amount}("");
        if (!success) revert TransferFailed();

        hub.exit();

        emit Withdraw(msg.sender, amount);
    }

    function swapETHForTokens(uint96 minTokensOut) public payable {
        hub.enter();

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

        hub.exit();

        emit Swap(msg.sender, amountIn, amountOut);
    }

    // ===================== VIEW-GUARD =====================

    /// @notice Saldo — REVERT saat kunci terkunci (tidak ada nilai basi).
    function balanceOf(address a) public view returns (uint96) {
        if (hub.isLocked()) revert ViewLocked();
        return _userBalances[a].balance;
    }

    /// @notice Total aset — REVERT saat kunci terkunci.
    function totalAssets() public view returns (uint256) {
        if (hub.isLocked()) revert ViewLocked();
        return address(this).balance;
    }

    receive() external payable {}
}
