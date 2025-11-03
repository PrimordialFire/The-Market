# 🎯 IFX Terminal & MetaTrader 4 Usage Guide

## 🚀 **Perfect for Your IFX Terminal!**

I've created specialized **MQL4** versions of all Expert Advisors and Indicators specifically for your IFX Terminal and MetaTrader 4 platform.

---

## 📁 **MT4 Files Structure**

### **Expert Advisors (`mql/MT4_Experts/`)**
1. **`Advanced_MA_Crossover.mq4`** - Advanced MA crossover with filters and risk management
2. **`RSI_Divergence_Scanner.mq4`** - Automated divergence detection and trading

### **Indicators (`mql/MT4_Indicators/`)**
1. **`Multi_Timeframe_RSI.mq4`** - Multi-timeframe RSI with divergence visualization

---

## 🔧 **How to Install in IFX Terminal**

### **Step 1: Open IFX Terminal**
1. Launch your IFX Terminal
2. Make sure you're connected to your broker account

### **Step 2: Open MetaEditor**
1. Press **`F4`** or go to **Tools → MetaQuotes Language Editor**
2. MetaEditor window will open

### **Step 3: Create New Expert Advisor**
1. In MetaEditor: **File → New**
2. Select **Expert Advisor (template)**
3. Click **Next**
4. Give it a name (e.g., "Advanced_MA_Crossover")
5. Click **Next → Finish**

### **Step 4: Copy the Code**
1. Open the `.mq4` file from your `mql/MT4_Experts/` or `mql/MT4_Indicators/` folder
2. **Select all content** (Ctrl+A)
3. **Copy** (Ctrl+C)
4. Go back to MetaEditor
5. **Replace all content** in the editor with the copied code
6. **Save** (Ctrl+S)

### **Step 5: Compile**
1. Press **`F7`** or click **Compile** button
2. Check for any compilation errors in the **Toolbox** tab
3. If successful, you'll see "0 error(s), 0 warning(s)"

### **Step 6: Use on Chart**
1. Go back to IFX Terminal main window
2. In **Navigator** panel, find your compiled EA/Indicator
3. **Drag and drop** it onto a chart
4. Configure parameters in the dialog box
5. For EAs: Make sure **"Auto Trading"** button is enabled

---

## ⚙️ **Expert Advisor Configuration**

### **Advanced MA Crossover EA Settings**

#### **Moving Average Settings**
- **Fast MA Period**: 10 (default)
- **Slow MA Period**: 20 (default)
- **MA Method**: 1 (EMA), 0=SMA, 2=SMMA, 3=LWMA
- **Applied Price**: Close price

#### **Signal Filters**
- **Use Volume Filter**: true (recommended)
- **Volume Multiplier**: 1.2
- **Use Trend Filter**: true
- **Trend MA Period**: 50
- **Use RSI Filter**: true
- **RSI Period**: 14

#### **Risk Management**
- **Lot Size**: 0.1 (if not using auto lot)
- **Use Auto Lot**: true (recommended)
- **Risk Percent**: 2.0% (conservative)
- **Stop Loss**: 50 points
- **Take Profit**: 100 points
- **Use Trailing Stop**: true
- **Trailing Stop**: 30 points

### **RSI Divergence Scanner EA Settings**

#### **RSI Settings**
- **RSI Period**: 14
- **Overbought Level**: 70
- **Oversold Level**: 30

#### **Divergence Detection**
- **Lookback Period**: 5
- **Max Divergence Bars**: 60
- **Min Divergence Strength**: 2.0
- **Trade Regular Divergences**: true
- **Trade Hidden Divergences**: false (start conservative)

#### **Alert Settings**
- **Enable Alerts**: true
- **Play Sounds**: true
- **Show Divergence Lines**: true

---

## 📊 **Indicator Usage**

### **Multi-Timeframe RSI Indicator**

#### **Setup**
1. Drag indicator to any chart
2. Configure timeframes:
   - **Higher TF1**: 60 (1 Hour)
   - **Higher TF2**: 240 (4 Hours)
3. Set overbought/oversold levels as needed

