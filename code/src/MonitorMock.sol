// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @title MonitorMock
 * @author Skripsi - Optimasi Smart Contract
 * @notice Early Warning System (EWS) untuk mendeteksi anomali sandwich attack.
 * @dev Menggunakan EIP-1153 transient storage (TSTORE/TLOAD) untuk call depth tracking.
 *      Biaya: ~200 gas (2x TSTORE) vs ~22,900 gas (SSTORE cold + warm) sebelumnya.
 *      Auto-reset callDepth ke 0 setiap akhir transaksi (fitur EIP-1153).
 *
 *  Key Features:
 *   - On-chain Sandwich Attack Detection (Ta1 -> Tv -> Ta2 pattern)
 *   - Economic Penalty / Incentive-Based Deterrence (Lambda * P_detect basis points, CAP 100% amount)
 *   - EIP-1153 Transient Storage for gas-efficient reentrancy guard
 *   - Admin access control for parameter updates
 *   - Access control untuk SEMUA fungsi penulisan state (record, enterCall, exitCall,
 *     checkAnomaly): hanya admin atau bridge terdaftar (registerRecorder) — mencegah
 *     pihak luar memalsukan data deteksi (spoofing record).
 */
contract MonitorMock {
    // =========================================================
    // EIP-1153: TRANSIENT STORAGE SLOT untuk Call Depth Tracking
    // Slot 2 dipilih agar tidak konflik dengan slot VictimBridge (slot 1)
    // Reset OTOMATIS tiap akhir transaksi - tidak perlu SSTORE reset
    // =========================================================
    uint256 private constant CALL_DEPTH_SLOT = 2;

    // PARAMETER EKONOMI PERTAHANAN DINAMIS (Skala Basis Poin: 10000 = 100%)
    // P_detect adalah parameter KALIBRASI, bukan hasil ukur skripsi ini:
    //   - Liu et al. (2024, IEEE ICWS / GasTrace) melaporkan akurasi deteksi 96,73%
    //     (F1 95,71%) pada dataset serupa — dipakai sebagai baseline default 9600 bp.
    //   - Gogol et al. (2026) menunjukkan mayoritas flag berbasis heuristik berupa
    //     false positive — karena itu nilai ini WAJIB dikalibrasi ulang lewat
    //     updateParameters() pada lingkungan produksi, bukan dianggap pasti.
    uint256 public P_detect; // Probabilitas Deteksi HASIL KALIBRASI (9600 = 96%)
    uint256 public lambda;   // Faktor Penalti Risiko (e.g. 15000 = 1.5)

    // ACCESS CONTROL
    error NotAdmin();
    error NotAuthorizedRecorder();
    address public admin;

    // Bridge/relayer yang diizinkan menulis state EWS (dicegah pemalsuan data deteksi)
    mapping(address => bool) public isAuthorizedRecorder;

    modifier onlyAdmin() {
        if (msg.sender != admin) revert NotAdmin();
        _;
    }

    modifier onlyRecorder() {
        if (msg.sender != admin && !isAuthorizedRecorder[msg.sender]) revert NotAuthorizedRecorder();
        _;
    }

    // Riwayat Transaksi untuk simulasi MEV
    struct TransactionRecord {
        address sender;
        uint256 amount;
        uint256 blockNumber;
        uint8 txType; // 0 = Attacker Frontrun (Ta1), 1 = Victim (Tv), 2 = Attacker Backrun (Ta2)
    }

    TransactionRecord[] public txRecords;

    // EVENTS
    event AlertTriggered(string message, address indexed suspect, uint256 severity);
    event ParameterUpdated(uint256 newPDetect, uint256 newLambda);

    constructor() {
        admin = msg.sender;
        P_detect = 9600; // Default kalibrasi 96% (baseline Liu et al. 2024: 96,73%)
        lambda = 15000;  // Multiplier penalti 1.5
    }

    /**
     * @notice Mendaftarkan kontrak bridge/relayer yang boleh menulis state EWS (hanya admin).
     * @dev Tanpa pendaftaran ini, siapa pun bisa memalsukan record deteksi (spoofing).
     * @param recorder Alamat bridge yang didaftarkan.
     */
    function registerRecorder(address recorder) external onlyAdmin {
        isAuthorizedRecorder[recorder] = true;
    }

    /**
     * @notice Update parameter EWS (hanya admin).
     * @param _pDetect Probabilitas deteksi dalam basis poin (10000 = 100%).
     * @param _lambda Faktor penalti risiko dalam basis poin (15000 = 1.5x).
     */
    function updateParameters(uint256 _pDetect, uint256 _lambda) external onlyAdmin {
        P_detect = _pDetect;
        lambda = _lambda;
        emit ParameterUpdated(_pDetect, _lambda);
    }

    /**
     * @dev Mencatat transaksi ke EWS untuk pelacakan sandwich attack.
     *      Dibatasi admin/bridge terdaftar agar data deteksi tidak bisa dipalsukan.
     */
    function recordTransaction(address sender, uint256 amount, uint8 txType) external onlyRecorder {
        txRecords.push(TransactionRecord({
            sender: sender,
            amount: amount,
            blockNumber: block.number,
            txType: txType
        }));
    }

    /**
     * @dev Membersihkan riwayat transaksi untuk simulasi baru.
     */
    function clearRecords() external onlyAdmin {
        delete txRecords;
    }

    /**
     * @dev Menaikkan call depth via TSTORE (EIP-1153).
     * Biaya: ~100 gas (TSTORE) vs ~20,000 gas (SSTORE cold) sebelumnya.
     * Hanya bridge terdaftar/admin — transient storage otomatis reset tiap akhir transaksi,
     * sehingga tidak ada risiko DoS lintas transaksi.
     */
    function enterCall() external onlyRecorder {
        assembly {
            // TLOAD: baca call depth saat ini (100 gas)
            let depth := tload(CALL_DEPTH_SLOT)
            // TSTORE: simpan depth+1 (100 gas)
            tstore(CALL_DEPTH_SLOT, add(depth, 1))
        }
    }

    /**
     * @dev Menurunkan call depth via TSTORE (EIP-1153).
     * Biaya: ~100 gas (TSTORE) vs ~2,900 gas (SSTORE warm) sebelumnya.
     * Hanya bridge terdaftar/admin.
     */
    function exitCall() external onlyRecorder {
        assembly {
            // TLOAD: baca call depth saat ini (100 gas)
            let depth := tload(CALL_DEPTH_SLOT)
            // Hanya kurangi jika > 0
            if gt(depth, 0) {
                // TSTORE: simpan depth-1 (100 gas)
                tstore(CALL_DEPTH_SLOT, sub(depth, 1))
            }
        }
    }

    /**
     * @dev Getter call depth dari transient storage.
     * callDepth otomatis reset ke 0 setiap akhir transaksi (fitur EIP-1153).
     * @return depth Nilai call depth saat ini dari transient storage.
     */
    function callDepth() public view returns (uint256 depth) {
        assembly {
            depth := tload(CALL_DEPTH_SLOT)
        }
    }

    /**
     * @dev Fungsi pengecekan anomali dinamis — fokus pada deteksi On-chain Sandwich Attack.
     * Catatan: Deteksi reentrancy kini ditangani oleh VictimBridge.nonReentrantTransient
     *          menggunakan TSTORE/TLOAD (EIP-1153) secara langsung dan lebih efisien.
     *
     * @return mustRevert Apakah transaksi harus dibatalkan (true = revert).
     * @return anomalyScore Skor keparahan anomali dalam basis poin (0-10000, 0 = aman).
     */
    function checkAnomaly(address sender, uint256 amount, uint8 txType) external onlyRecorder returns (bool, uint256) {
        // GUARD REENTRANCY: baca call depth dari transient storage (EIP-1153).
        // Bridge memanggil enterCall() SEBELUM checkAnomaly(), sehingga depth >= 2
        // berarti panggilan ini terjadi di dalam frame lain (nested) → blokir.
        // (Sebelumnya fungsi ini selalu mengembalikan false sehingga guard mati.)
        if (callDepth() >= 2) {
            emit AlertTriggered("REENTRANCY: nested call depth >= 2", sender, 10000);
            return (true, 0);
        }

        // DETEKSI MEV / SANDWICH ATTACK (Ta1 -> Tv -> Ta2)
        // Periksa riwayat transaksi pada blok yang sama
        uint256 length = txRecords.length;
        if (length > 0 && txType == 1) { // Jika ini adalah transaksi Korban (Tv)
            TransactionRecord memory lastTx = txRecords[length - 1];

            // Periksa jika transaksi sebelumnya adalah Frontrun (Ta1) di blok yang sama
            if (lastTx.blockNumber == block.number && lastTx.txType == 0) {
                emit AlertTriggered("WARNING: Speculative MEV Sandwich Detected (Ta1 -> Tv)!", sender, P_detect);
                return (false, P_detect); // Kembalikan probabilitas deteksi (96%)
            }
        }

        return (false, 0); // Aman
    }

    /**
     * @dev Menghitung penalti ekonomi dinamis berdasarkan formula:
     * Penalty = min(Amount * (lambda * P_detect / 100,000,000), Amount)
     * CAP 100%: λ×P (mis. 1,5 × 0,96 = 1,44 → 144%) selalu dipotong pada 100% amount,
     * sehingga penalti tidak pernah melampaui nilai transaksi yang dikirim penyerang.
     * @param amount Nilai transaksi yang dikenakan penalti.
     * @param anomalyScore Skor anomali dalam basis poin (0-10000).
     * @return penalty Nilai penalti dalam wei (dibatasi maksimal = amount).
     */
    function calculatePenalty(uint256 amount, uint256 anomalyScore) public view returns (uint256) {
        if (anomalyScore == 0) return 0;
        uint256 penalty = (amount * lambda * anomalyScore) / 100000000;
        return penalty > amount ? amount : penalty;
    }

    function txRecordsLength() external view returns (uint256) {
        return txRecords.length;
    }
}
