"""
Binance API Integration for Algorithmic Trading
Supports both spot and futures trading with real-time data
"""

import asyncio
import json
import logging
from typing import Dict, List, Optional, Callable
from decimal import Decimal
import websocket
import threading
from binance.client import Client
from binance.streams import BinanceSocketManager
from binance.enums import *
import pandas as pd
from datetime import datetime

logger = logging.getLogger(__name__)

class BinanceTrader:
    """
    Advanced Binance trading client with real-time data and order management
    """
    
    def __init__(self, api_key: str, api_secret: str, testnet: bool = True):
        """
        Initialize Binance client
        
        Args:
            api_key: Binance API key
            api_secret: Binance API secret
            testnet: Use testnet (default: True for safety)
        """
        self.api_key = api_key
        self.api_secret = api_secret
        self.testnet = testnet
        
        # Initialize client
        if testnet:
            self.client = Client(api_key, api_secret, testnet=True)
        else:
            self.client = Client(api_key, api_secret)
        
        self.socket_manager = None
        self.active_streams = {}
        self.callbacks = {}
        
        # Trading state
        self.positions = {}
        self.orders = {}
        self.balance = {}
        
    def get_account_info(self) -> Dict:
        """Get account information and balances"""
        try:
            account = self.client.get_account()
            
            # Parse balances
            balances = {}
            for balance in account['balances']:
                if float(balance['free']) > 0 or float(balance['locked']) > 0:
                    balances[balance['asset']] = {
                        'free': float(balance['free']),
                        'locked': float(balance['locked']),
                        'total': float(balance['free']) + float(balance['locked'])
                    }
            
            self.balance = balances
            return {
                'balances': balances,
                'can_trade': account['canTrade'],
                'can_withdraw': account['canWithdraw'],
                'can_deposit': account['canDeposit']
            }
        except Exception as e:
            logger.error(f\"Error getting account info: {e}\")
            return {}
    
    def get_symbol_info(self, symbol: str) -> Dict:
        """Get detailed symbol information"""
        try:
            info = self.client.get_symbol_info(symbol)
            return {
                'symbol': info['symbol'],
                'status': info['status'],
                'base_asset': info['baseAsset'],
                'quote_asset': info['quoteAsset'],
                'price_precision': info['quotePrecision'],
                'qty_precision': info['baseAssetPrecision'],
                'min_qty': next(f['minQty'] for f in info['filters'] if f['filterType'] == 'LOT_SIZE'),
                'min_notional': next(f['minNotional'] for f in info['filters'] if f['filterType'] == 'MIN_NOTIONAL')
            }
        except Exception as e:
            logger.error(f\"Error getting symbol info for {symbol}: {e}\")
            return {}
    
    def get_historical_data(self, symbol: str, interval: str, limit: int = 500) -> pd.DataFrame:
        """
        Get historical kline data
        
        Args:
            symbol: Trading pair (e.g., 'BTCUSDT')
            interval: Kline interval (e.g., '1m', '5m', '1h', '1d')
            limit: Number of klines to fetch (max 1000)
        """
        try:
            klines = self.client.get_klines(symbol=symbol, interval=interval, limit=limit)
            
            # Convert to DataFrame
            df = pd.DataFrame(klines, columns=[
                'timestamp', 'open', 'high', 'low', 'close', 'volume',
                'close_time', 'quote_volume', 'trades', 'taker_buy_base',
                'taker_buy_quote', 'ignore'
            ])
            
            # Convert data types
            numeric_columns = ['open', 'high', 'low', 'close', 'volume']
            for col in numeric_columns:
                df[col] = pd.to_numeric(df[col])
            
            df['timestamp'] = pd.to_datetime(df['timestamp'], unit='ms')
            df.set_index('timestamp', inplace=True)
            
            return df[numeric_columns]
        
        except Exception as e:
            logger.error(f\"Error getting historical data for {symbol}: {e}\")
            return pd.DataFrame()
    
    def place_market_order(self, symbol: str, side: str, quantity: float) -> Dict:
        """
        Place a market order
        
        Args:
            symbol: Trading pair
            side: 'BUY' or 'SELL'
            quantity: Order quantity
        """
        try:
            order = self.client.order_market(
                symbol=symbol,
                side=side,
                quantity=quantity
            )
            
            order_info = {
                'symbol': order['symbol'],
                'order_id': order['orderId'],
                'side': order['side'],
                'type': order['type'],
                'quantity': float(order['origQty']),
                'filled_qty': float(order['executedQty']),
                'status': order['status'],
                'timestamp': order['transactTime']
            }
            
            # Store order
            self.orders[order['orderId']] = order_info
            
            logger.info(f\"Market order placed: {order_info}\")
            return order_info
        
        except Exception as e:
            logger.error(f\"Error placing market order: {e}\")
            return {}
    
    def place_limit_order(self, symbol: str, side: str, quantity: float, price: float) -> Dict:
        """
        Place a limit order
        
        Args:
            symbol: Trading pair
            side: 'BUY' or 'SELL'
            quantity: Order quantity  
            price: Limit price
        """
        try:
            order = self.client.order_limit(
                symbol=symbol,
                side=side,
                quantity=quantity,
                price=str(price)
            )
            
            order_info = {
                'symbol': order['symbol'],
                'order_id': order['orderId'],
                'side': order['side'],
                'type': order['type'],
                'quantity': float(order['origQty']),
                'price': float(order['price']),
                'filled_qty': float(order['executedQty']),
                'status': order['status'],
                'timestamp': order['transactTime']
            }
            
            self.orders[order['orderId']] = order_info
            
            logger.info(f\"Limit order placed: {order_info}\")
            return order_info
        
        except Exception as e:
            logger.error(f\"Error placing limit order: {e}\")
            return {}
    
    def cancel_order(self, symbol: str, order_id: int) -> bool:
        """Cancel an open order"""
        try:
            self.client.cancel_order(symbol=symbol, orderId=order_id)
            
            if order_id in self.orders:
                self.orders[order_id]['status'] = 'CANCELED'
            
            logger.info(f\"Order {order_id} canceled\")
            return True
        
        except Exception as e:
            logger.error(f\"Error canceling order {order_id}: {e}\")
            return False
    
    def get_open_orders(self, symbol: str = None) -> List[Dict]:
        """Get all open orders"""
        try:
            orders = self.client.get_open_orders(symbol=symbol)
            
            open_orders = []
            for order in orders:
                order_info = {
                    'symbol': order['symbol'],
                    'order_id': order['orderId'],
                    'side': order['side'],
                    'type': order['type'],
                    'quantity': float(order['origQty']),
                    'filled_qty': float(order['executedQty']),
                    'remaining_qty': float(order['origQty']) - float(order['executedQty']),
                    'price': float(order['price']) if order['price'] else None,
                    'status': order['status'],
                    'timestamp': order['time']
                }
                open_orders.append(order_info)
            
            return open_orders
        
        except Exception as e:
            logger.error(f\"Error getting open orders: {e}\")
            return []
    
    def start_kline_stream(self, symbol: str, interval: str, callback: Callable):
        """
        Start real-time kline (candlestick) stream
        
        Args:
            symbol: Trading pair
            interval: Kline interval
            callback: Function to handle incoming data
        """
        def handle_socket_message(msg):
            try:
                kline_data = msg['k']
                
                # Parse kline data
                kline = {
                    'symbol': kline_data['s'],
                    'timestamp': pd.to_datetime(kline_data['t'], unit='ms'),
                    'open': float(kline_data['o']),
                    'high': float(kline_data['h']),
                    'low': float(kline_data['l']),
                    'close': float(kline_data['c']),
                    'volume': float(kline_data['v']),
                    'is_closed': kline_data['x']  # True if kline is closed
                }
                
                callback(kline)
            
            except Exception as e:
                logger.error(f\"Error processing kline stream: {e}\")
        
        # Start WebSocket stream
        if not self.socket_manager:
            self.socket_manager = BinanceSocketManager(self.client)
        
        stream_key = f\"{symbol}_{interval}_kline\"
        self.active_streams[stream_key] = self.socket_manager.start_kline_socket(
            callback=handle_socket_message,
            symbol=symbol,
            interval=interval
        )
        
        logger.info(f\"Started kline stream for {symbol} {interval}\")
    
    def start_ticker_stream(self, symbol: str, callback: Callable):
        """Start real-time ticker price stream"""
        def handle_socket_message(msg):
            try:
                ticker = {
                    'symbol': msg['s'],
                    'price': float(msg['c']),
                    'change': float(msg['P']),
                    'volume': float(msg['v']),
                    'timestamp': pd.to_datetime(msg['E'], unit='ms')
                }
                
                callback(ticker)
            
            except Exception as e:
                logger.error(f\"Error processing ticker stream: {e}\")
        
        if not self.socket_manager:
            self.socket_manager = BinanceSocketManager(self.client)
        
        stream_key = f\"{symbol}_ticker\"
        self.active_streams[stream_key] = self.socket_manager.start_symbol_ticker_socket(
            callback=handle_socket_message,
            symbol=symbol
        )
        
        logger.info(f\"Started ticker stream for {symbol}\")
    
    def start_user_stream(self, callback: Callable):
        """Start user data stream for account updates"""
        def handle_socket_message(msg):
            try:
                if msg['e'] == 'executionReport':
                    # Order update
                    order_update = {
                        'type': 'order_update',
                        'symbol': msg['s'],
                        'order_id': msg['i'],
                        'side': msg['S'],
                        'order_type': msg['o'],
                        'quantity': float(msg['q']),
                        'price': float(msg['p']) if msg['p'] else None,
                        'status': msg['X'],
                        'filled_qty': float(msg['z']),
                        'timestamp': pd.to_datetime(msg['T'], unit='ms')
                    }
                    callback(order_update)
                
                elif msg['e'] == 'outboundAccountPosition':
                    # Balance update
                    balance_update = {
                        'type': 'balance_update',
                        'asset': msg['a'],
                        'free': float(msg['f']),
                        'locked': float(msg['l']),
                        'timestamp': pd.to_datetime(msg['E'], unit='ms')
                    }
                    callback(balance_update)
            
            except Exception as e:
                logger.error(f\"Error processing user stream: {e}\")
        
        if not self.socket_manager:
            self.socket_manager = BinanceSocketManager(self.client)
        
        self.active_streams['user_stream'] = self.socket_manager.start_user_socket(
            callback=handle_socket_message
        )
        
        logger.info(\"Started user data stream\")
    
    def stop_all_streams(self):
        """Stop all active WebSocket streams"""
        if self.socket_manager:
            for stream_name, stream in self.active_streams.items():
                self.socket_manager.stop_socket(stream)
                logger.info(f\"Stopped stream: {stream_name}\")
            
            self.active_streams.clear()
            self.socket_manager = None
    
    def __del__(self):
        \"\"\"Cleanup when object is destroyed\"\"\"
        self.stop_all_streams()


# Example usage and testing
if __name__ == \"__main__\":
    # Demo with testnet credentials (replace with your own)
    API_KEY = \"your_testnet_api_key\"
    API_SECRET = \"your_testnet_api_secret\"
    
    # Initialize trader
    trader = BinanceTrader(API_KEY, API_SECRET, testnet=True)
    
    # Get account info
    account = trader.get_account_info()
    print(\"Account Info:\", account)
    
    # Get historical data
    df = trader.get_historical_data('BTCUSDT', '1h', 100)
    print(\"\\nHistorical Data:\")
    print(df.head())
    
    # Real-time data callback example
    def on_kline_update(kline):
        print(f\"Kline Update: {kline['symbol']} - Price: {kline['close']}\")
    
    def on_ticker_update(ticker):
        print(f\"Ticker Update: {ticker['symbol']} - Price: {ticker['price']}\")
    
    # Start real-time streams (uncomment to test)
    # trader.start_kline_stream('BTCUSDT', '1m', on_kline_update)
    # trader.start_ticker_stream('BTCUSDT', on_ticker_update)
    
    print(\"\\nBinance integration ready for algorithmic trading!\")