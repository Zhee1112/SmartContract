// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @title BridgeWithSSTOREGuard
 * @dev Bridge dengan SSTORE-based reentrancy guard (mirip OpenZeppelin ReentrancyGuard).
 *      Digunakan sebagai benchmark untuk membandingkan gas dengan EIP-1153 TSTORE.
 */
contract BridgeWithSSTOREGuard {
    struct UserBalance {
        address userAddress;
        uint96 balance;
    }

    mapping(address => UserBalance) public userBalances;
    uint256 public totalDeposits;

    // SSTORE-based mutex (mirip OZ ReentrancyGuard)
    uint256 private _NOT_ENTERED = 1;
    uint256 private _ENTERED = 2;
    uint256 private _status;

    struct PoolReserves {
        uint96 ethReserve;
        uint96 tokenReserve;
    }

    // Likuiditas pool swap (untuk pengujian cakupan guard lintas fungsi
    // pada IncidentReplayTest — pola turunan Akropolis/Sentiment).
    PoolReserves public reserves;

    event Deposit(address indexed user, uint96 amount);
    event Withdraw(address indexed user, uint96 amount);
    event Swap(address indexed user, uint96 amountETHIn, uint96 amountTokenOut);

    error InsufficientBalance();
    error TransferFailed();
    error ReentrancyGuard();
    error ZeroAmount();
    error SlippageTooHigh();
    error InsufficientLiquidity();

    constructor() {
        _status = _NOT_ENTERED;
        reserves = PoolReserves({ethReserve: 100 ether, tokenReserve: 100000 * 10 ** 18});
    }

    modifier nonReentrant() {
        if (_status == _ENTERED) revert ReentrancyGuard();
        _status = _ENTERED;
        _;
        _status = _NOT_ENTERED;
    }

    function deposit() public payable {
        uint96 amount = uint96(msg.value);
        if (amount == 0) revert();

        UserBalance storage u = userBalances[msg.sender];
        u.userAddress = msg.sender;
        unchecked {
            u.balance += amount;
            totalDeposits += amount;
        }

        emit Deposit(msg.sender, amount);
    }

    function withdraw(uint96 amount) public nonReentrant {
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

    /**
     * @dev Swap TIDAK dipasangi nonReentrant: fungsi ini tidak melakukan call
     *      eksternal sehingga bukan vektor reentrancy menurut praktik standar
     *      (OZ ReentrancyGuard dipasang pada fungsi yang memanggil pihak lain).
     *      Konsekuensi terukur pada IncidentReplayTest: guard bersifat
     *      PER-FUNGSI — selama jendela callback withdraw, swap tetap bisa
     *      dipanggil pada varian ini, berbeda dengan varian kunci bersama
     *      (TSTORE inline / shared lock) yang mengunci seluruh kontrak.
     */
    function swapETHForTokens(uint96 minTokensOut) public payable {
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

    receive() external payable {}
}
