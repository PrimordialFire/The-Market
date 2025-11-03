//+------------------------------------------------------------------+
//|                                     RSI_Divergence_Scanner.mq5 |
//|                                    Copyright 2023, Chapel Trading|
//|                                          https://chapel-trading   |
//+------------------------------------------------------------------+
#property copyright \"Copyright 2023, Chapel Trading\"
#property link      \"https://chapel-trading\"
#property version   \"1.00\"
#property description \"RSI Divergence Scanner and Trading Expert Advisor\"
#property description \"Detects regular and hidden RSI divergences with alerts\"

//--- Include standard libraries
#include <Trade\\Trade.mqh>
#include <Trade\\PositionInfo.mqh>

//--- Create instances
CTrade         trade;
CPositionInfo  position;

//+------------------------------------------------------------------+
//| Input parameters                                                 |
//+------------------------------------------------------------------+
input group \"=== RSI Settings ===\"
input int                  RSI_Period         = 14;           // RSI Period
input ENUM_APPLIED_PRICE   RSI_Price          = PRICE_CLOSE;  // RSI Applied Price
input double               RSI_Overbought     = 70.0;         // RSI Overbought Level
input double               RSI_Oversold       = 30.0;         // RSI Oversold Level

input group \"=== Divergence Detection ===\"
input int                  LookbackPeriod     = 5;            // Pivot Lookback Period
input int                  MaxDivergenceBars  = 60;           // Max Bars for Divergence
input double               MinDivStrength     = 2.0;          // Minimum Divergence Strength
input bool                 TradeRegularDiv    = true;         // Trade Regular Divergences
input bool                 TradeHiddenDiv     = false;        // Trade Hidden Divergences

input group \"=== Trading Settings ===\"
input double               LotSize            = 0.1;          // Lot Size
input bool                 UseAutoLot         = true;         // Use Auto Lot Sizing
input double               RiskPercent        = 2.0;          // Risk Percentage
input double               StopLoss           = 50.0;         // Stop Loss (points)
input double               TakeProfit         = 100.0;        // Take Profit (points)
input int                  Magic              = 789012;       // Magic Number
input string               TradeComment       = \"RSI_Div\";    // Trade Comment
input int                  MaxPositions       = 2;            // Maximum Positions

input group \"=== Alert Settings ===\"
input bool                 EnableAlerts       = true;         // Enable Alerts
input bool                 SendNotifications  = false;        // Send Push Notifications
input bool                 PlaySound          = true;         // Play Sound on Signal
input string               SoundFile          = \"alert.wav\";   // Sound File

//+------------------------------------------------------------------+
//| Structure for storing pivot data                                 |
//+------------------------------------------------------------------+
struct PivotData
{
   datetime time;
   double   price;
   double   rsi_value;
   int      bar_index;
   bool     is_high;
};

//+------------------------------------------------------------------+
//| Global variables                                                 |
//+------------------------------------------------------------------+
int            rsi_handle;
double         rsi_buffer[];
double         high_buffer[];
double         low_buffer[];

PivotData      price_highs[];
PivotData      price_lows[];
PivotData      rsi_highs[];
PivotData      rsi_lows[];

