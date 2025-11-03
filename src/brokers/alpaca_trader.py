"""
Alpaca API Integration for US Stock and ETF Trading
Real-time market data and paper trading support
"""

import asyncio
import logging
from typing import Dict, List, Optional, Callable
from decimal import Decimal
import pandas as pd
from datetime import datetime, timedelta
import alpaca_trade_api as tradeapi
from alpaca_trade_api.stream import Stream
from alpaca_trade_api.common import URL
import threading
import queue

logger = logging.getLogger(__name__)

class AlpacaTrader:
    """
    Advanced Alpaca trading client for US stocks and ETFs
    """
    
    def __init__(self, api_key: str, secret_key: str, paper_trading: bool = True):
        """
        Initialize Alpaca client
        
        Args:
            api_key: Alpaca API key
            secret_key: Alpaca secret key  
            paper_trading: Use paper trading (default: True for safety)
        """
        self.api_key = api_key
        self.secret_key = secret_key
        self.paper_trading = paper_trading
        
        # Set base URL based on environment
        if paper_trading:
            base_url = URL('https://paper-api.alpaca.markets')
        else:
            base_url = URL('https://api.alpaca.markets')
        
        # Initialize API client
        self.api = tradeapi.REST(
            key_id=api_key,
            secret_key=secret_key,
            base_url=base_url,
            api_version='v2'
        )
        
        # Initialize streaming
        self.stream = Stream(
            api_key,
            secret_key,
            base_url=base_url,
            data_feed='iex' if paper_trading else 'sip'
        )
        
        # Trading state
        self.positions = {}
        self.orders = {}
        self.portfolio = {}
        
        # Real-time data
        self.market_data = {}
        self.data_callbacks = {}
        
    def get_account_info(self) -> Dict:
        """Get account information and buying power"""
        try:
            account = self.api.get_account()
            
            account_info = {
                'account_id': account.id,
                'status': account.status,
                'currency': account.currency,
                'buying_power': float(account.buying_power),
                'cash': float(account.cash),
                'portfolio_value': float(account.portfolio_value),
                'equity': float(account.equity),
                'last_equity': float(account.last_equity),
                'day_trade_count': account.daytrade_buying_power,
                'pattern_day_trader': account.pattern_day_trader,
                'trading_blocked': account.trading_blocked,
                'transfers_blocked': account.transfers_blocked
            }
            
            return account_info
        
        except Exception as e:
            logger.error(f\"Error getting account info: {e}\")
            return {}
    
    def get_positions(self) -> List[Dict]:
        """Get all current positions"""
        try:
            positions = self.api.list_positions()
            
            position_list = []
            for pos in positions:
                position_info = {
                    'symbol': pos.symbol,
                    'qty': int(pos.qty),
                    'side': 'long' if int(pos.qty) > 0 else 'short',
                    'market_value': float(pos.market_value),
                    'cost_basis': float(pos.cost_basis),
                    'unrealized_pl': float(pos.unrealized_pl),
                    'unrealized_plpc': float(pos.unrealized_plpc),
                    'current_price': float(pos.current_price),
                    'avg_entry_price': float(pos.avg_entry_price)
                }
                position_list.append(position_info)
                
                # Store in positions dict
                self.positions[pos.symbol] = position_info
            
            return position_list
        
        except Exception as e:
            logger.error(f\"Error getting positions: {e}\")
            return []
    
    def get_historical_data(self, symbol: str, timeframe: str = '1Day', 
                          limit: int = 100, start_date: str = None) -> pd.DataFrame:
        """
        Get historical bar data
        
        Args:
            symbol: Stock symbol (e.g., 'AAPL')
            timeframe: Bar timeframe ('1Min', '5Min', '15Min', '1Hour', '1Day')
            limit: Number of bars to fetch
            start_date: Start date in 'YYYY-MM-DD' format
        """
        try:
            # Calculate start date if not provided
            if not start_date:
                if '1Day' in timeframe:
                    start_date = (datetime.now() - timedelta(days=limit)).strftime('%Y-%m-%d')
                else:
                    start_date = (datetime.now() - timedelta(days=7)).strftime('%Y-%m-%d')
            
            # Get bars from Alpaca
            bars = self.api.get_bars(
                symbol,
                timeframe,
                start=start_date,
                limit=limit,
                adjustment='raw'
            ).df
            
            # Rename columns to standard format
            if not bars.empty:
                bars.columns = ['open', 'high', 'low', 'close', 'volume', 'trade_count', 'vwap']
                bars = bars[['open', 'high', 'low', 'close', 'volume']]
            
            return bars
        
        except Exception as e:
            logger.error(f\"Error getting historical data for {symbol}: {e}\")
            return pd.DataFrame()
    
    def get_latest_quote(self, symbol: str) -> Dict:
        """Get latest bid/ask quote"""
        try:
            quote = self.api.get_latest_quote(symbol)
            
            return {
                'symbol': symbol,
                'bid_price': float(quote.bid_price),
                'bid_size': quote.bid_size,
                'ask_price': float(quote.ask_price),
                'ask_size': quote.ask_size,
                'timestamp': quote.timestamp
            }
        
        except Exception as e:
            logger.error(f\"Error getting quote for {symbol}: {e}\")
            return {}
    
    def get_latest_trade(self, symbol: str) -> Dict:
        """Get latest trade"""
        try:
            trade = self.api.get_latest_trade(symbol)
            
            return {
                'symbol': symbol,
                'price': float(trade.price),
                'size': trade.size,
                'timestamp': trade.timestamp
            }
        
        except Exception as e:
            logger.error(f\"Error getting latest trade for {symbol}: {e}\")
            return {}
    
    def place_market_order(self, symbol: str, qty: int, side: str, 
                          time_in_force: str = 'day') -> Dict:
        """
        Place a market order
        
        Args:
            symbol: Stock symbol
            qty: Quantity (positive integer)
            side: 'buy' or 'sell'
            time_in_force: 'day', 'gtc', 'ioc', 'fok'
        """
        try:
            order = self.api.submit_order(
                symbol=symbol,
                qty=qty,
                side=side,
                type='market',
                time_in_force=time_in_force
            )
            
            order_info = {
                'order_id': order.id,
                'symbol': order.symbol,
                'qty': int(order.qty),
                'side': order.side,
                'type': order.order_type,
                'status': order.status,
                'filled_qty': int(order.filled_qty or 0),
                'filled_avg_price': float(order.filled_avg_price or 0),
                'time_in_force': order.time_in_force,
                'submitted_at': order.submitted_at,
                'updated_at': order.updated_at
            }
            
            # Store order
            self.orders[order.id] = order_info
            
            logger.info(f\"Market order placed: {order_info}\")
            return order_info
        
        except Exception as e:
            logger.error(f\"Error placing market order: {e}\")
            return {}
    
    def place_limit_order(self, symbol: str, qty: int, side: str, 
                         limit_price: float, time_in_force: str = 'day') -> Dict:
        """
        Place a limit order
        
        Args:
            symbol: Stock symbol
            qty: Quantity
            side: 'buy' or 'sell'
            limit_price: Limit price
            time_in_force: 'day', 'gtc', 'ioc', 'fok'
        """
        try:
            order = self.api.submit_order(
                symbol=symbol,
                qty=qty,
                side=side,
                type='limit',
                time_in_force=time_in_force,
                limit_price=limit_price
            )
            
            order_info = {
                'order_id': order.id,
                'symbol': order.symbol,
                'qty': int(order.qty),
                'side': order.side,
                'type': order.order_type,
                'limit_price': float(order.limit_price),
                'status': order.status,
                'filled_qty': int(order.filled_qty or 0),
                'filled_avg_price': float(order.filled_avg_price or 0),
                'time_in_force': order.time_in_force,
                'submitted_at': order.submitted_at,
                'updated_at': order.updated_at
            }
            
            self.orders[order.id] = order_info
            
            logger.info(f\"Limit order placed: {order_info}\")
            return order_info
        
        except Exception as e:
            logger.error(f\"Error placing limit order: {e}\")
            return {}
    
    def place_stop_loss_order(self, symbol: str, qty: int, side: str, 
                             stop_price: float, limit_price: float = None) -> Dict:
        """
        Place a stop-loss order
        
        Args:
            symbol: Stock symbol
            qty: Quantity
            side: 'buy' or 'sell'
            stop_price: Stop price
            limit_price: Optional limit price (creates stop-limit if provided)
        """
        try:
            order_type = 'stop_limit' if limit_price else 'stop'
            
            order_params = {
                'symbol': symbol,
                'qty': qty,
                'side': side,
                'type': order_type,
                'time_in_force': 'day',
                'stop_price': stop_price
            }
            
            if limit_price:
                order_params['limit_price'] = limit_price
            
            order = self.api.submit_order(**order_params)
            
            order_info = {
                'order_id': order.id,
                'symbol': order.symbol,
                'qty': int(order.qty),
                'side': order.side,
                'type': order.order_type,
                'stop_price': float(order.stop_price),
                'limit_price': float(order.limit_price) if order.limit_price else None,
                'status': order.status,
                'time_in_force': order.time_in_force,
                'submitted_at': order.submitted_at
            }
            
            self.orders[order.id] = order_info
            
            logger.info(f\"Stop-loss order placed: {order_info}\")
            return order_info
        
        except Exception as e:
            logger.error(f\"Error placing stop-loss order: {e}\")
            return {}
    
    def cancel_order(self, order_id: str) -> bool:
        """Cancel an open order"""
        try:
            self.api.cancel_order(order_id)
            
            if order_id in self.orders:
                self.orders[order_id]['status'] = 'canceled'
            
            logger.info(f\"Order {order_id} canceled\")
            return True
        
        except Exception as e:
            logger.error(f\"Error canceling order {order_id}: {e}\")
            return False
    
    def get_open_orders(self) -> List[Dict]:
        """Get all open orders"""
        try:
            orders = self.api.list_orders(status='open')
            
            open_orders = []
            for order in orders:
                order_info = {
                    'order_id': order.id,
                    'symbol': order.symbol,
                    'qty': int(order.qty),
                    'side': order.side,
                    'type': order.order_type,
                    'status': order.status,
                    'limit_price': float(order.limit_price) if order.limit_price else None,
                    'stop_price': float(order.stop_price) if order.stop_price else None,
                    'filled_qty': int(order.filled_qty or 0),
                    'remaining_qty': int(order.qty) - int(order.filled_qty or 0),
                    'time_in_force': order.time_in_force,
                    'submitted_at': order.submitted_at,
                    'updated_at': order.updated_at
                }
                open_orders.append(order_info)
            
            return open_orders
        
        except Exception as e:
            logger.error(f\"Error getting open orders: {e}\")
            return []
    
    def start_trade_stream(self, symbols: List[str], callback: Callable):
        """Start real-time trade stream"""
        async def trade_handler(trade):
            try:
                trade_data = {
                    'symbol': trade.symbol,
                    'price': float(trade.price),
                    'size': trade.size,
                    'timestamp': trade.timestamp,
                    'conditions': trade.conditions
                }
                callback(trade_data)
            except Exception as e:
                logger.error(f\"Error processing trade: {e}\")
        
        # Subscribe to trades
        self.stream.subscribe_trades(trade_handler, *symbols)
    
    def start_quote_stream(self, symbols: List[str], callback: Callable):
        """Start real-time quote stream"""
        async def quote_handler(quote):
            try:
                quote_data = {
                    'symbol': quote.symbol,
                    'bid_price': float(quote.bid_price),
                    'bid_size': quote.bid_size,
                    'ask_price': float(quote.ask_price),
                    'ask_size': quote.ask_size,
                    'timestamp': quote.timestamp
                }
                callback(quote_data)
            except Exception as e:
                logger.error(f\"Error processing quote: {e}\")
        
        # Subscribe to quotes
        self.stream.subscribe_quotes(quote_handler, *symbols)
    
    def start_bar_stream(self, symbols: List[str], callback: Callable):
        """Start real-time 1-minute bar stream"""
        async def bar_handler(bar):
            try:
                bar_data = {
                    'symbol': bar.symbol,
                    'timestamp': bar.timestamp,
                    'open': float(bar.open),
                    'high': float(bar.high),
                    'low': float(bar.low),
                    'close': float(bar.close),
                    'volume': bar.volume,
                    'trade_count': bar.trade_count,
                    'vwap': float(bar.vwap)
                }
                callback(bar_data)
            except Exception as e:
                logger.error(f\"Error processing bar: {e}\")
        
        # Subscribe to bars
        self.stream.subscribe_bars(bar_handler, *symbols)
    
    def run_stream(self):
        """Start the real-time data stream"""
        try:
            self.stream.run()
        except Exception as e:
            logger.error(f\"Error running stream: {e}\")
    
    def stop_stream(self):
        """Stop the real-time data stream"""
        try:
            self.stream.stop()
        except Exception as e:
            logger.error(f\"Error stopping stream: {e}\")
    
    def get_watchlist(self, watchlist_id: str = None) -> List[str]:
        \"\"\"Get symbols from a watchlist\"\"\"
        try:
            if watchlist_id:
                watchlist = self.api.get_watchlist(watchlist_id)
            else:
                # Get default watchlist
                watchlists = self.api.get_watchlists()
                if watchlists:
                    watchlist = watchlists[0]
                else:
                    return []
            
            return [asset.symbol for asset in watchlist.assets]
        
        except Exception as e:
            logger.error(f\"Error getting watchlist: {e}\")
            return []


# Example usage and testing
if __name__ == \"__main__\":
    # Demo with paper trading credentials (replace with your own)
    API_KEY = \"your_alpaca_api_key\"
    SECRET_KEY = \"your_alpaca_secret_key\"
    
    # Initialize trader
    trader = AlpacaTrader(API_KEY, SECRET_KEY, paper_trading=True)
    
    # Get account info
    account = trader.get_account_info()
    print(\"Account Info:\", account)
    
    # Get positions
    positions = trader.get_positions()
    print(\"\\nPositions:\", positions)
    
    # Get historical data
    df = trader.get_historical_data('AAPL', '1Day', 30)
    print(\"\\nHistorical Data for AAPL:\")
    print(df.tail())
    
    # Get latest quote
    quote = trader.get_latest_quote('AAPL')
    print(\"\\nLatest AAPL Quote:\", quote)
    
    # Real-time data callbacks
    def on_trade_update(trade):
        print(f\"Trade: {trade['symbol']} - ${trade['price']} x {trade['size']}\")
    
    def on_quote_update(quote):
        print(f\"Quote: {quote['symbol']} - Bid: ${quote['bid_price']} Ask: ${quote['ask_price']}\")
    
    def on_bar_update(bar):
        print(f\"Bar: {bar['symbol']} - Close: ${bar['close']} Volume: {bar['volume']}\")
    
    # Start real-time streams (uncomment to test)
    # symbols = ['AAPL', 'TSLA', 'MSFT']
    # trader.start_trade_stream(symbols, on_trade_update)
    # trader.start_quote_stream(symbols, on_quote_update)
    # trader.start_bar_stream(symbols, on_bar_update)
    
    print(\"\\nAlpaca integration ready for US stock trading!\")