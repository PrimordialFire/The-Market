"""
Advanced Backtesting Engine with Backtrader Integration
Comprehensive backtesting with realistic trading costs and slippage
"""

import backtrader as bt
import pandas as pd
import numpy as np
from typing import Dict, List, Optional, Any
import logging
from datetime import datetime, timedelta
import matplotlib.pyplot as plt
import plotly.graph_objects as go
from plotly.subplots import make_subplots

logger = logging.getLogger(__name__)

class BacktraderStrategy(bt.Strategy):
    """
    Backtrader strategy wrapper for custom strategies
    """
    
    params = (
        ('fast_ma', 10),
        ('slow_ma', 20),
        ('stop_loss_pct', 0.02),
        ('take_profit_pct', 0.04),
        ('position_size_pct', 0.1),
    )
    
    def __init__(self):
        # Moving averages
        self.fast_ma = bt.indicators.MovingAverageSimple(
            self.data.close, period=self.params.fast_ma)
        self.slow_ma = bt.indicators.MovingAverageSimple(
            self.data.close, period=self.params.slow_ma)
        
        # Crossover signal
        self.crossover = bt.indicators.CrossOver(self.fast_ma, self.slow_ma)
        
        # Additional indicators
        self.rsi = bt.indicators.RelativeStrengthIndex(period=14)
        self.volume_sma = bt.indicators.MovingAverageSimple(
            self.data.volume, period=20)
        
        # Strategy state
        self.order = None
        self.entry_price = None
        self.stop_order = None
        self.limit_order = None
        
        # Performance tracking
        self.trade_count = 0
        self.win_count = 0
        
    def log(self, txt, dt=None):
        \"\"\"Logging function\"\"\"
        dt = dt or self.datas[0].datetime.date(0)
        print(f'{dt.isoformat()}: {txt}')
    
    def notify_order(self, order):
        \"\"\"Handle order status changes\"\"\"
        if order.status in [order.Submitted, order.Accepted]:
            return
        
        if order.status in [order.Completed]:
            if order.isbuy():
                self.log(f'BUY EXECUTED: Price ${order.executed.price:.2f}, '
                        f'Size: {order.executed.size}, '
                        f'Cost: ${order.executed.value:.2f}, '
                        f'Commission: ${order.executed.comm:.2f}')
                
                # Set stop loss and take profit
                self.entry_price = order.executed.price
                stop_price = self.entry_price * (1 - self.params.stop_loss_pct)
                limit_price = self.entry_price * (1 + self.params.take_profit_pct)
                
                # Create bracket orders
                self.stop_order = self.sell(exectype=bt.Order.Stop, price=stop_price)
                self.limit_order = self.sell(exectype=bt.Order.Limit, price=limit_price)
                
            elif order.issell():
                self.log(f'SELL EXECUTED: Price ${order.executed.price:.2f}, '
                        f'Size: {order.executed.size}, '
                        f'Cost: ${order.executed.value:.2f}, '
                        f'Commission: ${order.executed.comm:.2f}')
                
                # Calculate P&L
                if self.entry_price:
                    pnl_pct = (order.executed.price - self.entry_price) / self.entry_price * 100
                    self.log(f'TRADE P&L: {pnl_pct:.2f}%')
                    
                    self.trade_count += 1
                    if pnl_pct > 0:
                        self.win_count += 1
                
                # Cancel remaining orders
                if self.stop_order:
                    self.cancel(self.stop_order)
                if self.limit_order:
                    self.cancel(self.limit_order)
                
                self.entry_price = None
                self.stop_order = None
                self.limit_order = None
        
        elif order.status in [order.Canceled, order.Margin, order.Rejected]:
            self.log(f'Order {order.status}')
        
        self.order = None
    
    def notify_trade(self, trade):
        \"\"\"Handle trade completion\"\"\"
        if not trade.isclosed:
            return
        
        self.log(f'TRADE PROFIT: ${trade.pnl:.2f} ({trade.pnlcomm:.2f} after commission)')
    
    def next(self):
        \"\"\"Main strategy logic\"\"\"
        # Skip if order pending
        if self.order:
            return
        
        current_price = self.data.close[0]
        
        # Check if not in market
        if not self.position:
            # Buy signal conditions
            if (self.crossover > 0 and  # Fast MA crosses above slow MA
                self.rsi < 70 and  # Not overbought
                self.data.volume[0] > self.volume_sma[0] * 1.2):  # High volume
                
                # Calculate position size
                size = int(self.broker.getcash() * self.params.position_size_pct / current_price)
                
                if size > 0:
                    self.log(f'BUY SIGNAL: Price ${current_price:.2f}, Size: {size}')
                    self.order = self.buy(size=size)
        
        else:
            # Already in position - exits handled by stop/limit orders
            pass

