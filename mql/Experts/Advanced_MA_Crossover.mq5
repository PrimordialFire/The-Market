//+------------------------------------------------------------------+
//|                                        Advanced_MA_Crossover.mq5 |
//|                                    Copyright 2023, Chapel Trading|
//|                                          https://chapel-trading   |
//+------------------------------------------------------------------+
#property copyright \"Copyright 2023, Chapel Trading\"
#property link      \"https://chapel-trading\"
#property version   \"1.00\"
#property description \"Advanced Moving Average Crossover Expert Advisor\"
#property description \"Features: Multiple MA types, Risk Management, Trailing Stop\"

//--- Include standard libraries
#include <Trade\\Trade.mqh>
#include <Trade\\PositionInfo.mqh>
#include <Trade\\OrderInfo.mqh>

//--- Create instances
CTrade         trade;
CPositionInfo  position;
COrderInfo     order;

//+------------------------------------------------------------------+
//| Input parameters                                                 |
//+------------------------------------------------------------------+
input group \"=== Moving Average Settings ===\"
input int                  FastMA_Period      = 10;           // Fast MA Period
input int                  SlowMA_Period      = 20;           // Slow MA Period
input ENUM_MA_METHOD       MA_Method          = MODE_EMA;     // MA Method
input ENUM_APPLIED_PRICE   MA_Price           = PRICE_CLOSE;  // Applied Price

input group \"=== Signal Filters ===\"
input bool                 UseVolumeFilter    = true;         // Use Volume Filter
input double               VolumeMultiplier   = 1.2;          // Volume Multiplier
input bool                 UseTrendFilter     = true;         // Use Trend Filter  
input int                  TrendMA_Period     = 50;           // Trend MA Period
input bool                 UseRSIFilter       = true;         // Use RSI Filter
input int                  RSI_Period         = 14;           // RSI Period
input double               RSI_Oversold       = 30.0;         // RSI Oversold Level
input double               RSI_Overbought     = 70.0;         // RSI Overbought Level

input group \"=== Risk Management ===\"
input double               LotSize            = 0.1;          // Fixed Lot Size
input bool                 UseAutoLot         = true;         // Use Auto Lot Sizing
input double               RiskPercent        = 2.0;          // Risk Percentage per Trade
input double               StopLoss           = 50.0;         // Stop Loss (points)
input double               TakeProfit         = 100.0;        // Take Profit (points)
input bool                 UseTrailingStop    = true;         // Use Trailing Stop
input double               TrailingStop       = 30.0;         // Trailing Stop (points)
input double               TrailingStep       = 10.0;         // Trailing Step (points)

input group \"=== Trading Settings ===\"
input int                  Magic              = 123456;       // Magic Number
input string               TradeComment       = \"MA_Cross\";    // Trade Comment
input int                  MaxPositions       = 1;            // Maximum Positions
input bool                 TradeOnNewBar      = true;         // Trade Only on New Bar

input group \"=== Time Filter ===\"
input bool                 UseTimeFilter      = false;        // Use Time Filter
input string               StartTime          = \"08:00\";       // Start Time (HH:MM)
input string               EndTime            = \"18:00\";       // End Time (HH:MM)

//+------------------------------------------------------------------+
//| Global variables                                                 |
//+------------------------------------------------------------------+
int            fastMA_handle;
int            slowMA_handle;  
int            trendMA_handle;
int            rsi_handle;
int            volume_handle;

double         fastMA_buffer[];
double         slowMA_buffer[];
double         trendMA_buffer[];
double         rsi_buffer[];
long           volume_buffer[];