#### **Reading the Indicator**
- **Blue Line**: Current timeframe RSI
- **Orange Line**: Higher timeframe 1 RSI
- **Green Dashed**: Higher timeframe 2 RSI
- **Red Background**: All timeframes overbought
- **Green Background**: All timeframes oversold
- **Divergence Lines**: Automatic detection

---

## 🎯 **Trading Strategy Examples**

### **Conservative MA Crossover Strategy**
```
Settings:
- Fast MA: 10 EMA
- Slow MA: 20 EMA  
- Risk: 1% per trade
- Volume Filter: ON
- Trend Filter: ON (50 EMA)
- Time Filter: Major sessions only
```

### **RSI Divergence Strategy**
```
Settings:
- RSI Period: 14
- Regular Divergences Only
- Min Strength: 2.5
- Risk: 2% per trade
- Combine with trend analysis
```

---

## 🛡️ **Safety Features Built-In**

### **Risk Management**
- ✅ **Automatic position sizing** based on account balance
- ✅ **Stop losses** on every trade
- ✅ **Take profit levels** for profit taking
- ✅ **Trailing stops** to protect profits
- ✅ **Maximum position limits** to control exposure

### **Filters to Reduce False Signals**
- ✅ **Volume confirmation** (avoid low volume breakouts)
- ✅ **Trend alignment** (trade with the trend)
- ✅ **RSI momentum** (avoid overbought/oversold extremes)
- ✅ **Time-based filtering** (trade during active hours)

---

## 📈 **Getting Started Checklist**

### **Before Live Trading**
- [ ] Test on **Demo Account** first
- [ ] Understand all EA parameters
- [ ] Set conservative risk levels (1-2%)
- [ ] Enable all safety filters initially
- [ ] Test with small lot sizes

### **Initial Settings (Conservative)**
- [ ] Risk Percent: 1.0%
- [ ] Max Positions: 1
- [ ] Use all filters (Volume, Trend, RSI)
- [ ] Enable trailing stops
- [ ] Start with major pairs (EURUSD, GBPUSD)

### **Monitoring**
- [ ] Check performance daily
- [ ] Monitor drawdown levels
- [ ] Adjust parameters based on results
- [ ] Keep trading journal
- [ ] Regular EA performance review

---

## 🔧 **Troubleshooting**

### **Compilation Errors**
- Check MQL4 syntax (different from MQL5)
- Ensure all brackets are closed
- Verify function names are correct
- Update MetaEditor if needed

### **EA Not Trading**
- Check if **Auto Trading** is enabled
- Verify account permissions
- Check minimum lot size requirements
- Ensure sufficient account balance
- Review trade time filters

### **No Alerts/Signals**
- Check alert settings in EA parameters
- Verify sound files exist
- Test with different symbols/timeframes
- Check filter settings (may be too restrictive)

---

## 💡 **Pro Tips for IFX Terminal**

### **Optimization**
1. Use **Strategy Tester** to backtest EAs
2. Run **Forward Testing** for 1-2 weeks
3. Test on **multiple currency pairs**
4. **Optimize parameters** for your trading style
5. Keep **detailed performance logs**

### **Best Practices**
1. **Start small** - use minimum lot sizes
2. **Monitor closely** for first few trades
3. **Don't over-optimize** - avoid curve fitting
4. **Keep it simple** - fewer parameters often work better
5. **Regular maintenance** - review and adjust monthly

---

## 🎉 **You're Ready to Trade!**

Your IFX Terminal is now equipped with professional-grade Expert Advisors and Indicators:

### ✅ **What You Have**
- **Advanced MA Crossover EA** - Automated trend following
- **RSI Divergence Scanner EA** - Counter-trend reversal signals  
- **Multi-Timeframe RSI Indicator** - Comprehensive momentum analysis
- **Full risk management** - Position sizing, stops, trailing
- **Multiple filters** - Volume, trend, momentum confirmation

### 🚀 **Next Steps**
1. **Install** the EAs in your IFX Terminal
2. **Test** on demo account first
3. **Configure** conservative settings initially
4. **Monitor** performance closely
5. **Scale up** gradually as you gain confidence

**Remember**: Always start with demo trading and small position sizes. Never risk more than you can afford to lose!

---

**Happy Trading with your IFX Terminal! 🎯📈**