//+------------------------------------------------------------------+
//|                                     RSI_Divergence_Scanner.mq4 |
//|                                    Copyright 2025, Chapel Trading|
//|                                          https://chapel-trading   |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, Chapel Trading"
#property link      "https://chapel-trading"
#property version   "1.00"
#property description "RSI Divergence Scanner and Trading Expert Advisor for MT4"
#property description "Detects regular and hidden RSI divergences with alerts"

//+------------------------------------------------------------------+
//| Input parameters                                                 |
//+------------------------------------------------------------------+
input string Separator1 = "=== RSI Settings ===";
input int RSI_Period = 14;                       // RSI Period
input int RSI_Price = PRICE_CLOSE;               // RSI Applied Price
input double RSI_Overbought = 70.0;              // RSI Overbought Level
input double RSI_Oversold = 30.0;                // RSI Oversold Level

input string Separator2 = "=== Divergence Detection ===";
input int LookbackPeriod = 5;                    // Pivot Lookback Period
input int MaxDivergenceBars = 60;                // Max Bars for Divergence
input double MinDivStrength = 2.0;               // Minimum Divergence Strength
input bool TradeRegularDiv = true;               // Trade Regular Divergences
input bool TradeHiddenDiv = false;               // Trade Hidden Divergences

input string Separator3 = "=== Trading Settings ===";
input double LotSize = 0.1;                      // Lot Size
input bool UseAutoLot = true;                    // Use Auto Lot Sizing
input double RiskPercent = 2.0;                  // Risk Percentage
input double StopLoss = 50.0;                    // Stop Loss (points)
input double TakeProfit = 100.0;                 // Take Profit (points)
input int Magic = 789012;                        // Magic Number
input string TradeComment = "RSI_Div_MT4";       // Trade Comment
input int MaxPositions = 2;                      // Maximum Positions

input string Separator4 = "=== Alert Settings ===";
input bool EnableAlerts = true;                  // Enable Alerts
input bool SendNotifications = false;            // Send Push Notifications
input bool PlaySounds = true;                    // Play Sound on Signal
input string SoundFile = "alert.wav";            // Sound File

input string Separator5 = "=== Visual Settings ===";
input bool ShowDivergenceLines = true;           // Show Divergence Lines
input color BullishDivColor = clrLime;           // Bullish Divergence Color
input color BearishDivColor = clrRed;            // Bearish Divergence Color

//+------------------------------------------------------------------+
//| Global variables                                                 |
//+------------------------------------------------------------------+
struct PivotData
{
   datetime time;
   double   price;
   double   rsi_value;
   int      bar_index;
   bool     is_high;
};

PivotData PriceHighs[10];
PivotData PriceLows[10];
PivotData RSIHighs[10];
PivotData RSILows[10];

int PriceHighsCount = 0;
int PriceLowsCount = 0;
int RSIHighsCount = 0;
int RSILowsCount = 0;

