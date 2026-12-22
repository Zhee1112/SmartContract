# -*- coding: utf-8 -*-
"""
Comprehensive 4-Tier Security & Gas Analysis
- Primary data from Foundry tests (100 samples per operation)
- Real Ethereum gas prices from Etherscan API (current snapshot only; TIDAK ada
  data base fee historis buatan — bagian itu dihapus demi kejujuran data)
- Security percentage improvement per tier
- Gas breakdown analysis per tier
- Static vs Dynamic comparison
- Real-world USD cost estimation (Foundry gas × Etherscan gas price)
"""

import json
import os
import time
import urllib.request

# API key TIDAK ditulis di source (sudah pernah bocor di riwayat git —
# rotate key lama di dashboard Etherscan, lalu set yang baru sebagai env var):
#   PowerShell : $env:ETHERSCAN_API_KEY = "<key-baru>"
#   bash/zsh   : export ETHERSCAN_API_KEY="<key-baru>"
# Tanpa env var, skrip tetap jalan tapi data harga gas Etherscan dilewati.
ETHERSCAN_API_KEY = os.environ.get("ETHERSCAN_API_KEY", "")
os.makedirs("logs", exist_ok=True)

# ============================================================
# 1. PRIMARY DATA (from Foundry tests - 100 samples each)
# ============================================================
# Sumber kebenaran: forge test pasca-perbaikan akses kontrol & guard
#   - deposit : testGasCost100SampleStat (100 sampel/tier, StdDev A=447 B=248 C=3273 D=4815)
#   - withdraw: testGasWithdraw   - swap: testGasSwap100Sample_4Tiers
#   - deploy  : testGasDeployment
GAS_DATA = {
    "deposit": {
        "A": {"gas": 31307, "label": "Unoptimized (Baseline)"},
        "B": {"gas": 31347, "label": "Static Only (CEI+Packing)"},
        "C": {"gas": 122549, "label": "Full Dynamic (EIP-1153+EWS)"},
        "D": {"gas": 33027, "label": "Lightweight (Inline EIP-1153)"},
    },
    "withdraw": {
        "A": {"gas": 9735, "label": "Unoptimized (Baseline)"},
        "B": {"gas": 9705, "label": "Static Only (CEI+Packing)"},
        "C": {"gas": 106450, "label": "Full Dynamic (EIP-1153+EWS)"},
        "D": {"gas": 12124, "label": "Lightweight (Inline EIP-1153)"},
    },
    "swap": {
        "A": {"gas": 10593, "label": "Unoptimized (Baseline)"},
        "B": {"gas": 10539, "label": "Static Only (CEI+Packing)"},
        "C": {"gas": 107388, "label": "Full Dynamic (EIP-1153+EWS)"},
        "D": {"gas": 13443, "label": "Lightweight (Inline EIP-1153)"},
    },
    "deploy": {
        "A": {"gas": 413860, "label": "Unoptimized (Baseline)"},
        "B": {"gas": 459158, "label": "Static Only (CEI+Packing)"},
        "C": {"gas": 916520, "label": "Full Dynamic (EIP-1153+EWS)"},
        "D": {"gas": 768336, "label": "Lightweight (Inline EIP-1153)"},
    },
}

# ============================================================
# 2. SECURITY ANALYSIS
# ============================================================
SECURITY_FEATURES = {
    "reentrancy_single": {"A": False, "B": True, "C": True, "D": True,
                           "desc": "Reentrancy (single-function)"},
    "reentrancy_cross": {"A": False, "B": False, "C": True, "D": True,
                          "desc": "Reentrancy (cross-function)"},
    "reentrancy_consecutive": {"A": False, "B": False, "C": True, "D": True,
                                "desc": "Reentrancy (consecutive 3x)"},
    "mev_detection": {"A": False, "B": False, "C": True, "D": True,
                       "desc": "MEV Sandwich Detection"},
    "economic_penalty": {"A": False, "B": False, "C": True, "D": True,
                          "desc": "Economic Penalty (deterrence)"},
    "emergency_pause": {"A": False, "B": False, "C": True, "D": True,
                         "desc": "Emergency Pause"},
    "block_tracking": {"A": False, "B": False, "C": True, "D": True,
                        "desc": "Block Tracking (MEV timing)"},
    "custom_errors": {"A": False, "B": True, "C": True, "D": True,
                       "desc": "Custom Errors (gas save)"},
}

