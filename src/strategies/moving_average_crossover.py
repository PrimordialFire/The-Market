"""
Advanced Moving Average Crossover Strategy
Implements multiple MA types with dynamic parameters and risk management
"""

import pandas as pd
import numpy as np
from typing import Dict, List, Optional, Tuple
import logging
from datetime import datetime
from ..indicators import TechnicalIndicators

logger = logging.getLogger(__name__)

class MovingAverageCrossoverStrategy:
    """
    Advanced Moving Average Crossover Strategy with multiple MA types and risk management
    """
    
    def __init__(self, 
                 fast_period: int = 10,
                 slow_period: int = 20,
                 ma_type: str = 'SMA',  # SMA, EMA, WMA, TEMA
                 volume_confirmation: bool = True,
                 stop_loss_pct: float = 2.0,
                 take_profit_pct: float = 4.0,
                 position_size_pct: float = 10.0):
        """
        Initialize strategy parameters
        
        Args:
            fast_period: Fast MA period
            slow_period: Slow MA period  
            ma_type: Type of moving average (SMA, EMA, WMA, TEMA)
            volume_confirmation: Require volume confirmation for signals
            stop_loss_pct: Stop loss percentage
            take_profit_pct: Take profit percentage
            position_size_pct: Position size as % of portfolio
        """
        self.fast_period = fast_period
        self.slow_period = slow_period
        self.ma_type = ma_type
        self.volume_confirmation = volume_confirmation
        self.stop_loss_pct = stop_loss_pct / 100.0
        self.take_profit_pct = take_profit_pct / 100.0
        self.position_size_pct = position_size_pct / 100.0
        
        # Strategy state
        self.position = 0  # 0 = no position, 1 = long, -1 = short
        self.entry_price = 0.0
        self.stop_loss_price = 0.0
        self.take_profit_price = 0.0
        self.last_signal_time = None
        
        # Performance tracking
        self.signals = []
        self.trades = []
        self.equity_curve = []
        
        # Technical indicators calculator
        self.indicators = TechnicalIndicators()
        
        # Signal history for filtering
        self.signal_history = []
        
    def calculate_moving_averages(self, data: pd.DataFrame) -> pd.DataFrame:
        """Calculate moving averages based on type"""
        df = data.copy()
        
        if self.ma_type == 'SMA':
            df['fast_ma'] = self.indicators.sma(df['close'], self.fast_period)
            df['slow_ma'] = self.indicators.sma(df['close'], self.slow_period)
        
        elif self.ma_type == 'EMA':
            df['fast_ma'] = self.indicators.ema(df['close'], self.fast_period)
            df['slow_ma'] = self.indicators.ema(df['close'], self.slow_period)
        
        elif self.ma_type == 'WMA':
            df['fast_ma'] = self.indicators.wma(df['close'], self.fast_period)
            df['slow_ma'] = self.indicators.wma(df['close'], self.slow_period)
        
        elif self.ma_type == 'TEMA':
            df['fast_ma'] = self.indicators.tema(df['close'], self.fast_period)
            df['slow_ma'] = self.indicators.tema(df['close'], self.slow_period)
        
        return df
    
    def detect_crossovers(self, data: pd.DataFrame) -> pd.DataFrame:
        """Detect MA crossovers and generate signals"""
        df = data.copy()
        
        # Calculate crossover signals
        df['fast_above_slow'] = df['fast_ma'] > df['slow_ma']
        df['crossover_up'] = (df['fast_above_slow'] & ~df['fast_above_slow'].shift(1)).fillna(False)
        df['crossover_down'] = (~df['fast_above_slow'] & df['fast_above_slow'].shift(1)).fillna(False)
        
        # Add volume confirmation if required
        if self.volume_confirmation:
            # Calculate volume moving average
            df['vol_ma'] = self.indicators.sma(df['volume'], 20)
            df['high_volume'] = df['volume'] > df['vol_ma'] * 1.2
            
            # Filter signals by volume
            df['crossover_up'] = df['crossover_up'] & df['high_volume']
            df['crossover_down'] = df['crossover_down'] & df['high_volume']
        
        return df
    
    def add_filters(self, data: pd.DataFrame) -> pd.DataFrame:
        """Add additional signal filters"""
        df = data.copy()
        
        # Add trend filter (price above/below longer MA)
        df['trend_ma'] = self.indicators.sma(df['close'], self.slow_period * 2)
        df['uptrend'] = df['close'] > df['trend_ma']
        df['downtrend'] = df['close'] < df['trend_ma']
        
        # Add momentum filter (RSI)
        df['rsi'] = self.indicators.rsi(df['close'], 14)
        df['rsi_bullish'] = (df['rsi'] > 30) & (df['rsi'] < 70)
        df['rsi_bearish'] = (df['rsi'] > 30) & (df['rsi'] < 70)
        
        # Apply filters to crossover signals
        df['buy_signal'] = (df['crossover_up'] & 
                           df['uptrend'] & 
                           df['rsi_bullish'])
        
        df['sell_signal'] = (df['crossover_down'] & 
                            df['downtrend'] & 
                            df['rsi_bearish'])
        
        return df
    
    def calculate_position_size(self, price: float, portfolio_value: float, volatility: float = None) -> float:
        """Calculate position size based on volatility and risk management"""
        base_size = portfolio_value * self.position_size_pct
        
        if volatility:
            # Adjust size based on volatility (lower volatility = larger size)
            volatility_adjustment = min(2.0, max(0.5, 1.0 / (volatility * 10)))
            adjusted_size = base_size * volatility_adjustment
        else:
            adjusted_size = base_size
        
        # Calculate number of shares/units
        quantity = adjusted_size / price
        
        return quantity
    
    def update_stops(self, current_price: float, signal_type: str):
        """Update stop loss and take profit levels"""
        if signal_type == 'BUY':
            self.entry_price = current_price
            self.stop_loss_price = current_price * (1 - self.stop_loss_pct)
            self.take_profit_price = current_price * (1 + self.take_profit_pct)
            
        elif signal_type == 'SELL':
            self.entry_price = current_price
            self.stop_loss_price = current_price * (1 + self.stop_loss_pct)
            self.take_profit_price = current_price * (1 - self.take_profit_pct)
    
    def check_exit_conditions(self, current_price: float, timestamp: datetime) -> Optional[str]:
        """Check if position should be closed"""
        if self.position == 0:
            return None
        
        # Check stop loss
        if self.position == 1 and current_price <= self.stop_loss_price:
            return 'STOP_LOSS'
        
        if self.position == -1 and current_price >= self.stop_loss_price:
            return 'STOP_LOSS'
        
        # Check take profit
        if self.position == 1 and current_price >= self.take_profit_price:
            return 'TAKE_PROFIT'
        
        if self.position == -1 and current_price <= self.take_profit_price:
            return 'TAKE_PROFIT'
        
        return None
    
    def process_signal(self, data: pd.DataFrame, index: int, portfolio_value: float = 10000) -> Dict:
        """Process trading signal and return order details"""
        current_row = data.iloc[index]
        current_price = current_row['close']
        timestamp = current_row.name
        
        signal = None
        order_details = {}
        
        # Check exit conditions first
        exit_reason = self.check_exit_conditions(current_price, timestamp)
        if exit_reason:
            signal = 'CLOSE'
            order_details = {
                'action': 'CLOSE',
                'reason': exit_reason,
                'price': current_price,
                'timestamp': timestamp,
                'position': self.position
            }
            
            # Record trade
            if self.position != 0:
                pnl_pct = ((current_price - self.entry_price) / self.entry_price) * self.position
                trade_record = {
                    'entry_price': self.entry_price,
                    'exit_price': current_price,
                    'position': self.position,
                    'pnl_pct': pnl_pct,
                    'exit_reason': exit_reason,
                    'timestamp': timestamp
                }
                self.trades.append(trade_record)
            
            # Reset position
            self.position = 0
            self.entry_price = 0.0
        
        # Check for new entry signals (only if no current position)
        elif self.position == 0:
            # Buy signal
            if current_row.get('buy_signal', False):
                signal = 'BUY'
                self.position = 1
                self.update_stops(current_price, 'BUY')
                
                # Calculate position size
                volatility = self.calculate_volatility(data, index)
                quantity = self.calculate_position_size(current_price, portfolio_value, volatility)
                
                order_details = {
                    'action': 'BUY',
                    'price': current_price,
                    'quantity': quantity,
                    'stop_loss': self.stop_loss_price,
                    'take_profit': self.take_profit_price,
                    'timestamp': timestamp
                }
            
            # Sell signal
            elif current_row.get('sell_signal', False):
                signal = 'SELL'
                self.position = -1
                self.update_stops(current_price, 'SELL')
                
                # Calculate position size
                volatility = self.calculate_volatility(data, index)
                quantity = self.calculate_position_size(current_price, portfolio_value, volatility)
                
                order_details = {
                    'action': 'SELL',
                    'price': current_price,
                    'quantity': quantity,
                    'stop_loss': self.stop_loss_price,
                    'take_profit': self.take_profit_price,
                    'timestamp': timestamp
                }
        
        # Record signal
        if signal:
            signal_record = {
                'signal': signal,
                'price': current_price,
                'timestamp': timestamp,
                'details': order_details
            }
            self.signals.append(signal_record)
            self.last_signal_time = timestamp
        
        return order_details
    
    def calculate_volatility(self, data: pd.DataFrame, index: int, period: int = 20) -> float:
        """Calculate price volatility for position sizing"""
        if index < period:
            return 0.02  # Default volatility
        
        returns = data['close'].iloc[index-period:index].pct_change().dropna()
        volatility = returns.std()
        
        return volatility if not pd.isna(volatility) else 0.02
    
    def analyze_data(self, data: pd.DataFrame, portfolio_value: float = 10000) -> pd.DataFrame:
        """
        Complete analysis of data with signals and strategy logic
        
        Args:
            data: OHLCV DataFrame
            portfolio_value: Starting portfolio value
            
        Returns:
            DataFrame with signals and indicators
        """
        # Calculate moving averages
        df = self.calculate_moving_averages(data)
        
        # Detect crossovers
        df = self.detect_crossovers(df)
        
        # Add filters
        df = self.add_filters(df)
        
        # Process each signal
        orders = []
        for i in range(len(df)):
            if i >= self.slow_period:  # Wait for indicators to warm up
                order = self.process_signal(df, i, portfolio_value)
                if order:
                    orders.append(order)
        
        # Add strategy information to dataframe
        df['position'] = 0
        df['entry_price'] = 0.0
        df['stop_loss'] = 0.0
        df['take_profit'] = 0.0
        
        # Fill in position information from signals
        current_position = 0
        for i, row in df.iterrows():
            df.loc[i, 'position'] = current_position
            
            # Check for signal changes
            for signal in self.signals:
                if signal['timestamp'] == i:
                    if signal['signal'] in ['BUY', 'SELL']:
                        current_position = 1 if signal['signal'] == 'BUY' else -1
                        df.loc[i, 'entry_price'] = signal['price']
                        df.loc[i, 'stop_loss'] = signal['details'].get('stop_loss', 0)
                        df.loc[i, 'take_profit'] = signal['details'].get('take_profit', 0)
                    elif signal['signal'] == 'CLOSE':
                        current_position = 0
                        df.loc[i, 'entry_price'] = 0
                        df.loc[i, 'stop_loss'] = 0
                        df.loc[i, 'take_profit'] = 0
        
        return df
    
    def get_performance_metrics(self) -> Dict:
        """Calculate strategy performance metrics"""
        if not self.trades:
            return {'total_trades': 0, 'win_rate': 0, 'avg_return': 0}
        
        trade_returns = [trade['pnl_pct'] for trade in self.trades]
        winning_trades = [r for r in trade_returns if r > 0]
        
        metrics = {
            'total_trades': len(self.trades),
            'winning_trades': len(winning_trades),
            'losing_trades': len(self.trades) - len(winning_trades),
            'win_rate': len(winning_trades) / len(self.trades) * 100,
            'avg_return': np.mean(trade_returns) * 100,
            'total_return': np.sum(trade_returns) * 100,
            'max_return': np.max(trade_returns) * 100,
            'min_return': np.min(trade_returns) * 100,
            'sharpe_ratio': np.mean(trade_returns) / np.std(trade_returns) if len(trade_returns) > 1 else 0
        }
        
        return metrics
    
    def reset_strategy(self):
        \"\"\"Reset strategy state for new run\"\"\"
        self.position = 0
        self.entry_price = 0.0
        self.stop_loss_price = 0.0
        self.take_profit_price = 0.0
        self.last_signal_time = None
        self.signals = []
        self.trades = []
        self.equity_curve = []
        self.signal_history = []


