//+------------------------------------------------------------------+
//|                                        Advanced_MA_Crossover.mq4 |
//|                                    Copyright 2025, Chapel Trading|
//|                                          https://chapel-trading   |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, Chapel Trading"
#property link      "https://chapel-trading"
#property version   "1.00"
#property description "Advanced Moving Average Crossover Expert Advisor for MT4"
#property description "Features: Multiple MA types, Risk Management, Trailing Stop"

//+------------------------------------------------------------------+
//| Input parameters                                                 |
//+------------------------------------------------------------------+
input string Separator1 = "=== Moving Average Settings ==="; 
input int FastMA_Period = 10;                    // Fast MA Period
input int SlowMA_Period = 20;                    // Slow MA Period
input int MA_Method = MODE_EMA;                  // MA Method (0=SMA, 1=EMA, 2=SMMA, 3=LWMA)
input int MA_Price = PRICE_CLOSE;                // Applied Price

input string Separator2 = "=== Signal Filters ===";
input bool UseVolumeFilter = true;               // Use Volume Filter
input double VolumeMultiplier = 1.2;             // Volume Multiplier
input bool UseTrendFilter = true;                // Use Trend Filter
input int TrendMA_Period = 50;                   // Trend MA Period
input bool UseRSIFilter = true;                  // Use RSI Filter
input int RSI_Period = 14;                       // RSI Period
input double RSI_Oversold = 30.0;                // RSI Oversold Level
input double RSI_Overbought = 70.0;              // RSI Overbought Level

input string Separator3 = "=== Risk Management ===";
input double LotSize = 0.1;                      // Fixed Lot Size
input bool UseAutoLot = true;                    // Use Auto Lot Sizing
input double RiskPercent = 2.0;                  // Risk Percentage per Trade
input double StopLoss = 50.0;                    // Stop Loss (points)
input double TakeProfit = 100.0;                 // Take Profit (points)
input bool UseTrailingStop = true;               // Use Trailing Stop
input double TrailingStop = 30.0;                // Trailing Stop (points)
input double TrailingStep = 10.0;                // Trailing Step (points)

input string Separator4 = "=== Trading Settings ===";
input int Magic = 123456;                        // Magic Number
input string TradeComment = "MA_Cross_MT4";      // Trade Comment
input int MaxPositions = 1;                      // Maximum Positions
input bool TradeOnNewBar = true;                 // Trade Only on New Bar

input string Separator5 = "=== Time Filter ===";
input bool UseTimeFilter = false;                // Use Time Filter
input int StartHour = 8;                         // Start Hour (0-23)
input int EndHour = 18;                          // End Hour (0-23)

//+------------------------------------------------------------------+
//| Global variables                                                 |
//+------------------------------------------------------------------+
double FastMA_Current, FastMA_Previous;
double SlowMA_Current, SlowMA_Previous;
double TrendMA_Current;
double RSI_Current;
double AvgVolume;

datetime LastBarTime;
bool NewBar;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   // Validate input parameters
   if(FastMA_Period >= SlowMA_Period)
   {
      Alert("Error: Fast MA period must be less than Slow MA period!");
      return(INIT_PARAMETERS_INCORRECT);
   }
   
   if(StopLoss <= 0 && UseAutoLot)
   {
      Alert("Error: Stop Loss must be greater than 0 for auto lot sizing!");
      return(INIT_PARAMETERS_INCORRECT);
   }
   
   // Initialize last bar time
   LastBarTime = Time[0];
   
   Print("Advanced MA Crossover EA initialized successfully");
   Print("Fast MA: ", FastMA_Period, ", Slow MA: ", SlowMA_Period);
   Print("Magic Number: ", Magic);
   
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   Print("Advanced MA Crossover EA deinitialized. Reason: ", reason);
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
   // Check for new bar
   CheckNewBar();
   
   // Only trade on new bar if enabled
   if(TradeOnNewBar && !NewBar)
      return;
   
   // Check time filter
   if(UseTimeFilter && !IsTimeToTrade())
      return;
   
   // Get indicator values
   if(!GetIndicatorValues())
      return;
   
   // Check for trading signals
   CheckTradingSignals();
   
   // Manage existing positions
   ManagePositions();
}

//+------------------------------------------------------------------+
//| Check for new bar                                               |
//+------------------------------------------------------------------+
void CheckNewBar()
{
   datetime CurrentBarTime = Time[0];
   NewBar = (CurrentBarTime != LastBarTime);
   
   if(NewBar)
      LastBarTime = CurrentBarTime;
}

//+------------------------------------------------------------------+
//| Check if it's time to trade                                     |
//+------------------------------------------------------------------+
bool IsTimeToTrade()
{
   int CurrentHour = Hour();
   
   if(StartHour <= EndHour)
      return (CurrentHour >= StartHour && CurrentHour <= EndHour);
   else
      return (CurrentHour >= StartHour || CurrentHour <= EndHour);
}