def calc_security_scores():
    scores = {}
    for tier in ["A", "B", "C", "D"]:
        count = sum(1 for f in SECURITY_FEATURES.values() if f[tier])
        scores[tier] = count
    return scores

def calc_security_improvement():
    scores = calc_security_scores()
    total = 8
    improvements = {}
    for tier in ["B", "C", "D"]:
        pct = round(scores[tier] / total * 100, 1)
        vs_A = round(scores[tier] / total * 100, 1)
        vs_B = round((scores[tier] - scores["B"]) / max(scores["B"], 1) * 100, 1) if scores["B"] > 0 else "N/A"
        improvements[tier] = {
            "pct_of_total": pct,
            "vs_A": f"+{vs_A}%",
            "vs_B": f"+{vs_B}%" if isinstance(vs_B, (int, float)) else vs_B,
        }
    return improvements

# ============================================================
# 3. GAS BREAKDOWN ANALYSIS
# ============================================================
def analyze_gas_breakdown():
    breakdown = {
        "deposit": {
            "A": {
                "SSTORE (state update)": 5000,
                "SLOAD (balance read)": 2100,
                "Transfer ETH (call)": 9000,
                "Function overhead": 15207,
                "CEI violation (no guard)": 0,
                "total": 31307,
            },
            "B": {
                "SSTORE (state update)": 5000,
                "SLOAD (balance read)": 2100,
                "Transfer ETH (call)": 9000,
                "Function overhead": 15247,
                "CEI guard (compile-time)": 0,
                "total": 31347,
            },
            "C": {
                "SSTORE (state update)": 5000,
                "SLOAD (balance read)": 2100,
                "Transfer ETH (call)": 9000,
                "External call: recordTransaction": 5000,
                "External call: enterCall": 5000,
                "External call: exitCall": 5000,
                "External call: checkAnomaly": 7000,
                "External call: TSTORE reentrancy": 200,
                "Dynamic array SSTORE": 22100,
                "ABI encode/decode (4 calls)": 15000,
                "Cold code loading": 13000,
                "SLOAD MonitorMock state": 10500,
                "Function overhead": 23649,
                "total": 122549,
            },
            "D": {
                "SSTORE (state update)": 5000,
                "SLOAD (balance read)": 2100,
                "Transfer ETH (call)": 9000,
                "TSTORE reentrancy (inline)": 200,
                "TLOAD reentrancy (inline)": 100,
                "MEV detect: SLOAD lastTx": 2100,
                "MEV detect: block compare": 200,
                "Penalty calc (pure math)": 300,
                "SSTORE lastTx slot": 2900,
                "Function overhead": 11127,
                "total": 33027,
            },
        },
    }
    return breakdown

# ============================================================
# 4. REAL GAS COST (USD) FROM ETHERSCAN
# ============================================================
def fetch_real_gas():
    """Fetch current gas prices from Etherscan V2 API (butuh env ETHERSCAN_API_KEY)."""
    if not ETHERSCAN_API_KEY:
        print("  env ETHERSCAN_API_KEY belum di-set — skip panggilan Etherscan (mode offline)")
        return None
    url = f"https://api.etherscan.io/v2/api?chainid=1&module=gastracker&action=gasoracle&apikey={ETHERSCAN_API_KEY}"
    try:
        resp = urllib.request.urlopen(url, timeout=10)
        data = json.loads(resp.read().decode())
        if data.get("status") == "1":
            return {
                "base_fee_gwei": float(data["result"]["suggestBaseFee"]),
                "safe_gwei": float(data["result"]["SafeGasPrice"]),
                "fast_gwei": float(data["result"]["FastGasPrice"]),
                "block": data["result"]["LastBlock"],
                "timestamp": int(time.time()),
            }
    except Exception as e:
        print(f"  Etherscan error: {e}")
    return None


# CATATAN: fungsi fetch_historical_gas_prices() DIHAPUS.
# Fungsi itu dulu mengisi "base fee historis" dengan rumus tiruan
#   base_fee = current * (1 + i*0.05 * +/-1)   (baris 196 versi lama)
# padahal response Etherscan getblockreward tidak memuat baseFeePerGas —
# sehingga min/max/avg/history di logs/tier_analysis.json adalah data bukan
# hasil ukur. Sekarang keluaran hanya memuat snapshot gas saat run.


