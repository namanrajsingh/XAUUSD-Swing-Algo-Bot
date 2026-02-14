# Gold Swing Algo - MQL5 Conversion Guide

## Overview
This Expert Advisor (EA) is a direct conversion of your Pine Script strategy to MQL5 for MetaTrader 5.

---

## Installation Instructions

### 1. Copy the EA file
- Copy `GoldSwingAlgo.mq5` to your MetaTrader 5 data folder:
  - **Windows**: `C:\Users\[YourName]\AppData\Roaming\MetaQuotes\Terminal\[ID]\MQL5\Experts\`
  - **Mac**: Go to MetaTrader 5 → File → Open Data Folder → MQL5 → Experts

### 2. Compile the EA
- Open MetaEditor (F4 in MT5)
- Find `GoldSwingAlgo.mq5` in the Navigator
- Press F7 to compile
- Check for any errors (should compile cleanly)

### 3. Attach to Chart
- Drag the EA from Navigator onto your Gold chart (XAUUSD)
- Configure the parameters (see below)
- Enable "Allow Algo Trading" button in MT5

---

## Input Parameters

| Parameter | Default | Description |
|-----------|---------|-------------|
| **RiskPercent** | 1.0 | Risk percentage per trade (1% = risk $1 on $100 account) |
| **EmaFast** | 8 | Fast EMA period |
| **EmaSlow** | 33 | Slow EMA period |
| **EmaTrend** | 65 | Trend EMA period |
| **RsiLength** | 14 | RSI calculation period |
| **MaLength** | 14 | Moving average period for RSI smoothing |
| **TradeDirection** | Both | Long Only / Short Only / Both |
| **StartDate** | 1970.01.01 | Backtest start date |
| **EndDate** | 2170.12.31 | Backtest end date |

---

## Key Differences: Pine Script vs MQL5

### 1. **Indicator Calculation**
- **Pine Script**: Built-in functions (`ta.ema()`, `ta.rsi()`)
- **MQL5**: Uses indicator handles (`iMA()`, `iRSI()`)

### 2. **Position Management**
- **Pine Script**: `strategy.position_size`
- **MQL5**: `PositionSelect()` and `PositionGetInteger()`

### 3. **Execution**
- **Pine Script**: Runs on bar close by default
- **MQL5**: Uses `OnTick()` but checks for new bar with `static datetime lastBarTime`

### 4. **Logging**
- **Pine Script**: `log.warning()`, `log.info()`
- **MQL5**: `Print()`

---

## Strategy Logic (Unchanged)

### Long Entry Conditions:
✅ Latest crossover is bullish (fastEMA crossed above slowEMA)  
✅ Fast EMA > Slow EMA  
✅ Slow EMA > Trend EMA  
✅ RSI > 70.6  
✅ No existing position  
✅ Within date range  

### Long Exit Conditions:
✅ RSI Moving Average < 40

### Short Trades:
⚠️ **Currently DISABLED** (commented out) - matching your Pine Script

---

## Position Sizing Explanation

```
Risk Amount = Initial Capital × Risk% / 100
            = $100 × 1% / 100
            = $1.00

Virtual Risk Points = ATR(14) × 1.5

Position Size (Lots) = Risk Amount / (Virtual Risk Points × Point Value)
```

**Example for Gold:**
- ATR = $20
- Virtual Risk = $20 × 1.5 = $30
- Point Value ≈ $0.01 (for 0.01 lot)
- Position Size = $1 / ($30 × 0.01) = 3.33 mini lots

⚠️ **IMPORTANT**: This sizing method does NOT guarantee exactly 1% risk unless you add actual stop losses!

---

## Known Limitations

### 1. **No Hard Stop Loss**
The EA currently exits based on RSI signals only. Consider adding:
```cpp
double stopLoss = price - (atr * 1.5);  // For long positions
```

### 2. **Minimum Lot Size**
The EA enforces broker minimum lot sizes. On some brokers, this might be 0.01 lots.

### 3. **Point Value Calculation**
Works for standard Gold symbols (XAUUSD). For different symbols, verify `SYMBOL_TRADE_TICK_VALUE`.

### 4. **Fill Type**
Uses `ORDER_FILLING_FOK` (Fill or Kill). If orders fail, try:
- `ORDER_FILLING_IOC` (Immediate or Cancel)
- `ORDER_FILLING_RETURN`

---

## Backtesting in MT5

### Using Strategy Tester:

1. **Open Strategy Tester** (Ctrl + R)
2. **Select**:
   - Expert Advisor: `GoldSwingAlgo`
   - Symbol: XAUUSD
   - Period: Your preferred timeframe (e.g., H4, Daily)
   - Date Range: Custom or All Available
3. **Settings**:
   - Initial Deposit: $100 (to match Pine Script)
   - Execution: Every tick / 1-minute OHLC
4. **Click Start**

### Important Backtest Settings:
- ✅ Enable **Visual Mode** to see trades in real-time
- ✅ Check **Optimization** to test different EMA/RSI values
- ✅ Review **Report** tab for detailed statistics

---

## Enabling Short Trades

To enable short trades, **uncomment** lines 197-218 in the code:

```cpp
//--- SHORT ENTRY
if(shortCondition && inDateRange && shortOK && !hasPosition)
{
   double price = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(trade.Sell(qty, _Symbol, price, 0, 0, "Short Entry"))
   {
      Print("SHORT ENTRY | RSI: ", DoubleToString(rsiValue, 2));
   }
}