class BacktestEngine:
    \"\"\"
    Comprehensive backtesting engine with Backtrader
    \"\"\"
    
    def __init__(self, 
                 initial_cash: float = 10000,
                 commission: float = 0.001,
                 slippage_perc: float = 0.001,
                 slippage_fixed: float = 0.0):
        \"\"\"
        Initialize backtesting engine
        
        Args:
            initial_cash: Starting capital
            commission: Commission per trade (as decimal, e.g., 0.001 = 0.1%)
            slippage_perc: Percentage slippage
            slippage_fixed: Fixed slippage amount
        \"\"\"
        self.initial_cash = initial_cash
        self.commission = commission
        self.slippage_perc = slippage_perc
        self.slippage_fixed = slippage_fixed
        
        # Results storage
        self.results = {}
        self.cerebro = None
        
    def prepare_data(self, data: pd.DataFrame) -> bt.feeds.PandasData:
        \"\"\"Prepare pandas DataFrame for Backtrader\"\"\"
        # Ensure required columns
        required_cols = ['open', 'high', 'low', 'close', 'volume']
        for col in required_cols:
            if col not in data.columns:
                raise ValueError(f\"Missing required column: {col}\")
        
        # Create Backtrader data feed
        bt_data = bt.feeds.PandasData(
            dataname=data,
            datetime=None,  # Use index as datetime
            open='open',
            high='high', 
            low='low',
            close='close',
            volume='volume',
            openinterest=-1
        )
        
        return bt_data
    
    def run_backtest(self, 
                    strategy_class: bt.Strategy,
                    data: pd.DataFrame,
                    strategy_params: Dict = None,
                    analyzer_params: Dict = None) -> Dict:
        \"\"\"
        Run backtest with given strategy and data
        
        Args:
            strategy_class: Backtrader strategy class
            data: OHLCV DataFrame
            strategy_params: Strategy parameters
            analyzer_params: Additional analyzer parameters
            
        Returns:
            Dictionary with backtest results
        \"\"\"
        # Initialize Cerebro engine
        self.cerebro = bt.Cerebro()
        
        # Add strategy
        if strategy_params:
            self.cerebro.addstrategy(strategy_class, **strategy_params)
        else:
            self.cerebro.addstrategy(strategy_class)
        
        # Prepare and add data
        bt_data = self.prepare_data(data)
        self.cerebro.adddata(bt_data)
        
        # Set initial cash
        self.cerebro.broker.setcash(self.initial_cash)
        
        # Set commission
        self.cerebro.broker.setcommission(commission=self.commission)
        
        # Add slippage
        if self.slippage_perc > 0 or self.slippage_fixed > 0:
            self.cerebro.broker.set_slippage_perc(
                perc=self.slippage_perc,
                slip_open=True,
                slip_limit=True,
                slip_match=True,
                slip_out=False
            )
        
        # Add analyzers
        self.cerebro.addanalyzer(bt.analyzers.SharpeRatio, _name='sharpe')
        self.cerebro.addanalyzer(bt.analyzers.Returns, _name='returns')
        self.cerebro.addanalyzer(bt.analyzers.DrawDown, _name='drawdown')
        self.cerebro.addanalyzer(bt.analyzers.TradeAnalyzer, _name='trades')
        self.cerebro.addanalyzer(bt.analyzers.SQN, _name='sqn')
        self.cerebro.addanalyzer(bt.analyzers.VWR, _name='vwr')
        
        # Add observers
        self.cerebro.addobserver(bt.observers.Broker)
        self.cerebro.addobserver(bt.observers.Trades)
        self.cerebro.addobserver(bt.observers.BuySell)
        
        # Record starting value
        starting_value = self.cerebro.broker.getvalue()
        
        print(f'Starting Portfolio Value: ${starting_value:,.2f}')
        
        # Run backtest
        results = self.cerebro.run()
        strategy_instance = results[0]
        
        # Record ending value
        ending_value = self.cerebro.broker.getvalue()
        
        print(f'Ending Portfolio Value: ${ending_value:,.2f}')
        
        # Extract analyzer results
        analyzer_results = {}
        
        # Sharpe Ratio
        sharpe = strategy_instance.analyzers.sharpe.get_analysis()
        analyzer_results['sharpe_ratio'] = sharpe.get('sharperatio', 0)
        
        # Returns
        returns = strategy_instance.analyzers.returns.get_analysis()
        analyzer_results['total_return'] = returns.get('rtot', 0) * 100
        analyzer_results['annual_return'] = returns.get('rnorm100', 0)
        
        # Drawdown
        drawdown = strategy_instance.analyzers.drawdown.get_analysis()
        analyzer_results['max_drawdown'] = drawdown.get('max', {}).get('drawdown', 0)
        analyzer_results['max_drawdown_period'] = drawdown.get('max', {}).get('len', 0)
        
        # Trade Analysis
        trades = strategy_instance.analyzers.trades.get_analysis()
        analyzer_results['total_trades'] = trades.get('total', {}).get('total', 0)
        analyzer_results['winning_trades'] = trades.get('won', {}).get('total', 0)
        analyzer_results['losing_trades'] = trades.get('lost', {}).get('total', 0)
        
        if analyzer_results['total_trades'] > 0:
            analyzer_results['win_rate'] = (analyzer_results['winning_trades'] / 
                                          analyzer_results['total_trades'] * 100)
        else:
            analyzer_results['win_rate'] = 0
        
        # Average P&L
        analyzer_results['avg_win'] = trades.get('won', {}).get('pnl', {}).get('average', 0)
        analyzer_results['avg_loss'] = trades.get('lost', {}).get('pnl', {}).get('average', 0)
        
        # Profit Factor
        if analyzer_results['avg_loss'] != 0:
            total_wins = (analyzer_results['avg_win'] * analyzer_results['winning_trades'])
            total_losses = abs(analyzer_results['avg_loss'] * analyzer_results['losing_trades'])
            analyzer_results['profit_factor'] = total_wins / total_losses if total_losses > 0 else 0
        else:
            analyzer_results['profit_factor'] = float('inf') if analyzer_results['avg_win'] > 0 else 0
        
        # System Quality Number
        sqn = strategy_instance.analyzers.sqn.get_analysis()
        analyzer_results['sqn'] = sqn.get('sqn', 0)
        
        # Volatility Weighted Return
        vwr = strategy_instance.analyzers.vwr.get_analysis()
        analyzer_results['vwr'] = vwr.get('vwr', 0)
        
        # Compile final results
        self.results = {
            'starting_value': starting_value,
            'ending_value': ending_value,
            'total_pnl': ending_value - starting_value,
            'total_return_pct': ((ending_value - starting_value) / starting_value) * 100,
            'analyzers': analyzer_results,
            'strategy': strategy_instance,
            'cerebro': self.cerebro
        }
        
        return self.results
    
    def plot_results(self, save_path: str = None, show_plot: bool = True):
        \"\"\"Plot backtest results using Backtrader's built-in plotting\"\"\"
        if not self.cerebro:
            print(\"No backtest results to plot. Run backtest first.\")
            return
        
        # Plot using Backtrader
        fig = self.cerebro.plot(style='candlestick', barup='green', bardown='red')[0][0]
        
        if save_path:
            fig.savefig(save_path, dpi=300, bbox_inches='tight')
            print(f\"Plot saved to: {save_path}\")
        
        if show_plot:
            plt.show()
    
    def create_interactive_plot(self, data: pd.DataFrame) -> go.Figure:
        \"\"\"Create interactive plot with Plotly\"\"\"
        if not hasattr(self, 'results') or not self.results:
            print(\"No backtest results available. Run backtest first.\")
            return None
        
        # Create subplots
        fig = make_subplots(
            rows=3, cols=1,
            shared_xaxes=True,
            vertical_spacing=0.05,
            subplot_titles=('Price & Signals', 'Portfolio Value', 'Volume'),
            row_width=[0.7, 0.2, 0.1]
        )
        
        # Candlestick chart
        fig.add_trace(
            go.Candlestick(
                x=data.index,
                open=data['open'],
                high=data['high'],
                low=data['low'],
                close=data['close'],
                name='Price'
            ),
            row=1, col=1
        )
        
        # Add moving averages if available
        if 'fast_ma' in data.columns:
            fig.add_trace(
                go.Scatter(
                    x=data.index,
                    y=data['fast_ma'],
                    mode='lines',
                    name='Fast MA',
                    line=dict(color='orange', width=1)
                ),
                row=1, col=1
            )
        
        if 'slow_ma' in data.columns:
            fig.add_trace(
                go.Scatter(
                    x=data.index,
                    y=data['slow_ma'],
                    mode='lines',
                    name='Slow MA',
                    line=dict(color='blue', width=1)
                ),
                row=1, col=1
            )
        
        # Portfolio value (mock data - in real implementation, extract from observer)
        portfolio_values = np.linspace(
            self.results['starting_value'],
            self.results['ending_value'],
            len(data)
        )
        
        fig.add_trace(
            go.Scatter(
                x=data.index,
                y=portfolio_values,
                mode='lines',
                name='Portfolio Value',
                line=dict(color='green', width=2)
            ),
            row=2, col=1
        )
        
        # Volume
        fig.add_trace(
            go.Bar(
                x=data.index,
                y=data['volume'],
                name='Volume',
                marker_color='rgba(0,0,255,0.3)'
            ),
            row=3, col=1
        )
        
        # Update layout
        fig.update_layout(
            title=f\"Backtest Results - Total Return: {self.results['total_return_pct']:.2f}%\",
            xaxis_title=\"Date\",
            height=800,
            showlegend=True
        )
        
        fig.update_yaxes(title_text=\"Price ($)\", row=1, col=1)
        fig.update_yaxes(title_text=\"Portfolio Value ($)\", row=2, col=1)
        fig.update_yaxes(title_text=\"Volume\", row=3, col=1)
        
        return fig
    
    def print_performance_report(self):
        \"\"\"Print detailed performance report\"\"\"
        if not self.results:
            print(\"No backtest results available.\")
            return
        
        print(\"\\n\" + \"=\"*60)
        print(\"                 BACKTEST PERFORMANCE REPORT\")
        print(\"=\"*60)
        
        print(f\"\\nPORTFOLIO PERFORMANCE:\")
        print(f\"  Starting Value:     ${self.results['starting_value']:,,.2f}\")
        print(f\"  Ending Value:       ${self.results['ending_value']:,,.2f}\")
        print(f\"  Total P&L:          ${self.results['total_pnl']:,,.2f}\")
        print(f\"  Total Return:       {self.results['total_return_pct']:.2f}%\")
        
        analyzers = self.results['analyzers']
        
        print(f\"\\nRETURN METRICS:\")
        print(f\"  Annual Return:      {analyzers.get('annual_return', 0):.2f}%\")
        print(f\"  Sharpe Ratio:       {analyzers.get('sharpe_ratio', 0):.3f}\")
        print(f\"  Max Drawdown:       {analyzers.get('max_drawdown', 0):.2f}%\")
        print(f\"  SQN:                {analyzers.get('sqn', 0):.2f}\")
        print(f\"  VWR:                {analyzers.get('vwr', 0):.3f}\")
        
        print(f\"\\nTRADE ANALYSIS:\")
        print(f\"  Total Trades:       {analyzers.get('total_trades', 0)}\")
        print(f\"  Winning Trades:     {analyzers.get('winning_trades', 0)}\")
        print(f\"  Losing Trades:      {analyzers.get('losing_trades', 0)}\")
        print(f\"  Win Rate:           {analyzers.get('win_rate', 0):.2f}%\")
        print(f\"  Average Win:        ${analyzers.get('avg_win', 0):.2f}\")
        print(f\"  Average Loss:       ${analyzers.get('avg_loss', 0):.2f}\")
        print(f\"  Profit Factor:      {analyzers.get('profit_factor', 0):.2f}\")
        
        print(f\"\\nRISK METRICS:\")
        print(f\"  Max DD Period:      {analyzers.get('max_drawdown_period', 0)} days\")
        print(\"\\n\" + \"=\"*60)
    
    def optimize_strategy(self, 
                         strategy_class: bt.Strategy,
                         data: pd.DataFrame,
                         param_ranges: Dict) -> Dict:
        \"\"\"
        Run strategy optimization over parameter ranges
        
        Args:
            strategy_class: Strategy class to optimize
            data: OHLCV data
            param_ranges: Dictionary of parameter ranges to test
            
        Returns:
            Dictionary with optimization results
        \"\"\"
        print(\"Starting strategy optimization...\")
        
        # Create new cerebro for optimization
        cerebro = bt.Cerebro(optreturn=False)
        
        # Add data
        bt_data = self.prepare_data(data)
        cerebro.adddata(bt_data)
        
        # Add strategy with parameter ranges
        cerebro.optstrategy(strategy_class, **param_ranges)
        
        # Set broker settings
        cerebro.broker.setcash(self.initial_cash)
        cerebro.broker.setcommission(commission=self.commission)
        
        # Add analyzer for optimization
        cerebro.addanalyzer(bt.analyzers.SharpeRatio, _name='sharpe')
        cerebro.addanalyzer(bt.analyzers.Returns, _name='returns')
        
        # Run optimization
        opt_results = cerebro.run()
        
        # Process results
        optimization_results = []
        
        for result in opt_results:
            strategy_instance = result[0]
            
            # Get analyzers
            sharpe = strategy_instance.analyzers.sharpe.get_analysis()
            returns = strategy_instance.analyzers.returns.get_analysis()
            
            # Get parameters
            params = {}
            for param_name in param_ranges.keys():
                params[param_name] = getattr(strategy_instance.params, param_name)
            
            # Store result
            opt_result = {
                'params': params,
                'sharpe_ratio': sharpe.get('sharperatio', 0),
                'total_return': returns.get('rtot', 0) * 100,
                'final_value': strategy_instance.broker.getvalue()
            }
            
            optimization_results.append(opt_result)
        
        # Sort by Sharpe ratio (or other metric)
        optimization_results.sort(key=lambda x: x['sharpe_ratio'], reverse=True)
        
        print(f\"Optimization complete. Tested {len(optimization_results)} parameter combinations.\")
        
        return {
            'best_params': optimization_results[0]['params'],
            'best_performance': optimization_results[0],
            'all_results': optimization_results
        }


# Example usage
if __name__ == \"__main__\":
    # Create sample data
    import yfinance as yf
    
    # Download data
    ticker = \"AAPL\"
    data = yf.download(ticker, period=\"2y\", interval=\"1d\")
    data.columns = data.columns.droplevel(1) if isinstance(data.columns, pd.MultiIndex) else data.columns
    data.columns = [col.lower() for col in data.columns]
    
    # Initialize backtest engine
    engine = BacktestEngine(
        initial_cash=10000,
        commission=0.001,  # 0.1%
        slippage_perc=0.0005  # 0.05%
    )
    
    # Run backtest
    results = engine.run_backtest(
        strategy_class=BacktraderStrategy,
        data=data,
        strategy_params={
            'fast_ma': 10,
            'slow_ma': 20,
            'stop_loss_pct': 0.02,
            'take_profit_pct': 0.04
        }
    )
    
    # Print performance report
    engine.print_performance_report()
    
    # Run optimization (example)
    print(\"\\nRunning optimization...\")
    
    param_ranges = {
        'fast_ma': range(5, 21, 5),
        'slow_ma': range(15, 51, 10),
        'stop_loss_pct': [0.01, 0.02, 0.03],
        'take_profit_pct': [0.03, 0.04, 0.05]
    }
    
    opt_results = engine.optimize_strategy(
        BacktraderStrategy,
        data,
        param_ranges
    )
    
    print(f\"\\nBest Parameters: {opt_results['best_params']}\")
    print(f\"Best Sharpe Ratio: {opt_results['best_performance']['sharpe_ratio']:.3f}\")
    print(f\"Best Total Return: {opt_results['best_performance']['total_return']:.2f}%\")
    
    print(\"\\nBacktesting engine ready for strategy development!\")