datetime LastBarTime;
bool NewBar;
int LastDivergenceBar = -1;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   // Initialize struct arrays manually (ArrayInitialize doesn't work with structs)
   for(int i = 0; i < 10; i++)
   {
      PriceHighs[i].time = 0;
      PriceHighs[i].price = 0.0;
      PriceHighs[i].rsi_value = 0.0;
      PriceHighs[i].bar_index = 0;
      PriceHighs[i].is_high = false;
      
      PriceLows[i].time = 0;
      PriceLows[i].price = 0.0;
      PriceLows[i].rsi_value = 0.0;
      PriceLows[i].bar_index = 0;
      PriceLows[i].is_high = false;
      
      RSIHighs[i].time = 0;
      RSIHighs[i].price = 0.0;
      RSIHighs[i].rsi_value = 0.0;
      RSIHighs[i].bar_index = 0;
      RSIHighs[i].is_high = false;
      
      RSILows[i].time = 0;
      RSILows[i].price = 0.0;
      RSILows[i].rsi_value = 0.0;
      RSILows[i].bar_index = 0;
      RSILows[i].is_high = false;
   }
   
   // Initialize counters
   PriceHighsCount = 0;
   PriceLowsCount = 0;
   RSIHighsCount = 0;
   RSILowsCount = 0;
   
   // Initialize last bar time
   LastBarTime = Time[0];
   
   Print("RSI Divergence Scanner EA initialized successfully");
   Print("RSI Period: ", RSI_Period);
   Print("Lookback Period: ", LookbackPeriod);
   Print("Magic Number: ", Magic);
   
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   // Remove all divergence lines
   RemoveAllDivergenceLines();
   
   Print("RSI Divergence Scanner EA deinitialized. Reason: ", reason);
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
   // Check for new bar
   CheckNewBar();
   
   // Only process on new bar
   if(!NewBar)
      return;
   
   // Check if we have enough bars
   if(Bars < RSI_Period + LookbackPeriod * 2 + 10)
      return;
   
   // Update pivot points
   UpdatePivotPoints();
   
   // Check for divergences
   CheckDivergences();
   
   // Display information
   DisplayInfo();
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
//| Update pivot points                                              |
//+------------------------------------------------------------------+
void UpdatePivotPoints()
{
   int Shift = LookbackPeriod;
   
   // Check for price high pivot
   if(IsPriceHighPivot(Shift))
   {
      PivotData Pivot;
      Pivot.time = Time[Shift];
      Pivot.price = High[Shift];
      Pivot.rsi_value = iRSI(NULL, 0, RSI_Period, RSI_Price, Shift);
      Pivot.bar_index = Bars - Shift - 1;
      Pivot.is_high = true;
      
      AddPivotToArray(PriceHighs, PriceHighsCount, Pivot, 10);
   }
   
   // Check for price low pivot
   if(IsPriceLowPivot(Shift))
   {
      PivotData Pivot;
      Pivot.time = Time[Shift];
      Pivot.price = Low[Shift];
      Pivot.rsi_value = iRSI(NULL, 0, RSI_Period, RSI_Price, Shift);
      Pivot.bar_index = Bars - Shift - 1;
      Pivot.is_high = false;
      
      AddPivotToArray(PriceLows, PriceLowsCount, Pivot, 10);
   }
   
   // Check for RSI high pivot
   if(IsRSIHighPivot(Shift))
   {
      PivotData Pivot;
      Pivot.time = Time[Shift];
      Pivot.price = High[Shift];
      Pivot.rsi_value = iRSI(NULL, 0, RSI_Period, RSI_Price, Shift);
      Pivot.bar_index = Bars - Shift - 1;
      Pivot.is_high = true;
      
      AddPivotToArray(RSIHighs, RSIHighsCount, Pivot, 10);
   }
   
   // Check for RSI low pivot
   if(IsRSILowPivot(Shift))
   {
      PivotData Pivot;
      Pivot.time = Time[Shift];
      Pivot.price = Low[Shift];
      Pivot.rsi_value = iRSI(NULL, 0, RSI_Period, RSI_Price, Shift);
      Pivot.bar_index = Bars - Shift - 1;
      Pivot.is_high = false;
      
      AddPivotToArray(RSILows, RSILowsCount, Pivot, 10);
   }
}

