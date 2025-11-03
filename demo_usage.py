#!/usr/bin/env python3
"""
Demo Script: How to Use Your Algorithmic Trading Platform
==========================================================

This script demonstrates how to use the various components of your trading platform.
"""

import sys
import os

# Add the src directory to the Python path
sys.path.append(os.path.join(os.path.dirname(__file__), 'src'))

def demo_binance_trader():
    """Demo: Binance Crypto Trading"""
    print("🚀 DEMO: Binance Crypto Trading")
    print("=" * 50)
    
    try:
        from brokers.binance_trader import BinanceTrader
        
        # Initialize trader (uses demo/testnet by default)
        trader = BinanceTrader(
            api_key="your_binance_api_key",
            api_secret="your_binance_api_secret",
            testnet=True  # Use testnet for demo
        )
        
        print("✅ BinanceTrader initialized successfully!")
        print("📊 Available methods:")
        print("   - trader.get_account_info()")
        print("   - trader.get_symbol_price('BTCUSDT')")
        print("   - trader.place_market_order('BTCUSDT', 'BUY', 0.001)")
        print("   - trader.start_kline_stream('BTCUSDT', '1m')")
        print("   - trader.start_user_stream()")
        
        # Example: Get symbol price (works without API keys)
        print("\n📈 Getting BTCUSDT price...")
        # price = trader.get_symbol_price('BTCUSDT')
        # print(f"   Current BTC price: ${price}")
        
    except ImportError as e:
        print(f"❌ Import error: {e}")
        print("💡 Make sure you have python-binance installed: py -m pip install python-binance")
    except Exception as e:
        print(f"❌ Error: {e}")
        print("💡 This is normal without valid API keys")

def demo_alpaca_trader():
    """Demo: Alpaca Stock Trading"""
    print("\n🐐 DEMO: Alpaca Stock Trading")
    print("=" * 50)
    
    try:
        from brokers.alpaca_trader import AlpacaTrader
        
        # Initialize trader (uses paper trading by default)
        trader = AlpacaTrader(
            api_key="your_alpaca_api_key",
            api_secret="your_alpaca_api_secret",
            paper=True  # Use paper trading for demo
        )
        
        print("✅ AlpacaTrader initialized successfully!")
        print("📊 Available methods:")
        print("   - trader.get_account()")
        print("   - trader.get_quote('AAPL')")
        print("   - trader.place_market_order('AAPL', 1, 'buy')")
        print("   - trader.get_historical_data('AAPL', '1Day', '1M')")
        print("   - trader.start_trade_stream(['AAPL', 'TSLA'])")
        
    except ImportError as e:
        print(f"❌ Import error: {e}")
        print("💡 Make sure you have alpaca-trade-api installed: py -m pip install alpaca-trade-api")
    except Exception as e:
        print(f"❌ Error: {e}")
        print("💡 This is normal without valid API keys")

def demo_ma_crossover_strategy():
    """Demo: Moving Average Crossover Strategy"""
    print("\n📈 DEMO: Moving Average Crossover Strategy")
    print("=" * 50)
    
    try:
        from strategies.moving_average_crossover import MovingAverageCrossoverStrategy
        
        # Initialize strategy
        strategy = MovingAverageCrossoverStrategy(
            fast_period=10,
            slow_period=20,
            ma_type='EMA',
            stop_loss=0.02,  # 2% stop loss
            take_profit=0.06,  # 6% take profit
            position_size=1000  # $1000 per trade
        )
        
        print("✅ MA Crossover Strategy initialized!")
        print("📊 Strategy parameters:")
        print(f"   - Fast MA: {strategy.fast_period} periods")
        print(f"   - Slow MA: {strategy.slow_period} periods") 
        print(f"   - MA Type: {strategy.ma_type}")
        print(f"   - Stop Loss: {strategy.stop_loss * 100}%")
        print(f"   - Take Profit: {strategy.take_profit * 100}%")
        
        print("\n🔄 Available methods:")
        print("   - strategy.generate_signals(data)")
        print("   - strategy.calculate_position_size(account_value, price)")
        print("   - strategy.should_enter_long(data, index)")
        print("   - strategy.should_exit_position(data, index, entry_price)")
        
    except ImportError as e:
        print(f"❌ Import error: {e}")
        print("💡 Check that the strategy file exists in src/strategies/")
    except Exception as e:
        print(f"❌ Error: {e}")

def demo_backtesting():
    """Demo: Backtesting Engine"""
    print("\n🔬 DEMO: Backtesting Engine")
    print("=" * 50)
    
    try:
        from backtesting.backtest_engine import BacktestEngine
        
        # Initialize backtest engine
        engine = BacktestEngine(
            initial_cash=10000,
            commission=0.001,  # 0.1% commission
            slippage=0.0005   # 0.05% slippage
        )
        
        print("✅ Backtest Engine initialized!")
        print("💰 Initial settings:")
        print(f"   - Starting cash: ${engine.initial_cash:,.2f}")
        print(f"   - Commission: {engine.commission * 100}%")
        print(f"   - Slippage: {engine.slippage * 100}%")
        
        print("\n🔄 Available methods:")
        print("   - engine.add_strategy(strategy_class, **params)")
        print("   - engine.add_data(symbol, data)")
        print("   - engine.run_backtest()")
        print("   - engine.get_performance_stats()")
        print("   - engine.plot_results()")
        
        print("\n💡 Example usage:")
        print("   # Load your data (pandas DataFrame with OHLCV columns)")
        print("   # engine.add_data('AAPL', your_data)")
        print("   # engine.add_strategy(MovingAverageCrossoverStrategy, fast=10, slow=20)")
        print("   # results = engine.run_backtest()")
        print("   # engine.plot_results()")
        
    except ImportError as e:
        print(f"❌ Import error: {e}")
        print("💡 Make sure you have backtrader installed: py -m pip install backtrader")
    except Exception as e:
        print(f"❌ Error: {e}")