# Example usage
if __name__ == \"__main__\":
    # Create sample data (in real use, this would come from your data source)
    import yfinance as yf
    
    # Download sample data
    ticker = \"AAPL\"
    data = yf.download(ticker, period=\"1y\", interval=\"1d\")
    data.columns = data.columns.droplevel(1) if isinstance(data.columns, pd.MultiIndex) else data.columns
    data.columns = [col.lower() for col in data.columns]
    
    # Initialize strategy
    strategy = MovingAverageCrossoverStrategy(
        fast_period=10,
        slow_period=20,
        ma_type='EMA',
        volume_confirmation=True,
        stop_loss_pct=2.0,
        take_profit_pct=4.0
    )
    
    # Analyze data
    results = strategy.analyze_data(data, portfolio_value=10000)
    
    # Get performance metrics
    metrics = strategy.get_performance_metrics()
    
    print(f\"\\n{ticker} Moving Average Crossover Strategy Results\")
    print(\"=\" * 50)
    print(f\"Strategy Parameters:\")
    print(f\"  Fast MA: {strategy.fast_period} periods\")
    print(f\"  Slow MA: {strategy.slow_period} periods\")
    print(f\"  MA Type: {strategy.ma_type}\")
    print(f\"  Volume Confirmation: {strategy.volume_confirmation}\")
    print(f\"\\nPerformance Metrics:\")
    for key, value in metrics.items():
        if 'rate' in key or 'return' in key or 'ratio' in key:
            print(f\"  {key.replace('_', ' ').title()}: {value:.2f}{'%' if 'rate' in key or 'return' in key else ''}\")
        else:
            print(f\"  {key.replace('_', ' ').title()}: {value}\")
    
    print(f\"\\nRecent Signals:\")
    for signal in strategy.signals[-5:]:
        print(f\"  {signal['timestamp'].strftime('%Y-%m-%d')}: {signal['signal']} at ${signal['price']:.2f}\")
    
    print(f\"\\nStrategy ready for live trading!\")