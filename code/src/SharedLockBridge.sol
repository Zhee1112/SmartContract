// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./LockHub.sol";

/**
 * @title SharedLockBridge
 * @author Skripsi - Optimasi Smart Contract
 * @notice Varian guard ke-4: kunci TSTORE BERSAMA (cross-function + cross-contract).
 * @dev Basis BridgeStaticOnly (pemetaan slot terkompresi + CEI + custom error),
 *      ditambah satu kunci EIP-1153 yang dibagi lewat LockHub:
 *       - withdraw DAN swap memakai kunci yang sama (cakupan lintas fungsi),
 *       - kunci juga dibagi dengan kontrak peer (cakupan lintas kontrak).
 *
 *  Deposit sengaja TANPA kunci: panggilan deposit selama callback hanya
 *  menambah dana penyerang sendiri (pola Grim Finance 2021 diuji di sini —
 *  diizinkan semua varian, kerugian nol) — guard dirancang mengekstrak nilai,
 *  bukan memblokir semua panggilan.
 */
contract SharedLockBridge {
    error InsufficientBalance();
    error TransferFailed();
    error ZeroAmount();
    error InsufficientLiquidity();
    error SlippageTooHigh();

    struct UserBalance {
        address userAddress; // 20 bytes
        uint96 balance;      // 12 bytes
    }

    struct PoolReserves {
        uint96 ethReserve;
        uint96 tokenReserve;
    }

    mapping(address => UserBalance) public userBalances;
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

        UserBalance storage u = userBalances[msg.sender];
        u.userAddress = msg.sender;
        unchecked {
            u.balance += amount;
        }

        emit Deposit(msg.sender, amount);
    }

    function withdraw(uint96 amount) public {
        // 1. KUNCI BERSAMA — berlaku untuk seluruh anggota LockHub
        hub.enter();

        // 2. CHECKS & EFFECTS (CEI)
        UserBalance storage u = userBalances[msg.sender];
        if (u.balance < amount) revert InsufficientBalance();
        unchecked {
            u.balance -= amount;
        }

        // 3. INTERACTIONS — selama jendela ini kunci tetap terkunci
        (bool success, ) = msg.sender.call{value: amount}("");
        if (!success) revert TransferFailed();

        hub.exit();

        emit Withdraw(msg.sender, amount);
    }

    function swapETHForTokens(uint96 minTokensOut) public payable {
        // Kunci yang sama dengan withdraw → cakupan lintas fungsi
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

    /// @notice Total aset bridge — TANPA guard (varian 5 menambahkan guard view).
    function totalAssets() public view returns (uint256) {
        return address(this).balance;
    }

    receive() external payable {}
}
