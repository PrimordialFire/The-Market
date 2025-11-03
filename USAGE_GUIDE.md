# 🚀 Algorithmic Trading Platform - Complete Usage Guide

## 📋 Table of Contents
1. [Quick Start](#quick-start)
2. [Python Components](#python-components)
3. [Pine Scripts (TradingView)](#pine-scripts-tradingview)
4. [MQL Expert Advisors (MetaTrader)](#mql-expert-advisors-metatrader)
5. [API Setup](#api-setup)
6. [Live Trading](#live-trading)
7. [Troubleshooting](#troubleshooting)

---

## ⚡ Quick Start

### 1. **Run the Demo**
```bash
cd C:\Users\hp\Documents\Chapel
py simple_demo.py
```
This shows working examples of strategies, indicators, and risk management.

### 2. **Platform Overview**
Your platform includes:
- 🐍 **Python**: Binance/Alpaca APIs, strategies, backtesting
- 🌲 **Pine Script**: TradingView indicators and strategies
- 🤖 **MQL**: MetaTrader Expert Advisors and indicators

---

## 🐍 Python Components

### **Installation**
```bash
# Install required packages
py -m pip install pandas numpy requests websocket-client python-binance alpaca-trade-api backtrader matplotlib plotly fastapi uvicorn
```

### **File Structure**
```
src/
├── brokers/
│   ├── binance_trader.py    # Binance crypto trading
│   └── alpaca_trader.py     # Alpaca stock trading
├── strategies/
│   └── moving_average_crossover.py  # MA crossover strategy
└── backtesting/
    └── backtest_engine.py   # Backtrader integration
```

### **Basic Usage Examples**

#### **1. Binance Crypto Trading**
```python
from src.brokers.binance_trader import BinanceTrader

# Initialize (testnet for demo)
trader = BinanceTrader(
    api_key="your_api_key",
    api_secret="your_api_secret", 
    testnet=True
)

# Get price
price = trader.get_symbol_price('BTCUSDT')
print(f"BTC Price: ${price}")

# Place order (testnet)
order = trader.place_market_order('BTCUSDT', 'BUY', 0.001)

# Start real-time data
trader.start_kline_stream('BTCUSDT', '1m')
```

#### **2. Alpaca Stock Trading**
```python
from src.brokers.alpaca_trader import AlpacaTrader

# Initialize (paper trading)
trader = AlpacaTrader(
    api_key="your_api_key",
    api_secret="your_api_secret",
    paper=True
)

# Get quote
quote = trader.get_quote('AAPL')
print(f"AAPL: ${quote['ask']}")

# Place order (paper)
order = trader.place_market_order('AAPL', 1, 'buy')

# Get historical data
data = trader.get_historical_data('AAPL', '1Day', '1M')
```

#### **3. Moving Average Strategy**
```python
from src.strategies.moving_average_crossover import MovingAverageCrossoverStrategy

strategy = MovingAverageCrossoverStrategy(
    fast_period=10,
    slow_period=20,
    ma_type='EMA',
    stop_loss=0.02,
    take_profit=0.06
)

# Generate signals with your data
signals = strategy.generate_signals(data)
```

#### **4. Backtesting**
```python
from src.backtesting.backtest_engine import BacktestEngine

engine = BacktestEngine(initial_cash=10000)
engine.add_data('AAPL', your_data)
engine.add_strategy(MovingAverageCrossoverStrategy, fast=10, slow=20)

results = engine.run_backtest()
engine.plot_results()
```

---

## 🌲 Pine Scripts (TradingView)

### **Available Scripts**
1. **`ma_crossover_advanced.pine`** - Advanced MA crossover with filters
2. **`rsi_divergence_scanner.pine`** - RSI divergence detection  
3. **`multi_timeframe_strategy.pine`** - Multi-timeframe trend following

### **How to Use Pine Scripts**

#### **Step 1: Open TradingView**
1. Go to [TradingView.com](https://tradingview.com)
2. Open any chart (e.g., BTCUSD, AAPL)

#### **Step 2: Access Pine Editor**
1. Press `Alt + E` or click "Pine Editor" at bottom
2. Click "New" to create new script

#### **Step 3: Add Script**
1. Open any `.pine` file from `pine_scripts/` folder
2. Copy all the content
3. Paste into Pine Editor
4. Click "Save" and give it a name

#### **Step 4: Add to Chart**
1. Click "Add to Chart"
2. Configure parameters in Settings
3. Set up alerts if needed

### **Pine Script Features**

#### **MA Crossover Advanced**
- Multiple MA types (SMA, EMA, WMA, VWMA, RMA)
- Volume confirmation filter
- Trend filter using longer MA
- RSI confluence filter
- ATR-based dynamic stop losses
- Visual signals and information table
- Customizable alerts

#### **RSI Divergence Scanner** 
- Regular and hidden divergences
- Configurable pivot detection
- Divergence strength calculation
- Visual divergence lines
- Overbought/oversold background
- Real-time alerts

#### **Multi-Timeframe Strategy**
- 3 timeframe trend confirmation
- Pullback entries in strong trends
- Multiple exit conditions
- Position sizing based on equity
- Performance statistics
- Visual trend indication

---

## 🤖 MQL Expert Advisors (MetaTrader)

### **Available EAs and Indicators**

#### **Expert Advisors (`mql/Experts/`)**
1. **`Advanced_MA_Crossover.mq5`** - Automated MA crossover trading
2. **`RSI_Divergence_Scanner.mq5`** - Automated divergence trading

#### **Indicators (`mql/Indicators/`)**
1. **`Multi_Timeframe_RSI.mq5`** - RSI with divergence detection

### **How to Use MQL Files**

#### **Step 1: Install MetaTrader 5**
1. Download from [MetaQuotes](https://www.metaquotes.net/en/metatrader5)
2. Install and create demo account

#### **Step 2: Open MetaEditor**
1. In MetaTrader 5, press `F4` or go to Tools → MetaQuotes Language Editor
2. Create new project or open existing file

#### **Step 3: Load MQL File**
1. File → Open → Navigate to your `mql/` folder
2. Open the desired `.mq5` file
3. Press `F7` to compile
4. Check for any compilation errors

#### **Step 4: Use on Chart**
1. Go back to MetaTrader 5 main window
2. In Navigator, find your compiled EA/Indicator
3. Drag it to a chart
4. Configure parameters in the dialog
5. For EAs: Enable "Auto Trading" button

### **MQL Features**

#### **Advanced MA Crossover EA**
- Multiple MA types and filters
- Volume confirmation
- Trend and RSI filters
- Automatic lot sizing
- Trailing stop loss
- Time-based trading filter
- Maximum position limits

#### **RSI Divergence Scanner EA**
- Regular and hidden divergences
- Configurable detection parameters
- Multiple alert methods
- Automatic trading
- Risk management
- Position size adjustment

#### **Multi-Timeframe RSI Indicator**
- 3 timeframes displayed
- Automatic divergence detection
- Visual divergence lines
- Background coloring
- Alert system

---

## 🔑 API Setup

### **Binance API Setup**

#### **Step 1: Create Account**
1. Go to [Binance.com](https://binance.com)
2. Sign up and complete verification

#### **Step 2: Generate API Key**
1. Go to Account → API Management
2. Create new API key
3. Enable "Spot & Margin Trading"
4. Add IP restrictions for security
5. Save API Key and Secret **securely**

#### **Step 3: Test with Testnet**
1. Go to [Testnet Binance](https://testnet.binance.vision)
2. Generate testnet API keys
3. Use testnet for initial testing

### **Alpaca API Setup**

#### **Step 1: Create Account** 
1. Go to [Alpaca.markets](https://alpaca.markets)
2. Sign up for free account

#### **Step 2: Generate API Keys**
1. Go to Dashboard → API Keys  
2. Generate new key pair
3. Note the Paper Trading endpoint
4. Save keys securely

### **Environment Variables (Recommended)**
```python
import os

# Set environment variables
os.environ['BINANCE_API_KEY'] = 'your_key_here'
os.environ['BINANCE_API_SECRET'] = 'your_secret_here'

# Use in code
api_key = os.getenv('BINANCE_API_KEY')
api_secret = os.getenv('BINANCE_API_SECRET')
```

---

## 💰 Live Trading

### **🚨 IMPORTANT SAFETY RULES**

#### **1. Start Small**
- Begin with paper trading
- Use testnet/demo accounts first
- Start with minimum position sizes
- Never risk more than you can afford to lose

#### **2. Test Everything**
- Backtest strategies extensively
- Paper trade for at least 1 month
- Verify all API connections work
- Test error handling and edge cases

#### **3. Risk Management**
- Never risk more than 1-2% per trade
- Always use stop losses
- Diversify across multiple strategies/assets
- Monitor positions constantly

### **Deployment Steps**

#### **Python Trading**
```python
# 1. Set up environment variables
import os
os.environ['BINANCE_API_KEY'] = 'your_real_key'
os.environ['BINANCE_API_SECRET'] = 'your_real_secret'

# 2. Initialize with live settings
trader = BinanceTrader(
    api_key=os.getenv('BINANCE_API_KEY'),
    api_secret=os.getenv('BINANCE_API_SECRET'),
    testnet=False  # LIVE TRADING
)

# 3. Start with small position
order = trader.place_market_order('BTCUSDT', 'BUY', 0.0001)  # Very small
```

#### **TradingView Alerts**
1. Set up Pine Script with alerts
2. Configure webhook notifications
3. Connect to automated trading service
4. Test with small positions first

#### **MetaTrader EAs**
1. Deploy to VPS for 24/7 operation
2. Configure EA parameters conservatively
3. Enable maximum drawdown limits
4. Monitor performance daily

---

## 🔧 Troubleshooting

### **Common Issues**

#### **Python Import Errors**
```bash
# Install missing packages
py -m pip install package_name

# Check Python path
import sys
print(sys.path)

# Add project directory
sys.path.append('C:/Users/hp/Documents/Chapel/src')
```

#### **API Connection Issues**
```python
# Test API connectivity
try:
    account = trader.get_account_info()
    print("✅ API connected successfully")
except Exception as e:
    print(f"❌ API Error: {e}")
    # Check API keys, permissions, IP restrictions
```

#### **Pine Script Errors**
- Check TradingView Pine Script documentation
- Verify syntax for Pine Script v5
- Test with simple examples first
- Check for reserved keywords

#### **MQL Compilation Errors**
- Install Visual C++ Build Tools if needed
- Check MQL5 documentation for syntax
- Verify MetaTrader 5 version compatibility
- Test with basic EA templates first

### **Performance Issues**
- Use paper trading for extensive testing
- Monitor system resources during backtesting
- Optimize strategy parameters gradually
- Keep position sizes conservative initially

### **Security Checklist**
- ✅ Never commit API keys to version control
- ✅ Use IP restrictions on API keys
- ✅ Enable 2FA on all accounts
- ✅ Regularly rotate API keys
- ✅ Monitor account activity
- ✅ Use separate keys for testing vs live

---

## 📞 Support & Next Steps

### **Learning Resources**
- 📚 [Backtrader Documentation](https://www.backtrader.com/docu/)
- 📚 [Pine Script Manual](https://www.tradingview.com/pine-script-docs/)
- 📚 [MQL5 Documentation](https://www.mql5.com/en/docs)
- 📚 [Binance API Docs](https://binance-docs.github.io/apidocs/)
- 📚 [Alpaca API Docs](https://alpaca.markets/docs/)

### **Recommended Development Path**
1. **Week 1-2**: Learn platform components with demos
2. **Week 3-4**: Set up paper trading accounts and API keys  
3. **Week 5-6**: Test strategies with historical data
4. **Week 7-8**: Deploy to paper trading and monitor
5. **Week 9-10**: Optimize and refine strategies
6. **Week 11+**: Consider live trading with small amounts

### **Platform Extension Ideas**
- Add more brokers (Interactive Brokers, TD Ameritrade)
- Implement machine learning strategies
- Create web dashboard for monitoring
- Add more technical indicators
- Implement portfolio optimization
- Add social trading features

---

**🚀 Happy Trading! Remember: Past performance doesn't guarantee future results. Always trade responsibly.**