//+------------------------------------------------------------------+
//| Get indicator values                                             |
//+------------------------------------------------------------------+
bool GetIndicatorValues()
{
   // Check if we have enough bars
   if(Bars < MathMax(SlowMA_Period, TrendMA_Period) + 5)
   {
      Print("Not enough bars for calculation");
      return false;
   }
   
   // Get Moving Average values
   FastMA_Current = iMA(NULL, 0, FastMA_Period, 0, MA_Method, MA_Price, 0);
   FastMA_Previous = iMA(NULL, 0, FastMA_Period, 0, MA_Method, MA_Price, 1);
   SlowMA_Current = iMA(NULL, 0, SlowMA_Period, 0, MA_Method, MA_Price, 0);
   SlowMA_Previous = iMA(NULL, 0, SlowMA_Period, 0, MA_Method, MA_Price, 1);
   
   // Get Trend MA if enabled
   if(UseTrendFilter)
      TrendMA_Current = iMA(NULL, 0, TrendMA_Period, 0, MA_Method, MA_Price, 0);
   
   // Get RSI if enabled
   if(UseRSIFilter)
      RSI_Current = iRSI(NULL, 0, RSI_Period, MA_Price, 0);
   
   // Calculate average volume if enabled
   if(UseVolumeFilter)
   {
      AvgVolume = 0;
      for(int i = 1; i <= 10; i++)
         AvgVolume += Volume[i];
      AvgVolume = AvgVolume / 10;
   }
   
   // Check for invalid values
   if(FastMA_Current <= 0 || SlowMA_Current <= 0)
   {
      Print("Invalid MA values");
      return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Check for trading signals                                        |
//+------------------------------------------------------------------+
void CheckTradingSignals()
{
   // Check if we already have maximum positions
   if(GetPositionsCount() >= MaxPositions)
      return;
   
   // Check for crossover signals
   bool BullishCross = (FastMA_Current > SlowMA_Current && 
                        FastMA_Previous <= SlowMA_Previous);
   
   bool BearishCross = (FastMA_Current < SlowMA_Current && 
                        FastMA_Previous >= SlowMA_Previous);
   
   // Apply filters
   bool BuySignal = BullishCross && ApplyFilters(true);
   bool SellSignal = BearishCross && ApplyFilters(false);
   
   // Execute trades
   if(BuySignal)
      OpenPosition(OP_BUY);
   
   if(SellSignal)
      OpenPosition(OP_SELL);
}

//+------------------------------------------------------------------+
//| Apply signal filters                                             |
//+------------------------------------------------------------------+
bool ApplyFilters(bool IsBuy)
{
   // Volume filter
   if(UseVolumeFilter)
   {
      if(Volume[0] < AvgVolume * VolumeMultiplier)
         return false;
   }
   
   // Trend filter
   if(UseTrendFilter)
   {
      if(IsBuy && Close[0] < TrendMA_Current)
         return false;
      
      if(!IsBuy && Close[0] > TrendMA_Current)
         return false;
   }
   
   // RSI filter
   if(UseRSIFilter)
   {
      if(IsBuy && (RSI_Current < RSI_Oversold || RSI_Current > RSI_Overbought))
         return false;
      
      if(!IsBuy && (RSI_Current < RSI_Oversold || RSI_Current > RSI_Overbought))
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Open position                                                    |
//+------------------------------------------------------------------+
void OpenPosition(int OrderType)
{
   double Price, SL, TP;
   double Lots = UseAutoLot ? CalculateAutoLot() : LotSize;
   
   // Normalize lot size
   double MinLot = MarketInfo(Symbol(), MODE_MINLOT);
   double MaxLot = MarketInfo(Symbol(), MODE_MAXLOT);
   double LotStep = MarketInfo(Symbol(), MODE_LOTSTEP);
   
   Lots = MathMax(MinLot, MathMin(MaxLot, NormalizeDouble(Lots / LotStep, 0) * LotStep));
   
   if(OrderType == OP_BUY)
   {
      Price = Ask;
      SL = (StopLoss > 0) ? Price - StopLoss * Point : 0;
      TP = (TakeProfit > 0) ? Price + TakeProfit * Point : 0;
   }
   else
   {
      Price = Bid;
      SL = (StopLoss > 0) ? Price + StopLoss * Point : 0;
      TP = (TakeProfit > 0) ? Price - TakeProfit * Point : 0;
   }
   
   // Normalize prices
   SL = NormalizeDouble(SL, Digits);
   TP = NormalizeDouble(TP, Digits);
   
   // Send order
   int ticket = OrderSend(Symbol(), OrderType, Lots, Price, 3, SL, TP, TradeComment, Magic, 0, clrNONE);
   
   if(ticket > 0)
   {
      string OrderTypeStr = (OrderType == OP_BUY) ? "BUY" : "SELL";
      Print("Position opened: ", OrderTypeStr, " ", Lots, " lots at ", Price, " | Ticket: ", ticket);
   }
   else
   {
      Print("Error opening position: ", GetLastError());
   }
}

//+------------------------------------------------------------------+
//| Calculate automatic lot size                                     |
//+------------------------------------------------------------------+
double CalculateAutoLot()
{
   double Balance = AccountBalance();
   double RiskAmount = Balance * RiskPercent / 100.0;
   double TickValue = MarketInfo(Symbol(), MODE_TICKVALUE);
   
   if(TickValue == 0)
      return LotSize;
   
   double LotSize_Calculated = RiskAmount / (StopLoss * TickValue);
   
   return LotSize_Calculated;
}

//+------------------------------------------------------------------+
//| Manage existing positions                                        |
//+------------------------------------------------------------------+
void ManagePositions()
{
   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      if(OrderSelect(i, SELECT_BY_POS, MODE_TRADES))
      {
         if(OrderSymbol() == Symbol() && OrderMagicNumber() == Magic)
         {
            if(UseTrailingStop)
               UpdateTrailingStop(OrderTicket());
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Update trailing stop                                             |
//+------------------------------------------------------------------+
void UpdateTrailingStop(int Ticket)
{
   if(!OrderSelect(Ticket, SELECT_BY_TICKET))
      return;
   
   double NewSL = OrderStopLoss();
   double TrailPrice = 0.0;
   bool ModifyOrder = false;
   
   if(OrderType() == OP_BUY)
   {
      TrailPrice = Bid - TrailingStop * Point;
      
      if(TrailPrice > OrderStopLoss() + TrailingStep * Point || OrderStopLoss() == 0)
      {
         NewSL = NormalizeDouble(TrailPrice, Digits);
         ModifyOrder = true;
      }
   }
   else if(OrderType() == OP_SELL)
   {
      TrailPrice = Ask + TrailingStop * Point;
      
      if(TrailPrice < OrderStopLoss() - TrailingStep * Point || OrderStopLoss() == 0)
      {
         NewSL = NormalizeDouble(TrailPrice, Digits);
         ModifyOrder = true;
      }
   }
   
   if(ModifyOrder)
   {
      bool Result = OrderModify(OrderTicket(), OrderOpenPrice(), NewSL, OrderTakeProfit(), 0, clrNONE);
      
      if(Result)
         Print("Trailing stop updated for ticket ", OrderTicket(), " new SL: ", NewSL);
      else
         Print("Error updating trailing stop: ", GetLastError());
   }
}

//+------------------------------------------------------------------+
//| Get count of positions with our magic number                     |
//+------------------------------------------------------------------+
int GetPositionsCount()
{
   int Count = 0;
   
   for(int i = 0; i < OrdersTotal(); i++)
   {
      if(OrderSelect(i, SELECT_BY_POS, MODE_TRADES))
      {
         if(OrderSymbol() == Symbol() && OrderMagicNumber() == Magic)
            Count++;
      }
   }
   
   return Count;
}

//+------------------------------------------------------------------+
//| Display information on chart                                     |
//+------------------------------------------------------------------+
void DisplayInfo()
{
   string Info = "";
   Info += "\\n=== Advanced MA Crossover EA ===";
   Info += "\\nFast MA (" + IntegerToString(FastMA_Period) + "): " + DoubleToStr(FastMA_Current, Digits);
   Info += "\\nSlow MA (" + IntegerToString(SlowMA_Period) + "): " + DoubleToStr(SlowMA_Current, Digits);
   
   if(UseRSIFilter)
      Info += "\\nRSI (" + IntegerToString(RSI_Period) + "): " + DoubleToStr(RSI_Current, 2);
   
   if(UseVolumeFilter)
      Info += "\\nVolume Ratio: " + DoubleToStr(Volume[0] / AvgVolume, 2);
   
   Info += "\\nPositions: " + IntegerToString(GetPositionsCount()) + "/" + IntegerToString(MaxPositions);
   Info += "\\nSpread: " + DoubleToStr((Ask - Bid) / Point, 0) + " points";
   
   // Display on chart
   Comment(Info);
}

//+------------------------------------------------------------------+
//| Expert Advisor Features for MT4:                                |
//| 1. Moving Average crossover with multiple filters               |
//| 2. Volume confirmation                                          |
//| 3. Trend filter using longer MA                                 |
//| 4. RSI momentum filter                                          |
//| 5. Automatic lot sizing based on risk percentage                |
//| 6. Trailing stop loss functionality                             |
//| 7. Time-based trading filter                                   |
//| 8. Maximum position limit                                       |
//| 9. New bar trading option                                       |
//| 10. Comprehensive error handling                                |
//|                                                                 |
//| Compatible with MetaTrader 4 and IFX Terminal                   |
//+------------------------------------------------------------------+