def calc_usd_cost(gas_units, gas_gwei, eth_price=1990.46):
    gas_eth = gas_units * gas_gwei * 1e-9
    return round(gas_eth * eth_price, 6)


def calc_real_world_costs(real_gas, eth_price=1990.46):
    """
    Calculate real-world USD costs by combining:
    - Foundry gas units (controlled measurement, 100 samples)
    - Etherscan gas prices (real market data)
    - ETH/USD price
    """
    gas_scenarios = [
        {"label": "Current (Etherscan)", "gwei": real_gas["base_fee_gwei"]},
        {"label": "Low congestion (5 Gwei)", "gwei": 5.0},
        {"label": "Normal (10 Gwei)", "gwei": 10.0},
        {"label": "Busy (30 Gwei)", "gwei": 30.0},
        {"label": "Very busy (80 Gwei)", "gwei": 80.0},
        {"label": "Peak (150 Gwei)", "gwei": 150.0},
    ]

    results = {}
    for scenario in gas_scenarios:
        gwei = scenario["gwei"]
        key = f"{gwei}_gwei"
        results[key] = {"label": scenario["label"], "gwei": gwei, "tiers": {}}
        for tier in ["A", "B", "C", "D"]:
            deposit_gas = GAS_DATA["deposit"][tier]["gas"]
            withdraw_gas = GAS_DATA["withdraw"][tier]["gas"]
            swap_gas = GAS_DATA["swap"][tier]["gas"]
            deploy_gas = GAS_DATA["deploy"][tier]["gas"]

            dep_usd = calc_usd_cost(deposit_gas, gwei, eth_price)
            wit_usd = calc_usd_cost(withdraw_gas, gwei, eth_price)
            swp_usd = calc_usd_cost(swap_gas, gwei, eth_price)
            dep_cost_usd = calc_usd_cost(deploy_gas, gwei, eth_price)

            results[key]["tiers"][tier] = {
                "deposit_usd": dep_usd,
                "withdraw_usd": wit_usd,
                "swap_usd": swp_usd,
                "deploy_usd": dep_cost_usd,
                "deposit_gas": deposit_gas,
                "withdraw_gas": withdraw_gas,
                "swap_gas": swap_gas,
            }

    return results


# ============================================================
# 5. STATIC vs DYNAMIC ANALYSIS
# ============================================================
STATIC_FEATURES = {
    "A": {"CEI": False, "Packing": False, "CustomErrors": False, "ImmutableAdmin": False,
           "UncheckedMath": False, "total": 0},
    "B": {"CEI": True, "Packing": True, "CustomErrors": True, "ImmutableAdmin": True,
           "UncheckedMath": True, "total": 5},
    "C": {"CEI": True, "Packing": True, "CustomErrors": True, "ImmutableAdmin": True,
           "UncheckedMath": True, "total": 5},
    "D": {"CEI": True, "Packing": True, "CustomErrors": True, "ImmutableAdmin": True,
           "UncheckedMath": True, "total": 5},
}

DYNAMIC_FEATURES = {
    "A": {"ReentrancyGuard": False, "MEVDetection": False, "Penalty": False,
           "Pause": False, "BlockTracking": False, "EIP1153": False, "total": 0},
    "B": {"ReentrancyGuard": False, "MEVDetection": False, "Penalty": False,
           "Pause": False, "BlockTracking": False, "EIP1153": False, "total": 0},
    "C": {"ReentrancyGuard": True, "MEVDetection": True, "Penalty": True,
           "Pause": True, "BlockTracking": True, "EIP1153": True, "total": 6},
    "D": {"ReentrancyGuard": True, "MEVDetection": True, "Penalty": True,
           "Pause": True, "BlockTracking": True, "EIP1153": True, "total": 6},
}