def show_pine_scripts():
    """Show Pine Script Examples"""
    print("\n🌲 PINE SCRIPT EXAMPLES")
    print("=" * 50)
    
    pine_scripts = [
        "ma_crossover_advanced.pine - Advanced MA Crossover with filters",
        "rsi_divergence_scanner.pine - RSI Divergence detection",
        "multi_timeframe_strategy.pine - Multi-timeframe trend following"
    ]
    
    print("📁 Available Pine Scripts (pine_scripts/):")
    for script in pine_scripts:
        print(f"   ✅ {script}")
    
    print("\n📖 How to use Pine Scripts:")
    print("   1. Open TradingView.com")
    print("   2. Go to Pine Editor (Alt+E)")
    print("   3. Copy the content from any .pine file")
    print("   4. Paste into Pine Editor")
    print("   5. Click 'Add to Chart'")
    print("   6. Configure the parameters as needed")

def show_mql_experts():
    """Show MQL Expert Advisors"""
    print("\n🤖 MQL EXPERT ADVISORS")
    print("=" * 50)
    
    experts = [
        "Advanced_MA_Crossover.mq5 - Automated MA crossover trading",
        "RSI_Divergence_Scanner.mq5 - Automated divergence trading"
    ]
    
    indicators = [
        "Multi_Timeframe_RSI.mq5 - RSI with divergence detection"
    ]
    
    print("📁 Available Expert Advisors (mql/Experts/):")
    for expert in experts:
        print(f"   🤖 {expert}")
    
    print("\n📁 Available Indicators (mql/Indicators/):")
    for indicator in indicators:
        print(f"   📊 {indicator}")
    
    print("\n📖 How to use MQL files:")
    print("   1. Open MetaTrader 5")
    print("   2. Open MetaEditor (F4)")
    print("   3. File -> Open -> Navigate to mql/ folder")
    print("   4. Open and compile the .mq5 files (F7)")
    print("   5. Drag the compiled EA/Indicator to a chart")
    print("   6. Configure parameters and enable auto-trading")

def show_api_setup():
    """Show API Setup Instructions"""
    print("\n🔑 API SETUP INSTRUCTIONS")
    print("=" * 50)
    
    print("📊 BINANCE API SETUP:")
    print("   1. Go to https://www.binance.com/en/my/settings/api-management")
    print("   2. Create new API key")
    print("   3. Enable 'Spot & Margin Trading'")
    print("   4. Add your IP address for security")
    print("   5. Save API Key and Secret securely")
    
    print("\n🐐 ALPACA API SETUP:")
    print("   1. Go to https://alpaca.markets/")
    print("   2. Sign up for free paper trading account")
    print("   3. Go to Dashboard -> API Keys")
    print("   4. Generate new API key pair")
    print("   5. Use paper trading endpoint for testing")
    
    print("\n🔒 SECURITY BEST PRACTICES:")
    print("   ✅ Never commit API keys to version control")
    print("   ✅ Use environment variables: os.getenv('API_KEY')")
    print("   ✅ Start with paper/testnet trading")
    print("   ✅ Restrict API key permissions")
    print("   ✅ Use IP restrictions when possible")

def show_quick_start():
    """Show Quick Start Guide"""
    print("\n⚡ QUICK START GUIDE")
    print("=" * 50)
    
    print("1️⃣ PYTHON COMPONENTS:")
    print("   📁 Navigate to: C:\\Users\\hp\\Documents\\Chapel")
    print("   🐍 Run: py demo_usage.py")
    
    print("\n2️⃣ TRADINGVIEW (Pine Scripts):")
    print("   📁 Open: pine_scripts/*.pine files")
    print("   📋 Copy content to TradingView Pine Editor")
    print("   📈 Add to chart and configure")
    
    print("\n3️⃣ METATRADER (MQL):")
    print("   📁 Open: mql/Experts/*.mq5 or mql/Indicators/*.mq5")
    print("   🔨 Compile in MetaEditor (F7)")
    print("   📈 Drag to chart and configure")
    
    print("\n4️⃣ LIVE TRADING:")
    print("   🔑 Set up API keys (see API Setup section)")
    print("   🧪 Test with paper/testnet first")
    print("   💰 Start with small amounts")
    print("   📊 Monitor performance carefully")

def main():
    """Main demo function"""
    print("🎯 ALGORITHMIC TRADING PLATFORM - USAGE GUIDE")
    print("=" * 70)
    print("Welcome to your comprehensive algorithmic trading platform!")
    print("This demo shows you how to use each component.\n")
    
    # Run all demos
    demo_binance_trader()
    demo_alpaca_trader() 
    demo_ma_crossover_strategy()
    demo_backtesting()
    show_pine_scripts()
    show_mql_experts()
    show_api_setup()
    show_quick_start()
    
    print("\n" + "=" * 70)
    print("🎉 DEMO COMPLETE!")
    print("💡 Next steps:")
    print("   1. Set up your API keys")
    print("   2. Test with paper trading")
    print("   3. Customize strategies for your needs")
    print("   4. Start with small position sizes")
    print("   5. Monitor and optimize performance")
    print("\n📧 Happy Trading! 🚀")

if __name__ == "__main__":
    main()