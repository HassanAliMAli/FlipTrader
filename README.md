<div align="center">

# 🔄 FlipTrader EA

### A Perpetual Flip-Flop Trading Expert Advisor for MetaTrader 5

**No Take Profit · Trailing 10-Point Stop-Loss · Fully Automatic Market Flipping**

![MQL5](https://img.shields.io/badge/Language-MQL5-9B59B6.svg)
![MetaTrader 5](https://img.shields.io/badge/Platform-MetaTrader%205-1E88E5.svg)
![Version](https://img.shields.io/badge/Version-1.00-success.svg)
![License](https://img.shields.io/badge/License-FREE-27AE60.svg)
![Status](https://img.shields.io/badge/Status-Actively%20Maintained-informational.svg)

*Always in the market. Never sits in cash. Never chases. Just flips.*

</div>

---

## 📌 What Is FlipTrader?

**FlipTrader** is a self-contained **MQL5 Expert Advisor (EA)** for **MetaTrader 5** — built for **XAUUSD (Gold)** but configurable for any symbol. It keeps exactly **one market position open at all times**, and every time its trailing stop-loss is hit, it instantly **flips to the opposite direction** — forever.

No take profit. No grid. No martingale. No indicators. Just a razor-sharp trailing stop and instant flip execution.

### The Core Idea
> **"Ride winners until they turn, then ride the turn."**
> Profit is never predicted — it is *locked in* one trade at a time by a stop-loss that only ever moves in your favor.

---

## 🧠 How It Works

| Step | Action |
|---|---|
| **1** | Drop the EA on a chart → it instantly opens a **market BUY** at your lot size, **10-point stop-loss**, **no take profit**. |
| **2** | On **every tick**, the SL **trails** to stay exactly 10 points behind the market — for a BUY it only ever moves **up**. |
| **3** | When the SL is hit, the position closes and the EA **immediately** opens a **market SELL** at the same size. |
| **4** | The SELL trails its SL **down only**, keeping it 10 points above the market. |
| **5** | When that SL is hit → flips back to **BUY**. ♻️ Repeat forever. |

Because every step reacts to the **live tick stream inside the terminal**, execution happens in **milliseconds** — as fast as the market moves.

```
      ┌────────┐  SL hit    ┌────────┐  SL hit    ┌────────┐
  ──▶ │  BUY   │ ─────────▶ │  SELL  │ ─────────▶ │  BUY   │ ──▶ forever
      └────────┘            └────────┘            └────────┘
        SL trails up           SL trails down        SL trails up
```

---

## ✨ Key Features

- 🔁 **Perpetual flipping** — never exits the market, trades both directions automatically.
- 🎯 **No take profit** — profit is locked in solely by a one-direction trailing stop.
- 📈 **Trailing-only SL** — never widens risk, only tightens it.
- ⚡ **Millisecond execution** — tick-driven logic, no delays, no waiting for candles.
- 🛡️ **Smart stop handling** — automatically widens SL and retries if the broker rejects the stop distance (`TRADE_RETCODE_INVALID_STOPS`).
- 🏦 **Broker-aware** — respects stop-level, freeze-level, tick size, volume step and filling modes automatically.
- 🔀 **Direction configurable** — choose BUY or SELL for the very first trade.
- 🪄 **Magic number isolation** — run multiple copies on different symbols/charts without conflict.
- 🧹 **Minimal footprint** — zero dependencies beyond the standard `<Trade\Trade.mqh>` library.

---

## 🚀 Installation

1. Open MetaTrader 5 → menu **File → Open Data Folder**.
2. Navigate to `MQL5/Experts/`.
3. Copy `FlipTrader.mq5` into that folder.
4. Open the **MetaEditor** (press `F4`) → find the file under **Experts** → press **Compile (F7)** until it reads `0 errors, 0 warnings`.
5. Back in the terminal, drag **FlipTrader** from **Navigator → Expert Advisors** onto your **XAUUSD** chart.

> ⚠️ **Before using on a live account**: test thoroughly on a **demo account** first.

---

## ⚙️ Input Settings

Configure everything in the EA's **input window** (right-click the EA → Properties).

| Input | Default | Description |
|---|---|---|
| `InpLotSize` | `0.01` | Volume per trade |
| `InpSLPoints` | `10` | Stop distance in points (auto-widened if the broker demands) |
| `InpMagic` | `20260818` | Unique ID for EA trades — change it to run a second copy |
| `InpFirstDirection` | `BUY` | Direction of the very first trade |

---

## 🔍 Understanding "Points" on Gold

On **XAUUSD**, the terminal `Point` is `0.01`, so **10 points = 0.10 of price**.

If your broker enforces a **wider minimum stop distance**, the EA will automatically **double the distance and retry** until the order is accepted — then use that accepted distance for all trailing. You'll see each retry in the **Experts log**:

```
SL distance 0.10000 rejected (invalid stops) -> retrying with 0.20000
```

---

## ✅ Algo Trading Must Be Enabled

If the log shows `retcode=10027 AutoTrading disabled by client`, no trade will ever be sent. Enable it in **three** places:

1. **Tools → Options → Expert Advisors** → tick **Allow Algo Trading**.
2. **Tools → Options → Expert Advisors** → tick **Allow Algo Trading when the account is changed**.
3. Click the **Algo Trading** toolbar button until it turns **green**.

Then, in the **Navigator**, right-click the EA on your chart → **Properties** → tick **Allow Algo Trading** for the EA itself.

---

## 📊 Log Output (what to expect)

```
FlipTrader started. Symbol=XAUUSD Lot=0.01 SL=10 points (0.10000).
OPENED BUY volume=0.01 price=2350.00 SL=2349.90 distance=0.10 (no TP)
TRAILED BUY SL -> 2351.40
TRAILED BUY SL -> 2352.10
OPENED SELL volume=0.01 price=2355.00 SL=2355.10 distance=0.10 (no TP)
TRAILED SELL SL -> 2354.30
```

---

## ⚠️ Risks & Important Notes

- **No take profit is intentional** — a strong single-direction move produces one large winning trade; a choppy market produces many small 10-point losses. **This strategy can lose money.** Always trade demo first and size positions responsibly.
- If you **manually close** a position, the EA treats it like a stop-out and flips to the opposite direction on the next tick.
- The EA only works while **MT5 is running and logged in** — it is terminal-based, not server-based.
- Keep one position per chart: running two copies with the **same magic number** on the same symbol will cause conflicts. Use a unique `InpMagic` per copy.

---

## 🧰 Requirements

- MetaTrader 5 terminal (build 3000+ recommended)
- A broker account with **XAUUSD** (or any symbol) available for trading
- Algo trading enabled (see above)

---

## 📁 Project Structure

```
flip_trader/
└── FlipTrader.mq5    # The complete Expert Advisor (single-file, zero dependencies)
```

---

## 🤝 Contributing

Found a bug or have an idea to make FlipTrader better? Open an **issue** or submit a **pull request** — all contributions are welcome.

## 📜 License

This project is provided **free** for personal use. Use it at your own risk — the author is not responsible for any trading losses.

---

<div align="center">

⭐ **If FlipTrader works for you, give it a star!** ⭐

*Trading involves substantial risk of loss and is not suitable for every investor. Past performance is not indicative of future results.*

</div>