//+------------------------------------------------------------------+
//| Check if bar is a price high pivot                               |
//+------------------------------------------------------------------+
bool IsPriceHighPivot(int Shift)
{
   if(Shift + LookbackPeriod >= Bars || Shift - LookbackPeriod < 0)
      return false;
   
   double CenterValue = High[Shift];
   
   // Check left and right sides
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(High[Shift + i] >= CenterValue || High[Shift - i] >= CenterValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Check if bar is a price low pivot                                |
//+------------------------------------------------------------------+
bool IsPriceLowPivot(int Shift)
{
   if(Shift + LookbackPeriod >= Bars || Shift - LookbackPeriod < 0)
      return false;
   
   double CenterValue = Low[Shift];
   
   // Check left and right sides
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(Low[Shift + i] <= CenterValue || Low[Shift - i] <= CenterValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Check if bar is an RSI high pivot                                |
//+------------------------------------------------------------------+
bool IsRSIHighPivot(int Shift)
{
   if(Shift + LookbackPeriod >= Bars || Shift - LookbackPeriod < 0)
      return false;
   
   double CenterValue = iRSI(NULL, 0, RSI_Period, RSI_Price, Shift);
   
   // Check left and right sides
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(iRSI(NULL, 0, RSI_Period, RSI_Price, Shift + i) >= CenterValue || 
         iRSI(NULL, 0, RSI_Period, RSI_Price, Shift - i) >= CenterValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Check if bar is an RSI low pivot                                 |
//+------------------------------------------------------------------+
bool IsRSILowPivot(int Shift)
{
   if(Shift + LookbackPeriod >= Bars || Shift - LookbackPeriod < 0)
      return false;
   
   double CenterValue = iRSI(NULL, 0, RSI_Period, RSI_Price, Shift);
   
   // Check left and right sides
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(iRSI(NULL, 0, RSI_Period, RSI_Price, Shift + i) <= CenterValue || 
         iRSI(NULL, 0, RSI_Period, RSI_Price, Shift - i) <= CenterValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Add pivot to array (FIFO)                                       |
//+------------------------------------------------------------------+
void AddPivotToArray(PivotData &Array[], int &Count, PivotData &Pivot, int MaxSize)
{
   // Shift existing elements
   for(int i = MathMin(Count, MaxSize - 1); i > 0; i--)
   {
      Array[i] = Array[i-1];
   }
   
   // Add new pivot at the beginning
   Array[0] = Pivot;
   
   // Update count
   if(Count < MaxSize)
      Count++;
}

//+------------------------------------------------------------------+
//| Check for divergences                                            |
//+------------------------------------------------------------------+
void CheckDivergences()
{
   // Check for bullish divergences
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
void CheckBullishDivergence(bool IsRegular)
{
   if(PriceLowsCount < 2 || RSILowsCount < 2)
      return;
   
   PivotData CurrentPriceLow = PriceLows[0];
   PivotData CurrentRSILow = RSILows[0];
   
   // Check for matching time periods (approximately)
   if(MathAbs(CurrentPriceLow.bar_index - CurrentRSILow.bar_index) > 3)
      return;
   
   // Look for previous pivots
   for(int i = 1; i < PriceLowsCount; i++)
   {
      PivotData PrevPriceLow = PriceLows[i];
      
      // Find corresponding RSI low
      for(int j = 1; j < RSILowsCount; j++)
      {
         PivotData PrevRSILow = RSILows[j];
         
         // Check time alignment
         if(MathAbs(PrevPriceLow.bar_index - PrevRSILow.bar_index) > 3)
            continue;
         
         // Check if bars are within range
         int BarsDiff = CurrentPriceLow.bar_index - PrevPriceLow.bar_index;
         if(BarsDiff <= 0 || BarsDiff > MaxDivergenceBars)
            continue;
         
         bool DivergenceFound = false;
         double DivStrength = 0;
         
         if(IsRegular)
         {
            // Regular bullish divergence: Lower price low, Higher RSI low
            if(CurrentPriceLow.price < PrevPriceLow.price && 
               CurrentRSILow.rsi_value > PrevRSILow.rsi_value)
            {
               DivStrength = CalculateDivergenceStrength(CurrentPriceLow.price, PrevPriceLow.price,
                                                        CurrentRSILow.rsi_value, PrevRSILow.rsi_value);
               DivergenceFound = (DivStrength >= MinDivStrength);
            }
         }
         else
         {
            // Hidden bullish divergence: Higher price low, Lower RSI low
            if(CurrentPriceLow.price > PrevPriceLow.price && 
               CurrentRSILow.rsi_value < PrevRSILow.rsi_value)
            {
               DivStrength = CalculateDivergenceStrength(CurrentPriceLow.price, PrevPriceLow.price,
                                                        CurrentRSILow.rsi_value, PrevRSILow.rsi_value);
               DivergenceFound = (DivStrength >= MinDivStrength);
            }
         }
         
         if(DivergenceFound && CurrentPriceLow.bar_index != LastDivergenceBar)
         {
            // Send alert
            string AlertMsg = Symbol() + " " + (IsRegular ? "Regular" : "Hidden") + 
                             " Bullish Divergence detected! Strength: " + DoubleToStr(DivStrength, 2);
            
            if(EnableAlerts)
               Alert(AlertMsg);
            
            if(SendNotifications)
               SendNotification(AlertMsg);
            
            if(PlaySounds)
               PlaySound(SoundFile);
            
            Print(AlertMsg);
            
            // Draw divergence line
            if(ShowDivergenceLines)
               DrawDivergenceLine(PrevPriceLow.time, CurrentPriceLow.time, 
                                 PrevPriceLow.price, CurrentPriceLow.price, 
                                 BullishDivColor, "BullDiv_" + IntegerToString(CurrentPriceLow.bar_index));
            
            // Execute buy trade
            if(GetPositionsCount() < MaxPositions)
               ExecuteTrade(OP_BUY, DivStrength);
            
            LastDivergenceBar = CurrentPriceLow.bar_index;
            return;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Check for bearish divergence                                     |
//+------------------------------------------------------------------+
void CheckBearishDivergence(bool IsRegular)
{
   if(PriceHighsCount < 2 || RSIHighsCount < 2)
      return;
   
   PivotData CurrentPriceHigh = PriceHighs[0];
   PivotData CurrentRSIHigh = RSIHighs[0];
   
   // Check for matching time periods
   if(MathAbs(CurrentPriceHigh.bar_index - CurrentRSIHigh.bar_index) > 3)
      return;
   
   // Look for previous pivots
   for(int i = 1; i < PriceHighsCount; i++)
   {
      PivotData PrevPriceHigh = PriceHighs[i];
      
      // Find corresponding RSI high
      for(int j = 1; j < RSIHighsCount; j++)
      {
         PivotData PrevRSIHigh = RSIHighs[j];
         
         // Check time alignment
         if(MathAbs(PrevPriceHigh.bar_index - PrevRSIHigh.bar_index) > 3)
            continue;
         
         // Check if bars are within range
         int BarsDiff = CurrentPriceHigh.bar_index - PrevPriceHigh.bar_index;
         if(BarsDiff <= 0 || BarsDiff > MaxDivergenceBars)
            continue;
         
         bool DivergenceFound = false;
         double DivStrength = 0;
         
         if(IsRegular)
         {
            // Regular bearish divergence: Higher price high, Lower RSI high
            if(CurrentPriceHigh.price > PrevPriceHigh.price && 
               CurrentRSIHigh.rsi_value < PrevRSIHigh.rsi_value)
            {
               DivStrength = CalculateDivergenceStrength(CurrentPriceHigh.price, PrevPriceHigh.price,
                                                        CurrentRSIHigh.rsi_value, PrevRSIHigh.rsi_value);
               DivergenceFound = (DivStrength >= MinDivStrength);
            }
         }
         else
         {
            // Hidden bearish divergence: Lower price high, Higher RSI high
            if(CurrentPriceHigh.price < PrevPriceHigh.price && 
               CurrentRSIHigh.rsi_value > PrevRSIHigh.rsi_value)
            {
               DivStrength = CalculateDivergenceStrength(CurrentPriceHigh.price, PrevPriceHigh.price,
                                                        CurrentRSIHigh.rsi_value, PrevRSIHigh.rsi_value);
               DivergenceFound = (DivStrength >= MinDivStrength);
            }
         }
         
         if(DivergenceFound && CurrentPriceHigh.bar_index != LastDivergenceBar)
         {
            // Send alert
            string AlertMsg = Symbol() + " " + (IsRegular ? "Regular" : "Hidden") + 
                             " Bearish Divergence detected! Strength: " + DoubleToStr(DivStrength, 2);
            
            if(EnableAlerts)
               Alert(AlertMsg);
            
            if(SendNotifications)
               SendNotification(AlertMsg);
            
            if(PlaySounds)
               PlaySound(SoundFile);
            
            Print(AlertMsg);
            
            // Draw divergence line
            if(ShowDivergenceLines)
               DrawDivergenceLine(PrevPriceHigh.time, CurrentPriceHigh.time, 
                                 PrevPriceHigh.price, CurrentPriceHigh.price, 
                                 BearishDivColor, "BearDiv_" + IntegerToString(CurrentPriceHigh.bar_index));
            
            // Execute sell trade
            if(GetPositionsCount() < MaxPositions)
               ExecuteTrade(OP_SELL, DivStrength);
            
            LastDivergenceBar = CurrentPriceHigh.bar_index;
            return;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Calculate divergence strength                                    |
//+------------------------------------------------------------------+
double CalculateDivergenceStrength(double CurrentPrice, double PrevPrice, 
                                  double CurrentRSI, double PrevRSI)
{
   double PriceDiff = MathAbs((CurrentPrice - PrevPrice) / PrevPrice * 100);
   double RSIDiff = MathAbs(CurrentRSI - PrevRSI);
   
   return PriceDiff + RSIDiff * 0.5;  // Weight price movement more heavily
}

//+------------------------------------------------------------------+
//| Execute trade based on divergence                                |
//+------------------------------------------------------------------+
void ExecuteTrade(int OrderType, double DivStrength)
{
   double Price, SL, TP;
   double Lots = UseAutoLot ? CalculateAutoLot() : LotSize;
   
   // Adjust lot size based on divergence strength (optional)
   if(DivStrength > 5.0)
      Lots = Lots * 1.2;  // Increase position size for stronger divergences
   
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
   string Comment = TradeComment + "_Str:" + DoubleToStr(DivStrength, 1);
   int Ticket = OrderSend(Symbol(), OrderType, Lots, Price, 3, SL, TP, Comment, Magic, 0, clrNONE);
   
   if(Ticket > 0)
   {
      string OrderTypeStr = (OrderType == OP_BUY) ? "BUY" : "SELL";
      Print("Divergence trade opened: ", OrderTypeStr, " ", Lots, " lots at ", Price, 
            " | Strength: ", DivStrength, " | Ticket: ", Ticket);
   }
   else
   {
      Print("Error opening divergence trade: ", GetLastError());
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
//| Draw divergence line on chart                                   |
//+------------------------------------------------------------------+
void DrawDivergenceLine(datetime Time1, datetime Time2, double Price1, double Price2, 
                       color LineColor, string LineName)
{
   ObjectDelete(LineName);
   ObjectCreate(LineName, OBJ_TREND, 0, Time1, Price1, Time2, Price2);
   ObjectSet(LineName, OBJPROP_COLOR, LineColor);
   ObjectSet(LineName, OBJPROP_STYLE, STYLE_SOLID);
   ObjectSet(LineName, OBJPROP_WIDTH, 2);
   ObjectSet(LineName, OBJPROP_RAY, false);
}

//+------------------------------------------------------------------+
//| Remove all divergence lines                                      |
//+------------------------------------------------------------------+
void RemoveAllDivergenceLines()
{
   for(int i = ObjectsTotal() - 1; i >= 0; i--)
   {
      string Name = ObjectName(i);
      if(StringFind(Name, "BullDiv_") >= 0 || StringFind(Name, "BearDiv_") >= 0)
         ObjectDelete(Name);
   }
}

//+------------------------------------------------------------------+
//| Display information on chart                                     |
//+------------------------------------------------------------------+
void DisplayInfo()
{
   double CurrentRSI = iRSI(NULL, 0, RSI_Period, RSI_Price, 0);
   
   string Info = "";
   Info += "\\n=== RSI Divergence Scanner ===";
   Info += "\\nRSI (" + IntegerToString(RSI_Period) + "): " + DoubleToStr(CurrentRSI, 2);
   
   string RSICondition = (CurrentRSI > RSI_Overbought) ? "Overbought" : 
                        (CurrentRSI < RSI_Oversold) ? "Oversold" : "Neutral";
   Info += "\\nRSI Condition: " + RSICondition;
   
   Info += "\\nPrice Highs: " + IntegerToString(PriceHighsCount);
   Info += "\\nPrice Lows: " + IntegerToString(PriceLowsCount);
   Info += "\\nRSI Highs: " + IntegerToString(RSIHighsCount);
   Info += "\\nRSI Lows: " + IntegerToString(RSILowsCount);
   
   Info += "\\nPositions: " + IntegerToString(GetPositionsCount()) + "/" + IntegerToString(MaxPositions);
   
   Comment(Info);
}

//+------------------------------------------------------------------+
//| RSI Divergence Scanner Features for MT4:                        |
//| 1. Detects regular and hidden RSI divergences                   |
//| 2. Configurable pivot detection parameters                      |
//| 3. Divergence strength calculation                              |
//| 4. Multiple alert methods (Alert, Notification, Sound)         |
//| 5. Automatic trading based on divergence signals               |
//| 6. Risk management with auto lot sizing                        |
//| 7. Position size adjustment based on divergence strength       |
//| 8. Visual divergence lines on chart                            |
//| 9. Comprehensive error handling and logging                    |
//| 10. Compatible with MetaTrader 4 and IFX Terminal              |
//+------------------------------------------------------------------+