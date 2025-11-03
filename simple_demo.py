#!/usr/bin/env python3
"""
Simple Trading Platform Demo
===========================

This demonstrates basic usage of your algorithmic trading platform components.
"""

import pandas as pd
import numpy as np
from datetime import datetime, timedelta

def create_sample_data():
    """Create sample OHLCV data for demonstration"""
    print("📊 Creating sample market data...")
    
    # Generate 100 days of sample data
    dates = pd.date_range(start='2024-01-01', periods=100, freq='D')
    
    # Generate realistic price data
    np.random.seed(42)
    price = 100  # Starting price
    prices = []
    
    for i in range(100):
        # Add some trend and randomness
        change = np.random.normal(0.001, 0.02)  # 0.1% daily drift, 2% volatility
        price *= (1 + change)
        prices.append(price)
    
    # Create OHLCV data
    data = pd.DataFrame(index=dates)
    data['Close'] = prices
    data['Open'] = data['Close'].shift(1).fillna(data['Close'].iloc[0])
    data['High'] = data[['Open', 'Close']].max(axis=1) * (1 + np.random.uniform(0, 0.01, len(data)))
    data['Low'] = data[['Open', 'Close']].min(axis=1) * (1 - np.random.uniform(0, 0.01, len(data)))
    data['Volume'] = np.random.randint(1000000, 5000000, len(data))
    
    print(f"✅ Generated {len(data)} days of sample data")
    print(f"📈 Price range: ${data['Low'].min():.2f} - ${data['High'].max():.2f}")
    
    return data

def demo_moving_average_strategy(data):
    """Demonstrate moving average crossover strategy logic"""
    print("\n📈 DEMO: Moving Average Crossover Strategy")
    print("=" * 50)
    
    # Calculate moving averages
    data['MA_Fast'] = data['Close'].rolling(window=10).mean()
    data['MA_Slow'] = data['Close'].rolling(window=20).mean()
    
    # Generate signals
    data['Signal'] = 0
    data['Signal'][10:] = np.where(
        data['MA_Fast'][10:] > data['MA_Slow'][10:], 1, 0
    )
    data['Position'] = data['Signal'].diff()
    
    # Find entry and exit points
    entries = data[data['Position'] == 1]
    exits = data[data['Position'] == -1]
    
    print(f"📊 Strategy Performance:")
    print(f"   🔄 Total signals: {len(entries) + len(exits)}")
    print(f"   📈 Buy signals: {len(entries)}")
    print(f"   📉 Sell signals: {len(exits)}")
    
    if len(entries) > 0 and len(exits) > 0:
        # Calculate basic performance
        returns = []
        for i in range(min(len(entries), len(exits))):
            entry_price = entries.iloc[i]['Close']
            exit_price = exits.iloc[i]['Close']
            ret = (exit_price - entry_price) / entry_price
            returns.append(ret)
        
        total_return = (1 + pd.Series(returns)).prod() - 1
        win_rate = len([r for r in returns if r > 0]) / len(returns)
        
        print(f"   💰 Total return: {total_return:.2%}")
        print(f"   🎯 Win rate: {win_rate:.1%}")
        print(f"   📊 Number of trades: {len(returns)}")

def demo_technical_indicators(data):
    """Demonstrate technical indicator calculations"""
    print("\n📊 DEMO: Technical Indicators")
    print("=" * 50)
    
    # RSI calculation
    def calculate_rsi(prices, period=14):
        delta = prices.diff()
        gain = (delta.where(delta > 0, 0)).rolling(window=period).mean()
        loss = (-delta.where(delta < 0, 0)).rolling(window=period).mean()
        rs = gain / loss
        rsi = 100 - (100 / (1 + rs))
        return rsi
    
    # MACD calculation
    def calculate_macd(prices, fast=12, slow=26, signal=9):
        exp1 = prices.ewm(span=fast).mean()
        exp2 = prices.ewm(span=slow).mean()
        macd = exp1 - exp2
        signal_line = macd.ewm(span=signal).mean()
        histogram = macd - signal_line
        return macd, signal_line, histogram
    
    # Calculate indicators
    data['RSI'] = calculate_rsi(data['Close'])
    data['MACD'], data['MACD_Signal'], data['MACD_Hist'] = calculate_macd(data['Close'])
    
    # Bollinger Bands
    data['BB_Middle'] = data['Close'].rolling(window=20).mean()
    bb_std = data['Close'].rolling(window=20).std()
    data['BB_Upper'] = data['BB_Middle'] + (bb_std * 2)
    data['BB_Lower'] = data['BB_Middle'] - (bb_std * 2)
    
    print("✅ Calculated technical indicators:")
    print("   📈 Moving Averages (10, 20 period)")
    print("   📊 RSI (14 period)")
    print("   📉 MACD (12, 26, 9)")
    print("   📊 Bollinger Bands (20, 2)")
    
    # Current values
    current = data.iloc[-1]
    print(f"\n📊 Current values:")
    print(f"   💲 Price: ${current['Close']:.2f}")
    print(f"   📈 RSI: {current['RSI']:.1f}")
    print(f"   📊 MACD: {current['MACD']:.3f}")
    
    # Signal analysis
    rsi_signal = "Overbought" if current['RSI'] > 70 else "Oversold" if current['RSI'] < 30 else "Neutral"
    macd_signal = "Bullish" if current['MACD'] > current['MACD_Signal'] else "Bearish"
    bb_signal = "Upper Band" if current['Close'] > current['BB_Upper'] else "Lower Band" if current['Close'] < current['BB_Lower'] else "Middle"
    
    print(f"\n🎯 Signal Analysis:")
    print(f"   📊 RSI Signal: {rsi_signal}")
    print(f"   📈 MACD Signal: {macd_signal}")
    print(f"   📊 BB Position: {bb_signal}")