datetime       lastBarTime;
bool           newBar;
int            lastDivergenceBar = -1;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   //--- Set magic number
   trade.SetExpertMagicNumber(Magic);
   
   //--- Initialize RSI indicator
   rsi_handle = iRSI(_Symbol, PERIOD_CURRENT, RSI_Period, RSI_Price);
   
   if(rsi_handle == INVALID_HANDLE)
   {
      Print(\"Error creating RSI indicator\");
      return(INIT_FAILED);
   }
   
   //--- Set arrays as series
   ArraySetAsSeries(rsi_buffer, true);
   ArraySetAsSeries(high_buffer, true);
   ArraySetAsSeries(low_buffer, true);
   
   //--- Resize pivot arrays
   ArrayResize(price_highs, 10);
   ArrayResize(price_lows, 10);
   ArrayResize(rsi_highs, 10);
   ArrayResize(rsi_lows, 10);
   
   //--- Initialize arrays
   ArrayInitialize(price_highs, 0);
   ArrayInitialize(price_lows, 0);
   ArrayInitialize(rsi_highs, 0);
   ArrayInitialize(rsi_lows, 0);
   
   //--- Initialize last bar time
   lastBarTime = iTime(_Symbol, PERIOD_CURRENT, 0);
   
   Print(\"RSI Divergence Scanner EA initialized successfully\");
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   //--- Release indicator handle
   if(rsi_handle != INVALID_HANDLE)
      IndicatorRelease(rsi_handle);
   
   Print(\"RSI Divergence Scanner EA deinitialized\");
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
   //--- Check for new bar
   CheckNewBar();
   
   //--- Only process on new bar
   if(!newBar)
      return;
   
   //--- Get indicator and price data
   if(!GetIndicatorData())
      return;
   
   //--- Update pivot points
   UpdatePivotPoints();
   
   //--- Check for divergences
   CheckDivergences();
   
   //--- Manage existing positions (trailing stops, etc.)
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
//| Get indicator and price data                                     |
//+------------------------------------------------------------------+
bool GetIndicatorData()
{
   //--- Get RSI values
   if(CopyBuffer(rsi_handle, 0, 0, LookbackPeriod * 2 + 10, rsi_buffer) <= 0)
   {
      Print(\"Error copying RSI buffer\");
      return false;
   }
   
   //--- Get price data
   if(CopyHigh(_Symbol, PERIOD_CURRENT, 0, LookbackPeriod * 2 + 10, high_buffer) <= 0)
   {
      Print(\"Error copying high buffer\");
      return false;
   }
   
   if(CopyLow(_Symbol, PERIOD_CURRENT, 0, LookbackPeriod * 2 + 10, low_buffer) <= 0)
   {
      Print(\"Error copying low buffer\");
      return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Update pivot points                                              |
//+------------------------------------------------------------------+
void UpdatePivotPoints()
{
   int shift = LookbackPeriod;
   
   //--- Check for price high pivot
   if(IsPriceHighPivot(shift))
   {
      PivotData pivot;
      pivot.time = iTime(_Symbol, PERIOD_CURRENT, shift);
      pivot.price = high_buffer[shift];
      pivot.rsi_value = rsi_buffer[shift];
      pivot.bar_index = Bars(_Symbol, PERIOD_CURRENT) - shift - 1;
      pivot.is_high = true;
      
      AddPivotToArray(price_highs, pivot);
   }
   
   //--- Check for price low pivot
   if(IsPriceLowPivot(shift))
   {
      PivotData pivot;
      pivot.time = iTime(_Symbol, PERIOD_CURRENT, shift);
      pivot.price = low_buffer[shift];
      pivot.rsi_value = rsi_buffer[shift];
      pivot.bar_index = Bars(_Symbol, PERIOD_CURRENT) - shift - 1;
      pivot.is_high = false;
      
      AddPivotToArray(price_lows, pivot);
   }
   
   //--- Check for RSI high pivot
   if(IsRSIHighPivot(shift))
   {
      PivotData pivot;
      pivot.time = iTime(_Symbol, PERIOD_CURRENT, shift);
      pivot.price = high_buffer[shift];
      pivot.rsi_value = rsi_buffer[shift];
      pivot.bar_index = Bars(_Symbol, PERIOD_CURRENT) - shift - 1;
      pivot.is_high = true;
      
      AddPivotToArray(rsi_highs, pivot);
   }
   
   //--- Check for RSI low pivot
   if(IsRSILowPivot(shift))
   {
      PivotData pivot;
      pivot.time = iTime(_Symbol, PERIOD_CURRENT, shift);
      pivot.price = low_buffer[shift];
      pivot.rsi_value = rsi_buffer[shift];
      pivot.bar_index = Bars(_Symbol, PERIOD_CURRENT) - shift - 1;
      pivot.is_high = false;
      
      AddPivotToArray(rsi_lows, pivot);
   }
}

//+------------------------------------------------------------------+
//| Check if current bar is a price high pivot                       |
//+------------------------------------------------------------------+
bool IsPriceHighPivot(int shift)
{
   if(shift + LookbackPeriod >= ArraySize(high_buffer))
      return false;
   
   double centerValue = high_buffer[shift];
   
   //--- Check left side
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(high_buffer[shift + i] >= centerValue)
         return false;
   }
   
   //--- Check right side
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(shift - i < 0 || high_buffer[shift - i] >= centerValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Check if current bar is a price low pivot                        |
//+------------------------------------------------------------------+
bool IsPriceLowPivot(int shift)
{
   if(shift + LookbackPeriod >= ArraySize(low_buffer))
      return false;
   
   double centerValue = low_buffer[shift];
   
   //--- Check left side
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(low_buffer[shift + i] <= centerValue)
         return false;
   }
   
   //--- Check right side
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(shift - i < 0 || low_buffer[shift - i] <= centerValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Check if current bar is an RSI high pivot                        |
//+------------------------------------------------------------------+
bool IsRSIHighPivot(int shift)
{
   if(shift + LookbackPeriod >= ArraySize(rsi_buffer))
      return false;
   
   double centerValue = rsi_buffer[shift];
   
   //--- Check left side
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(rsi_buffer[shift + i] >= centerValue)
         return false;
   }
   
   //--- Check right side
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(shift - i < 0 || rsi_buffer[shift - i] >= centerValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Check if current bar is an RSI low pivot                         |
//+------------------------------------------------------------------+
bool IsRSILowPivot(int shift)
{
   if(shift + LookbackPeriod >= ArraySize(rsi_buffer))
      return false;
   
   double centerValue = rsi_buffer[shift];
   
   //--- Check left side
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(rsi_buffer[shift + i] <= centerValue)
         return false;
   }
   
   //--- Check right side
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(shift - i < 0 || rsi_buffer[shift - i] <= centerValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Add pivot to array (FIFO)                                       |
//+------------------------------------------------------------------+
void AddPivotToArray(PivotData &array[], PivotData &pivot)
{
   //--- Shift array elements
   for(int i = ArraySize(array) - 1; i > 0; i--)
   {
      array[i] = array[i-1];
   }
   
   //--- Add new pivot at the beginning
   array[0] = pivot;
}

//+------------------------------------------------------------------+
//| Check for divergences                                            |
//+------------------------------------------------------------------+
void CheckDivergences()
{
   //--- Check for bullish divergences (regular and hidden)
   if(TradeRegularDiv)
   {
      CheckBullishDivergence(true);   // Regular
      CheckBearishDivergence(true);   // Regular
   }
   
   if(TradeHiddenDiv)
   {
      CheckBullishDivergence(false);  // Hidden
      CheckBearishDivergence(false);  // Hidden
   }
}

//+------------------------------------------------------------------+
//| Check for bullish divergence                                     |
//+------------------------------------------------------------------+
void CheckBullishDivergence(bool isRegular)
{
   if(ArraySize(price_lows) < 2 || ArraySize(rsi_lows) < 2)
      return;
   
   //--- Get current pivots
   PivotData currentPriceLow = price_lows[0];
   PivotData currentRSILow = rsi_lows[0];
   
   //--- Check for matching time periods (approximately)
   if(MathAbs(currentPriceLow.bar_index - currentRSILow.bar_index) > 3)
      return;
   
   //--- Look for previous pivots
   for(int i = 1; i < ArraySize(price_lows); i++)
   {
      PivotData prevPriceLow = price_lows[i];
      
      //--- Find corresponding RSI low
      for(int j = 1; j < ArraySize(rsi_lows); j++)
      {
         PivotData prevRSILow = rsi_lows[j];
         
         //--- Check time alignment
         if(MathAbs(prevPriceLow.bar_index - prevRSILow.bar_index) > 3)
            continue;
         
         //--- Check if bars are within range
         int barsDiff = currentPriceLow.bar_index - prevPriceLow.bar_index;
         if(barsDiff <= 0 || barsDiff > MaxDivergenceBars)
            continue;
         
         bool divergenceFound = false;
         double divStrength = 0;
         
         if(isRegular)
         {
            //--- Regular bullish divergence: Lower price low, Higher RSI low
            if(currentPriceLow.price < prevPriceLow.price && 
               currentRSILow.rsi_value > prevRSILow.rsi_value)
            {
               divStrength = CalculateDivergenceStrength(currentPriceLow.price, prevPriceLow.price,
                                                        currentRSILow.rsi_value, prevRSILow.rsi_value, true);
               divergenceFound = (divStrength >= MinDivStrength);
            }
         }
         else
         {
            //--- Hidden bullish divergence: Higher price low, Lower RSI low
            if(currentPriceLow.price > prevPriceLow.price && 
               currentRSILow.rsi_value < prevRSILow.rsi_value)
            {
               divStrength = CalculateDivergenceStrength(currentPriceLow.price, prevPriceLow.price,
                                                        currentRSILow.rsi_value, prevRSILow.rsi_value, false);
               divergenceFound = (divStrength >= MinDivStrength);
            }
         }
         
         if(divergenceFound && currentPriceLow.bar_index != lastDivergenceBar)
         {
            //--- Send alert
            string alertMsg = StringFormat(\"%s %s Bullish Divergence detected on %s | Strength: %.2f\",
                                          _Symbol, isRegular ? \"Regular\" : \"Hidden\", 
                                          TimeToString(currentPriceLow.time), divStrength);
            
            if(EnableAlerts)
               Alert(alertMsg);
            
            if(SendNotifications)
               SendNotification(alertMsg);
            
            if(PlaySound)
               PlaySound(SoundFile);
            
            Print(alertMsg);
            
            //--- Execute buy trade
            if(GetPositionsCount() < MaxPositions)
               ExecuteTrade(ORDER_TYPE_BUY, divStrength);
            
            lastDivergenceBar = currentPriceLow.bar_index;
            return;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Check for bearish divergence                                     |
//+------------------------------------------------------------------+
void CheckBearishDivergence(bool isRegular)
{
   if(ArraySize(price_highs) < 2 || ArraySize(rsi_highs) < 2)
      return;
   
   //--- Get current pivots
   PivotData currentPriceHigh = price_highs[0];
   PivotData currentRSIHigh = rsi_highs[0];
   
   //--- Check for matching time periods
   if(MathAbs(currentPriceHigh.bar_index - currentRSIHigh.bar_index) > 3)
      return;
   
   //--- Look for previous pivots
   for(int i = 1; i < ArraySize(price_highs); i++)
   {
      PivotData prevPriceHigh = price_highs[i];
      
      //--- Find corresponding RSI high
      for(int j = 1; j < ArraySize(rsi_highs); j++)
      {
         PivotData prevRSIHigh = rsi_highs[j];
         
         //--- Check time alignment
         if(MathAbs(prevPriceHigh.bar_index - prevRSIHigh.bar_index) > 3)
            continue;
         
         //--- Check if bars are within range
         int barsDiff = currentPriceHigh.bar_index - prevPriceHigh.bar_index;
         if(barsDiff <= 0 || barsDiff > MaxDivergenceBars)
            continue;
         
         bool divergenceFound = false;
         double divStrength = 0;
         
         if(isRegular)
         {
            //--- Regular bearish divergence: Higher price high, Lower RSI high
            if(currentPriceHigh.price > prevPriceHigh.price && 
               currentRSIHigh.rsi_value < prevRSIHigh.rsi_value)
            {
               divStrength = CalculateDivergenceStrength(currentPriceHigh.price, prevPriceHigh.price,
                                                        currentRSIHigh.rsi_value, prevRSIHigh.rsi_value, true);
               divergenceFound = (divStrength >= MinDivStrength);
            }
         }
         else
         {
            //--- Hidden bearish divergence: Lower price high, Higher RSI high
            if(currentPriceHigh.price < prevPriceHigh.price && 
               currentRSIHigh.rsi_value > prevRSIHigh.rsi_value)
            {
               divStrength = CalculateDivergenceStrength(currentPriceHigh.price, prevPriceHigh.price,
                                                        currentRSIHigh.rsi_value, prevRSIHigh.rsi_value, false);
               divergenceFound = (divStrength >= MinDivStrength);
            }
         }
         
         if(divergenceFound && currentPriceHigh.bar_index != lastDivergenceBar)
         {
            //--- Send alert
            string alertMsg = StringFormat(\"%s %s Bearish Divergence detected on %s | Strength: %.2f\",
                                          _Symbol, isRegular ? \"Regular\" : \"Hidden\", 
                                          TimeToString(currentPriceHigh.time), divStrength);
            
            if(EnableAlerts)
               Alert(alertMsg);
            
            if(SendNotifications)
               SendNotification(alertMsg);
            
            if(PlaySound)
               PlaySound(SoundFile);
            
            Print(alertMsg);
            
            //--- Execute sell trade
            if(GetPositionsCount() < MaxPositions)
               ExecuteTrade(ORDER_TYPE_SELL, divStrength);
            
            lastDivergenceBar = currentPriceHigh.bar_index;
            return;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Calculate divergence strength                                    |
//+------------------------------------------------------------------+
double CalculateDivergenceStrength(double currentPrice, double prevPrice, 
                                  double currentRSI, double prevRSI, bool isRegular)
{
   double priceDiff = MathAbs((currentPrice - prevPrice) / prevPrice * 100);
   double rsiDiff = MathAbs(currentRSI - prevRSI);
   
   return priceDiff + rsiDiff * 0.5;  // Weight price movement more heavily
}

//+------------------------------------------------------------------+
//| Execute trade based on divergence                                |
//+------------------------------------------------------------------+
void ExecuteTrade(ENUM_ORDER_TYPE orderType, double divStrength)
{
   double price = (orderType == ORDER_TYPE_BUY) ? 
                  SymbolInfoDouble(_Symbol, SYMBOL_ASK) :
                  SymbolInfoDouble(_Symbol, SYMBOL_BID);
   
   double lotSize = UseAutoLot ? CalculateAutoLot() : LotSize;
   
   //--- Adjust lot size based on divergence strength (optional)
   if(divStrength > 5.0)
      lotSize *= 1.2;  // Increase position size for stronger divergences
   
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
   string comment = TradeComment + \"_Str:\" + DoubleToString(divStrength, 1);
   
   if(trade.PositionOpen(_Symbol, orderType, lotSize, price, sl, tp, comment))
   {
      Print(\"Divergence trade opened: \", EnumToString(orderType), \" \", lotSize, \" lots at \", price, 
            \" | Strength: \", divStrength);
   }
   else
   {
      Print(\"Error opening divergence trade: \", trade.ResultRetcode());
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
   // Add position management logic here (trailing stops, partial closes, etc.)
   // This is a placeholder for additional position management features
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
//| RSI Divergence Scanner Features:                                 |
//| 1. Detects regular and hidden RSI divergences                   |
//| 2. Configurable pivot detection parameters                      |
//| 3. Divergence strength calculation                              |
//| 4. Multiple alert methods (Alert, Notification, Sound)         |
//| 5. Automatic trading based on divergence signals               |
//| 6. Risk management with auto lot sizing                        |
//| 7. Position size adjustment based on divergence strength       |
//| 8. Comprehensive error handling and logging                    |
//+------------------------------------------------------------------+