datetime       lastBarTime;
bool           newBar;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   //--- Set magic number
   trade.SetExpertMagicNumber(Magic);
   
   //--- Initialize indicators
   fastMA_handle = iMA(_Symbol, PERIOD_CURRENT, FastMA_Period, 0, MA_Method, MA_Price);
   slowMA_handle = iMA(_Symbol, PERIOD_CURRENT, SlowMA_Period, 0, MA_Method, MA_Price);
   
   if(UseTrendFilter)
      trendMA_handle = iMA(_Symbol, PERIOD_CURRENT, TrendMA_Period, 0, MA_Method, MA_Price);
   
   if(UseRSIFilter)
      rsi_handle = iRSI(_Symbol, PERIOD_CURRENT, RSI_Period, MA_Price);
   
   if(UseVolumeFilter)
      volume_handle = iVolumes(_Symbol, PERIOD_CURRENT, VOLUME_TICK);
   
   //--- Check handles
   if(fastMA_handle == INVALID_HANDLE || slowMA_handle == INVALID_HANDLE)
   {
      Print(\"Error creating MA indicators\");
      return(INIT_FAILED);
   }
   
   //--- Set array as series
   ArraySetAsSeries(fastMA_buffer, true);
   ArraySetAsSeries(slowMA_buffer, true);
   ArraySetAsSeries(trendMA_buffer, true);
   ArraySetAsSeries(rsi_buffer, true);
   ArraySetAsSeries(volume_buffer, true);
   
   //--- Initialize last bar time
   lastBarTime = iTime(_Symbol, PERIOD_CURRENT, 0);
   
   Print(\"Advanced MA Crossover EA initialized successfully\");
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   //--- Release indicator handles
   if(fastMA_handle != INVALID_HANDLE)
      IndicatorRelease(fastMA_handle);
   if(slowMA_handle != INVALID_HANDLE)
      IndicatorRelease(slowMA_handle);
   if(trendMA_handle != INVALID_HANDLE)
      IndicatorRelease(trendMA_handle);
   if(rsi_handle != INVALID_HANDLE)
      IndicatorRelease(rsi_handle);
   if(volume_handle != INVALID_HANDLE)
      IndicatorRelease(volume_handle);
   
   Print(\"Advanced MA Crossover EA deinitialized\");
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
   //--- Check for new bar
   CheckNewBar();
   
   //--- Only trade on new bar if enabled
   if(TradeOnNewBar && !newBar)
      return;
   
   //--- Check time filter
   if(UseTimeFilter && !IsTimeToTrade())
      return;
   
   //--- Get indicator values
   if(!GetIndicatorValues())
      return;
   
   //--- Check for trading signals
   CheckTradingSignals();
   
   //--- Manage existing positions
   ManagePositions();
}

//+------------------------------------------------------------------+
//| Check for new bar                                               |
//+------------------------------------------------------------------+
void CheckNewBar()
{
   datetime currentBarTime = iTime(_Symbol, PERIOD_CURRENT, 0);
   newBar = (currentBarTime != lastBarTime);
   
   if(newBar)
      lastBarTime = currentBarTime;
}

//+------------------------------------------------------------------+
//| Check if it's time to trade                                     |
//+------------------------------------------------------------------+
bool IsTimeToTrade()
{
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   
   int currentTime = dt.hour * 100 + dt.min;
   int startTime = StringToInteger(StringSubstr(StartTime, 0, 2)) * 100 + 
                   StringToInteger(StringSubstr(StartTime, 3, 2));
   int endTime = StringToInteger(StringSubstr(EndTime, 0, 2)) * 100 + 
                 StringToInteger(StringSubstr(EndTime, 3, 2));
   
   if(startTime <= endTime)
      return (currentTime >= startTime && currentTime <= endTime);
   else
      return (currentTime >= startTime || currentTime <= endTime);
}

//+------------------------------------------------------------------+
//| Get indicator values                                             |
//+------------------------------------------------------------------+
bool GetIndicatorValues()
{
   //--- Get MA values
   if(CopyBuffer(fastMA_handle, 0, 0, 3, fastMA_buffer) <= 0)
   {
      Print(\"Error copying fast MA buffer\");
      return false;
   }
   
   if(CopyBuffer(slowMA_handle, 0, 0, 3, slowMA_buffer) <= 0)
   {
      Print(\"Error copying slow MA buffer\");
      return false;
   }
   
   //--- Get trend MA values if enabled
   if(UseTrendFilter)
   {
      if(CopyBuffer(trendMA_handle, 0, 0, 3, trendMA_buffer) <= 0)
      {
         Print(\"Error copying trend MA buffer\");
         return false;
      }
   }
   
   //--- Get RSI values if enabled
   if(UseRSIFilter)
   {
      if(CopyBuffer(rsi_handle, 0, 0, 3, rsi_buffer) <= 0)
      {
         Print(\"Error copying RSI buffer\");
         return false;
      }
   }
   
   //--- Get volume values if enabled
   if(UseVolumeFilter)
   {
      if(CopyBuffer(volume_handle, 0, 0, 20, volume_buffer) <= 0)
      {
         Print(\"Error copying volume buffer\");
         return false;
      }
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Check for trading signals                                        |
//+------------------------------------------------------------------+
void CheckTradingSignals()
{
   //--- Check if we already have maximum positions
   if(GetPositionsCount() >= MaxPositions)
      return;
   
   //--- Check for crossover signals
   bool bullishCross = (fastMA_buffer[1] > slowMA_buffer[1] && 
                        fastMA_buffer[2] <= slowMA_buffer[2]);
   
   bool bearishCross = (fastMA_buffer[1] < slowMA_buffer[1] && 
                        fastMA_buffer[2] >= slowMA_buffer[2]);
   
   //--- Apply filters
   bool buySignal = bullishCross && ApplyFilters(true);
   bool sellSignal = bearishCross && ApplyFilters(false);
   
   //--- Execute trades
   if(buySignal)
      OpenPosition(ORDER_TYPE_BUY);
   
   if(sellSignal)
      OpenPosition(ORDER_TYPE_SELL);
}

//+------------------------------------------------------------------+
//| Apply signal filters                                             |
//+------------------------------------------------------------------+
bool ApplyFilters(bool isBuy)
{
   //--- Volume filter
   if(UseVolumeFilter)
   {
      double avgVolume = 0;
      for(int i = 1; i <= 10; i++)
         avgVolume += volume_buffer[i];
      avgVolume /= 10;
      
      if(volume_buffer[0] < avgVolume * VolumeMultiplier)
         return false;
   }
   
   //--- Trend filter
   if(UseTrendFilter)
   {
      double currentPrice = iClose(_Symbol, PERIOD_CURRENT, 0);
      
      if(isBuy && currentPrice < trendMA_buffer[0])
         return false;
      
      if(!isBuy && currentPrice > trendMA_buffer[0])
         return false;
   }
   
   //--- RSI filter
   if(UseRSIFilter)
   {
      if(isBuy && (rsi_buffer[0] < RSI_Oversold || rsi_buffer[0] > RSI_Overbought))
         return false;
      
      if(!isBuy && (rsi_buffer[0] < RSI_Oversold || rsi_buffer[0] > RSI_Overbought))
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Open position                                                    |
//+------------------------------------------------------------------+
void OpenPosition(ENUM_ORDER_TYPE orderType)
{
   double price = (orderType == ORDER_TYPE_BUY) ? 
                  SymbolInfoDouble(_Symbol, SYMBOL_ASK) :
                  SymbolInfoDouble(_Symbol, SYMBOL_BID);
   
   double lotSize = UseAutoLot ? CalculateAutoLot() : LotSize;
   
   double sl = 0, tp = 0;
   
   if(orderType == ORDER_TYPE_BUY)
   {
      if(StopLoss > 0)
         sl = price - StopLoss * _Point;
      if(TakeProfit > 0)
         tp = price + TakeProfit * _Point;
   }
   else
   {
      if(StopLoss > 0)
         sl = price + StopLoss * _Point;
      if(TakeProfit > 0)
         tp = price - TakeProfit * _Point;
   }
   
   //--- Normalize prices
   sl = NormalizeDouble(sl, _Digits);
   tp = NormalizeDouble(tp, _Digits);
   
   //--- Send order
   if(trade.PositionOpen(_Symbol, orderType, lotSize, price, sl, tp, TradeComment))
   {
      Print(\"Position opened: \", EnumToString(orderType), \" \", lotSize, \" lots at \", price);
   }
   else
   {
      Print(\"Error opening position: \", trade.ResultRetcode());
   }
}

//+------------------------------------------------------------------+
//| Calculate automatic lot size                                     |
//+------------------------------------------------------------------+
double CalculateAutoLot()
{
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double riskAmount = balance * RiskPercent / 100.0;
   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   
   if(tickValue == 0)
      return LotSize;
   
   double lotSize = riskAmount / (StopLoss * tickValue);
   
   //--- Normalize lot size
   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   
   lotSize = MathMax(minLot, MathMin(maxLot, MathRound(lotSize / lotStep) * lotStep));
   
   return lotSize;
}

//+------------------------------------------------------------------+
//| Manage existing positions                                        |
//+------------------------------------------------------------------+
void ManagePositions()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(position.SelectByIndex(i) && position.Symbol() == _Symbol && 
         position.Magic() == Magic)
      {
         if(UseTrailingStop)
            UpdateTrailingStop(position.Ticket());
      }
   }
}

//+------------------------------------------------------------------+
//| Update trailing stop                                             |
//+------------------------------------------------------------------+
void UpdateTrailingStop(ulong ticket)
{
   if(!position.SelectByTicket(ticket))
      return;
   
   double currentSL = position.StopLoss();
   double openPrice = position.PriceOpen();
   double currentPrice = (position.PositionType() == POSITION_TYPE_BUY) ?
                        SymbolInfoDouble(_Symbol, SYMBOL_BID) :
                        SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   
   double newSL = 0;
   bool modify = false;
   
   if(position.PositionType() == POSITION_TYPE_BUY)
   {
      newSL = currentPrice - TrailingStop * _Point;
      
      if(newSL > currentSL + TrailingStep * _Point || currentSL == 0)
      {
         newSL = NormalizeDouble(newSL, _Digits);
         modify = true;
      }
   }
   else
   {
      newSL = currentPrice + TrailingStop * _Point;
      
      if(newSL < currentSL - TrailingStep * _Point || currentSL == 0)
      {
         newSL = NormalizeDouble(newSL, _Digits);
         modify = true;
      }
   }
   
   if(modify)
   {
      if(trade.PositionModify(ticket, newSL, position.TakeProfit()))
      {
         Print(\"Trailing stop updated for ticket \", ticket, \" new SL: \", newSL);
      }
   }
}

//+------------------------------------------------------------------+
//| Get count of positions with our magic number                     |
//+------------------------------------------------------------------+
int GetPositionsCount()
{
   int count = 0;
   
   for(int i = 0; i < PositionsTotal(); i++)
   {
      if(position.SelectByIndex(i) && position.Symbol() == _Symbol && 
         position.Magic() == Magic)
      {
         count++;
      }
   }
   
   return count;
}

//+------------------------------------------------------------------+
//| Expert Advisor Features:                                         |
//| 1. Advanced MA crossover with multiple filters                   |
//| 2. Volume confirmation filter                                    |
//| 3. Trend filter using longer MA                                  |
//| 4. RSI momentum filter                                          |
//| 5. Automatic lot sizing based on risk percentage                 |
//| 6. Trailing stop loss functionality                             |
//| 7. Time-based trading filter                                    |
//| 8. Maximum position limit                                       |
//| 9. New bar trading option                                       |
//| 10. Comprehensive error handling                                |
//+------------------------------------------------------------------+