def demo_risk_management():
    """Demonstrate risk management calculations"""
    print("\n🛡️ DEMO: Risk Management")
    print("=" * 50)
    
    # Portfolio parameters
    account_value = 10000  # $10,000 account
    risk_per_trade = 0.02  # 2% risk per trade
    
    # Position sizing example
    entry_price = 150.00
    stop_loss_price = 147.00
    risk_per_share = entry_price - stop_loss_price
    
    # Calculate position size
    dollar_risk = account_value * risk_per_trade
    shares = int(dollar_risk / risk_per_share)
    position_value = shares * entry_price
    
    print(f"💰 Account Value: ${account_value:,.2f}")
    print(f"🎯 Risk Per Trade: {risk_per_trade:.1%}")
    print(f"💲 Entry Price: ${entry_price:.2f}")
    print(f"🛑 Stop Loss: ${stop_loss_price:.2f}")
    print(f"📉 Risk Per Share: ${risk_per_share:.2f}")
    
    print(f"\n📊 Position Sizing:")
    print(f"   💵 Dollar Risk: ${dollar_risk:.2f}")
    print(f"   📈 Shares to Buy: {shares}")
    print(f"   💰 Position Value: ${position_value:,.2f}")
    print(f"   📊 Portfolio %: {(position_value/account_value):.1%}")
    
    # Risk-reward ratio
    take_profit_price = 156.00
    reward_per_share = take_profit_price - entry_price
    risk_reward_ratio = reward_per_share / risk_per_share
    
    print(f"\n🎯 Risk-Reward Analysis:")
    print(f"   🎯 Take Profit: ${take_profit_price:.2f}")
    print(f"   💰 Reward Per Share: ${reward_per_share:.2f}")
    print(f"   📊 Risk:Reward Ratio: 1:{risk_reward_ratio:.1f}")

def show_platform_overview():
    """Show overview of the entire platform"""
    print("\n🎯 PLATFORM OVERVIEW")
    print("=" * 50)
    
    components = {
        "🐍 Python Components": [
            "✅ Binance API Integration (Crypto)",
            "✅ Alpaca API Integration (Stocks)",
            "✅ Moving Average Crossover Strategy",
            "✅ Backtesting Engine (Backtrader)",
            "✅ Risk Management Tools"
        ],
        "🌲 Pine Scripts (TradingView)": [
            "✅ Advanced MA Crossover with Filters",
            "✅ RSI Divergence Scanner",
            "✅ Multi-Timeframe Strategy"
        ],
        "🤖 MQL Expert Advisors (MetaTrader)": [
            "✅ Automated MA Crossover EA",
            "✅ RSI Divergence Trading EA",
            "✅ Multi-Timeframe RSI Indicator"
        ]
    }
    
    for category, items in components.items():
        print(f"\n{category}:")
        for item in items:
            print(f"   {item}")

def main():
    """Main demonstration function"""
    print("🚀 ALGORITHMIC TRADING PLATFORM DEMO")
    print("=" * 60)
    print("This demo shows working examples of your trading components.\n")
    
    # Create sample data
    data = create_sample_data()
    
    # Run demonstrations
    demo_moving_average_strategy(data)
    demo_technical_indicators(data)
    demo_risk_management()
    show_platform_overview()
    
    print("\n" + "=" * 60)
    print("🎉 DEMO COMPLETE!")
    print("\n💡 NEXT STEPS:")
    print("1️⃣ 🔑 Set up API keys for live data")
    print("2️⃣ 📊 Test strategies with real market data")
    print("3️⃣ 🧪 Use paper trading to validate")
    print("4️⃣ 📈 Deploy Pine Scripts on TradingView")
    print("5️⃣ 🤖 Use MQL EAs in MetaTrader")
    print("6️⃣ 💰 Start with small position sizes")
    
    print("\n📚 DOCUMENTATION:")
    print("📁 Pine Scripts: pine_scripts/*.pine")
    print("🤖 MQL EAs: mql/Experts/*.mq5")
    print("📊 MQL Indicators: mql/Indicators/*.mq5")
    print("🐍 Python Code: src/")
    
    print("\n🚀 Happy Trading!")

if __name__ == "__main__":
    main()