//--- SHORT EXIT
if(hasPosition && positionType == POSITION_TYPE_SELL && rsiMA > 50)
{
   if(trade.PositionClose(_Symbol))
   {
      Print("SHORT EXIT | RSI MA: ", DoubleToString(rsiMA, 2));
   }
}
```

---

## Troubleshooting

### "Invalid stops" error:
- Your broker requires minimum stop loss distance
- Add: `trade.SetDeviationInPoints(50);`

### "Not enough money" error:
- Position size too large for account balance
- Reduce `RiskPercent` or increase `initialCapital`

### "Off quotes" error:
- Market is closed or no liquidity
- Wait for market open

### Orders not executing:
- Check **Auto Trading** button is enabled
- Verify **Allow DLL imports** in settings
- Check Expert Advisor logs (Toolbox → Experts tab)

---

## Recommended Improvements

### 1. Add Stop Loss & Take Profit
```cpp
double stopLoss = price - (atr * 1.5);
double takeProfit = price + (atr * 3.0);  // 2:1 risk/reward
trade.Buy(qty, _Symbol, price, stopLoss, takeProfit, "Long Entry");
```

### 2. Add Trailing Stop
```cpp
if(hasPosition && positionType == POSITION_TYPE_BUY)
{
   double currentSL = PositionGetDouble(POSITION_SL);
   double newSL = SymbolInfoDouble(_Symbol, SYMBOL_BID) - (atr * 1.5);
   if(newSL > currentSL)
      trade.PositionModify(_Symbol, newSL, PositionGetDouble(POSITION_TP));
}
```

### 3. Add Money Management
Track account equity instead of fixed $100:
```cpp
double currentEquity = AccountInfoDouble(ACCOUNT_EQUITY);
double riskAmount = currentEquity * RiskPercent / 100.0;
```

---

## Testing Checklist

- [ ] Compiles without errors
- [ ] Backtests on XAUUSD (Gold)
- [ ] Long entries trigger correctly
- [ ] Long exits trigger on RSI MA < 40
- [ ] Position sizing is reasonable
- [ ] No duplicate positions opened
- [ ] Logs show entry/exit messages

---

## Support & Modifications

### Common Customizations:

1. **Change initial capital tracking:**
   - Modify `double initialCapital = 100.0;` to use account equity

2. **Adjust RSI thresholds:**
   - Line 154: `rsiValue > 70.6` → Change to your preferred value
   - Line 157: `rsiMA < 48` → Adjust for short entries

3. **Add additional filters:**
   - Time-of-day filter
   - Day-of-week filter
   - Volatility filter

---

## Performance Notes

**Expected behavior:**
- EA only trades on new bar formation
- One position at a time (no pyramiding)
- Logs all entries/exits to Experts tab

**If you see unexpected behavior:**
1. Check Journal tab for errors
2. Verify indicator handles are valid
3. Test on demo account first
4. Compare with Pine Script backtest results

---

## Files Included

1. **GoldSwingAlgo.mq5** - Main Expert Advisor file
2. **README.md** - This documentation

---

## License & Disclaimer

This EA is a direct conversion of your Pine Script strategy. 

⚠️ **DISCLAIMER**: 
- Test thoroughly on demo account before live trading
- Past performance does not guarantee future results
- Trading involves risk of loss
- The $100 initial capital is very small for real trading

---

## Version History

**v1.00** - Initial MQL5 conversion
- Exact Pine Script logic preserved
- Long trades only (short commented out)
- Basic position sizing based on ATR
- No hard stop losses (signal-based exits only)

---

## Next Steps

1. ✅ Compile and test on Strategy Tester
2. ✅ Run optimization on EMA/RSI parameters
3. ✅ Add stop loss protection
4. ✅ Test on demo account
5. ✅ Gradually increase capital allocation