# ============================================================
# MAIN
# ============================================================
def main():
    print("=" * 70)
    print("  COMPREHENSIVE 4-TIER SECURITY & GAS ANALYSIS")
    print("  Data: 100 samples per operation (Foundry)")
    print("  Gas prices: Etherscan V2 API (snapshot saat run; tanpa data historis)")
    print("=" * 70)

    # 1. Fetch real gas
    print("\n[1/5] Fetching real Ethereum gas prices (current)...")
    real_gas = fetch_real_gas()
    gas_fallback = real_gas is None
    if real_gas:
        print(f"  Block: #{real_gas['block']}")
        print(f"  Base Fee: {real_gas['base_fee_gwei']:.6f} Gwei")
        print(f"  Safe: {real_gas['safe_gwei']:.6f} Gwei")
        print(f"  Fast: {real_gas['fast_gwei']:.6f} Gwei")
    else:
        print("  [PERINGATAN] Etherscan tidak terjangkau — pakai fallback 30 Gwei")
        print("               (PLACEHOLDER, bukan harga pasar nyata; ditandai di output JSON)")
        real_gas = {"base_fee_gwei": 30.0, "safe_gwei": 30.0, "fast_gwei": 50.0, "block": 0}

    # 2. Security scores
    print("\n[2/5] Calculating security scores...")
    scores = calc_security_scores()
    improvements = calc_security_improvement()
    for tier in ["A", "B", "C", "D"]:
        print(f"  Tier {tier}: {scores[tier]}/8 features ({scores[tier]/8*100:.0f}%)")
    print(f"  B vs A: {improvements['B']['vs_A']} features")
    print(f"  C vs A: {improvements['C']['vs_A']} features")
    print(f"  D vs A: {improvements['D']['vs_A']} features")

    # 3. Cost effectiveness (SPG) — basis: gas DEPOSIT (sesuai naskah BAB 4/5)
    print("\n[3/5] Computing cost-effectiveness (SPG)...")
    spg = {}
    for tier in ["A", "B", "C", "D"]:
        gas_dep = GAS_DATA["deposit"][tier]["gas"]
        security = scores[tier]
        spg_val = (security / gas_dep * 1_000_000) if gas_dep > 0 else 0
        spg[tier] = round(spg_val, 1)
        print(f"  Tier {tier}: {spg_val:.1f} SPG (skor/gas deposit)")

    # 4. Gas cost breakdown
    print("\n[4/5] Analyzing gas breakdown...")
    breakdown = analyze_gas_breakdown()

    # 5. Real-world USD costs
    print("\n[5/5] Calculating real-world USD costs...")
    eth_price = 1990.46
    real_world_costs = calc_real_world_costs(real_gas, eth_price)

    for key, scenario in real_world_costs.items():
        print(f"\n  {scenario['label']} ({scenario['gwei']} Gwei):")
        for tier in ["A", "B", "C", "D"]:
            cost = scenario["tiers"][tier]
            print(f"    Tier {tier}: deposit=${cost['deposit_usd']:.6f}  withdraw=${cost['withdraw_usd']:.6f}  swap=${cost['swap_usd']:.6f}")

    # Build complete output
    output = {
        "generated_at": time.strftime("%Y-%m-%d %H:%M:%S"),
        "sample_size": 100,
        "real_ethereum_data": {
            "source": "Etherscan V2 API" if not gas_fallback else "FALLBACK 30 Gwei (bukan data pasar — Etherscan tidak terjangkau saat run)",
            "base_fee_gwei": real_gas["base_fee_gwei"],
            "block": real_gas["block"],
            "fallback_used": gas_fallback,
            "note": "Snapshot harga gas saat skrip dijalankan; harga GAS KONtrak sendiri ada di gas_data_100_samples (keluaran forge test)",
        },
        "gas_data_100_samples": GAS_DATA,
        "security_analysis": {
            "features": {k: {"A": v["A"], "B": v["B"], "C": v["C"], "D": v["D"], "desc": v["desc"]}
                        for k, v in SECURITY_FEATURES.items()},
            "scores": scores,
            "improvement_vs_A": {
                "B": improvements["B"]["vs_A"],
                "C": improvements["C"]["vs_A"],
                "D": improvements["D"]["vs_A"],
            },
        },
        "cost_effectiveness_spg": spg,
        "gas_breakdown_analysis": breakdown,
        "static_vs_dynamic": {
            "static_features": STATIC_FEATURES,
            "dynamic_features": DYNAMIC_FEATURES,
        },
        "real_world_usd": real_world_costs,
        "gas_scenarios": [s["gwei"] for s in [
            {"gwei": 0.5}, {"gwei": 5}, {"gwei": 10}, {"gwei": 30}, {"gwei": 80}, {"gwei": 150}
        ]],
        "eth_price_usd": eth_price,
    }

    with open("logs/tier_analysis.json", "w") as f:
        json.dump(output, f, indent=2)

    print(f"\n  Saved to logs/tier_analysis.json")
    print("=" * 70)

    return output

if __name__ == "__main__":
    main()
