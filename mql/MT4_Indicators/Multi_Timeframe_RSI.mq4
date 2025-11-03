//+------------------------------------------------------------------+
//|                                        Multi_Timeframe_RSI.mq4 |
//|                                    Copyright 2025, Chapel Trading|
//|                                          https://chapel-trading   |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, Chapel Trading"
#property link      "https://chapel-trading"
#property version   "1.00"
#property description "Multi-Timeframe RSI Indicator with Divergence Detection for MT4"

#property indicator_separate_window
#property indicator_buffers 3
#property indicator_color1 DodgerBlue
#property indicator_color2 Orange
#property indicator_color3 LimeGreen
#property indicator_width1 2
#property indicator_width2 1
#property indicator_width3 1

#property indicator_level1 70
#property indicator_level2 50
#property indicator_level3 30
#property indicator_levelcolor Gray
#property indicator_levelstyle STYLE_DOT

//+------------------------------------------------------------------+
//| Input parameters                                                 |
//+------------------------------------------------------------------+
input string Separator1 = "=== RSI Settings ===";
input int RSI_Period = 14;                       // RSI Period
input int RSI_Price = PRICE_CLOSE;               // Applied Price

input string Separator2 = "=== Multi-Timeframe Settings ===";
input int HigherTF1 = PERIOD_H1;                 // Higher Timeframe 1
input int HigherTF2 = PERIOD_H4;                 // Higher Timeframe 2

input string Separator3 = "=== Overbought/Oversold Levels ===";
input double OverboughtLevel = 70.0;             // Overbought Level
input double OversoldLevel = 30.0;               // Oversold Level

input string Separator4 = "=== Divergence Detection ===";
input bool ShowDivergences = true;               // Show Divergences
input int LookbackPeriod = 5;                    // Pivot Lookback Period
input int MaxDivBars = 50;                       // Max Bars for Divergence
input double MinDivStrength = 2.0;               // Min Divergence Strength

input string Separator5 = "=== Visual Settings ===";
input bool ShowLevels = true;                    // Show OB/OS Levels
input bool ColorBars = true;                     // Color Background
input bool ShowAlerts = true;                    // Show Alerts
input color BullDivColor = Lime;                 // Bullish Divergence Color
input color BearDivColor = Red;                  // Bearish Divergence Color

//+------------------------------------------------------------------+
//| Indicator buffers                                                |
//+------------------------------------------------------------------+
double RSI_Current[];      // Current timeframe RSI
double RSI_HTF1[];         // Higher timeframe 1 RSI
double RSI_HTF2[];         // Higher timeframe 2 RSI

//+------------------------------------------------------------------+
//| Divergence detection variables                                   |
//+------------------------------------------------------------------+
struct PivotPoint
{
   datetime time;
   double   price;
   double   rsi_value;
   int      bar_index;
   bool     is_high;
};

PivotPoint PriceHighs[10];
PivotPoint PriceLows[10];
PivotPoint RSIHighs[10];
PivotPoint RSILows[10];

int PriceHighsCount = 0;
int PriceLowsCount = 0;
int RSIHighsCount = 0;
int RSILowsCount = 0;

datetime LastAlertTime = 0;

//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
{
   // Set indicator buffers
   IndicatorBuffers(3);
   SetIndexBuffer(0, RSI_Current);
   SetIndexBuffer(1, RSI_HTF1);
   SetIndexBuffer(2, RSI_HTF2);
   
   // Set indicator properties
   SetIndexStyle(0, DRAW_LINE, STYLE_SOLID, 2, DodgerBlue);
   SetIndexStyle(1, DRAW_LINE, STYLE_SOLID, 1, Orange);
   SetIndexStyle(2, DRAW_LINE, STYLE_DASH, 1, LimeGreen);
   
   // Set labels
   SetIndexLabel(0, "RSI(" + IntegerToString(RSI_Period) + ") - Current TF");
   SetIndexLabel(1, "RSI(" + IntegerToString(RSI_Period) + ") - " + GetTimeframeString(HigherTF1));
   SetIndexLabel(2, "RSI(" + IntegerToString(RSI_Period) + ") - " + GetTimeframeString(HigherTF2));
   
   // Set indicator name
   IndicatorShortName("Multi-TF RSI(" + IntegerToString(RSI_Period) + ")");
   
   // Set indicator digits
   IndicatorDigits(2);
   
   // Initialize pivot arrays
   ArrayInitialize(PriceHighs, 0);
   ArrayInitialize(PriceLows, 0);
   ArrayInitialize(RSIHighs, 0);
   ArrayInitialize(RSILows, 0);
   
   PriceHighsCount = 0;
   PriceLowsCount = 0;
   RSIHighsCount = 0;
   RSILowsCount = 0;
   
   Print("Multi-Timeframe RSI indicator initialized successfully");
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Custom indicator deinitialization function                       |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   // Remove all divergence lines
   RemoveAllDivergenceLines();
   
   Print("Multi-Timeframe RSI indicator deinitialized. Reason: ", reason);
}

//+------------------------------------------------------------------+
//| Custom indicator calculation function                            |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
{
   // Check if we have enough data
   if(rates_total < RSI_Period + 1)
      return(0);
   
   // Calculate start position
   int start = prev_calculated;
   if(start == 0)
      start = RSI_Period;
   
   // Calculate RSI values
   for(int i = start; i < rates_total; i++)
   {
      // Current timeframe RSI
      RSI_Current[i] = iRSI(NULL, 0, RSI_Period, RSI_Price, rates_total - 1 - i);
      
      // Higher timeframe RSI values
      RSI_HTF1[i] = GetHigherTimeframeRSI(HigherTF1, time[i]);
      RSI_HTF2[i] = GetHigherTimeframeRSI(HigherTF2, time[i]);
   }
   
   // Detect divergences on new bar
   if(ShowDivergences && rates_total > prev_calculated + 1)
   {
      DetectDivergences(rates_total, time, high, low);
   }
   
   // Color background based on RSI conditions
   if(ColorBars)
   {
      ColorBackground(rates_total, time);
   }
   
   return(rates_total);
}

//+------------------------------------------------------------------+
//| Get higher timeframe RSI value                                   |
//+------------------------------------------------------------------+
double GetHigherTimeframeRSI(int Timeframe, datetime CurrentTime)
{
   int HTF_Shift = iBarShift(NULL, Timeframe, CurrentTime, false);
   if(HTF_Shift < 0) HTF_Shift = 0;
   
   return iRSI(NULL, Timeframe, RSI_Period, RSI_Price, HTF_Shift);
}

//+------------------------------------------------------------------+
//| Get timeframe string                                             |
//+------------------------------------------------------------------+
string GetTimeframeString(int Timeframe)
{
   switch(Timeframe)
   {
      case PERIOD_M1:  return "M1";
      case PERIOD_M5:  return "M5";
      case PERIOD_M15: return "M15";
      case PERIOD_M30: return "M30";
      case PERIOD_H1:  return "H1";
      case PERIOD_H4:  return "H4";
      case PERIOD_D1:  return "D1";
      case PERIOD_W1:  return "W1";
      case PERIOD_MN1: return "MN1";
      default:         return "Unknown";
   }
}

//+------------------------------------------------------------------+
//| Detect RSI divergences                                           |
//+------------------------------------------------------------------+
void DetectDivergences(int RatesTotal, const datetime &Time[], 
                      const double &High[], const double &Low[])
{
   // Only check on recent bars
   int CurrentBar = RatesTotal - LookbackPeriod - 1;
   if(CurrentBar < LookbackPeriod * 2)
      return;
   
   // Update pivot points
   UpdatePivotPoints(CurrentBar, Time, High, Low);
   
   // Check for bullish divergences
   CheckBullishDivergence(CurrentBar, Time);
   
   // Check for bearish divergences
   CheckBearishDivergence(CurrentBar, Time);
}

//+------------------------------------------------------------------+
//| Update pivot points                                              |
//+------------------------------------------------------------------+
void UpdatePivotPoints(int Bar, const datetime &Time[], 
                      const double &High[], const double &Low[])
{
   // Convert array index to shift
   int Shift = Bars - Bar - 1;
   
   // Check for price high pivot
   if(IsPriceHighPivot(Shift, High))
   {
      PivotPoint Pivot;
      Pivot.time = Time[Bar];
      Pivot.price = High[Bar];
      Pivot.rsi_value = RSI_Current[Bar];
      Pivot.bar_index = Bar;
      Pivot.is_high = true;
      
      AddPivotToArray(PriceHighs, PriceHighsCount, Pivot, 10);
   }
   
   // Check for price low pivot
   if(IsPriceLowPivot(Shift, Low))
   {
      PivotPoint Pivot;
      Pivot.time = Time[Bar];
      Pivot.price = Low[Bar];
      Pivot.rsi_value = RSI_Current[Bar];
      Pivot.bar_index = Bar;
      Pivot.is_high = false;
      
      AddPivotToArray(PriceLows, PriceLowsCount, Pivot, 10);
   }
   
   // Check for RSI high pivot
   if(IsRSIHighPivot(Shift))
   {
      PivotPoint Pivot;
      Pivot.time = Time[Bar];
      Pivot.price = High[Bar];
      Pivot.rsi_value = RSI_Current[Bar];
      Pivot.bar_index = Bar;
      Pivot.is_high = true;
      
      AddPivotToArray(RSIHighs, RSIHighsCount, Pivot, 10);
   }
   
   // Check for RSI low pivot
   if(IsRSILowPivot(Shift))
   {
      PivotPoint Pivot;
      Pivot.time = Time[Bar];
      Pivot.price = Low[Bar];
      Pivot.rsi_value = RSI_Current[Bar];
      Pivot.bar_index = Bar;
      Pivot.is_high = false;
      
      AddPivotToArray(RSILows, RSILowsCount, Pivot, 10);
   }
}

//+------------------------------------------------------------------+
//| Check if bar is a price high pivot                               |
//+------------------------------------------------------------------+
bool IsPriceHighPivot(int Shift, const double &High[])
{
   if(Shift < LookbackPeriod || Shift > Bars - LookbackPeriod - 1)
      return false;
   
   double CenterValue = High[Bars - Shift - 1];
   
   // Check left and right sides
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(High[Bars - Shift - 1 - i] >= CenterValue || 
         High[Bars - Shift - 1 + i] >= CenterValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Check if bar is a price low pivot                                |
//+------------------------------------------------------------------+
bool IsPriceLowPivot(int Shift, const double &Low[])
{
   if(Shift < LookbackPeriod || Shift > Bars - LookbackPeriod - 1)
      return false;
   
   double CenterValue = Low[Bars - Shift - 1];
   
   // Check left and right sides
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(Low[Bars - Shift - 1 - i] <= CenterValue || 
         Low[Bars - Shift - 1 + i] <= CenterValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Check if bar is an RSI high pivot                                |
//+------------------------------------------------------------------+
bool IsRSIHighPivot(int Shift)
{
   if(Shift < LookbackPeriod || Shift > Bars - LookbackPeriod - 1)
      return false;
   
   double CenterValue = iRSI(NULL, 0, RSI_Period, RSI_Price, Shift);
   
   // Check left and right sides
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(iRSI(NULL, 0, RSI_Period, RSI_Price, Shift - i) >= CenterValue || 
         iRSI(NULL, 0, RSI_Period, RSI_Price, Shift + i) >= CenterValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Check if bar is an RSI low pivot                                 |
//+------------------------------------------------------------------+
bool IsRSILowPivot(int Shift)
{
   if(Shift < LookbackPeriod || Shift > Bars - LookbackPeriod - 1)
      return false;
   
   double CenterValue = iRSI(NULL, 0, RSI_Period, RSI_Price, Shift);
   
   // Check left and right sides
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(iRSI(NULL, 0, RSI_Period, RSI_Price, Shift - i) <= CenterValue || 
         iRSI(NULL, 0, RSI_Period, RSI_Price, Shift + i) <= CenterValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Add pivot to array                                               |
//+------------------------------------------------------------------+
void AddPivotToArray(PivotPoint &Array[], int &Count, PivotPoint &Pivot, int MaxSize)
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
//| Check for bullish divergence                                     |
//+------------------------------------------------------------------+
void CheckBullishDivergence(int CurrentBar, const datetime &Time[])
{
   if(PriceLowsCount < 2 || RSILowsCount < 2)
      return;
   
   PivotPoint CurrentPriceLow = PriceLows[0];
   PivotPoint CurrentRSILow = RSILows[0];
   
   // Look for previous pivots
   for(int i = 1; i < PriceLowsCount && i < RSILowsCount; i++)
   {
      PivotPoint PrevPriceLow = PriceLows[i];
      PivotPoint PrevRSILow = RSILows[i];
      
      // Check time difference
      int BarsDiff = CurrentPriceLow.bar_index - PrevPriceLow.bar_index;
      if(BarsDiff <= 0 || BarsDiff > MaxDivBars)
         continue;
      
      // Check for regular bullish divergence
      if(CurrentPriceLow.price < PrevPriceLow.price && 
         CurrentRSILow.rsi_value > PrevRSILow.rsi_value)
      {
         double DivStrength = CalculateDivergenceStrength(
            CurrentPriceLow.price, PrevPriceLow.price,
            CurrentRSILow.rsi_value, PrevRSILow.rsi_value);
         
         if(DivStrength >= MinDivStrength)
         {
            // Draw divergence line
            DrawDivergenceLine(PrevPriceLow.time, CurrentPriceLow.time, 
                             PrevRSILow.rsi_value, CurrentRSILow.rsi_value, 
                             BullDivColor, "Bull_Div_" + IntegerToString(CurrentBar));
            
            // Send alert
            if(ShowAlerts && Time[CurrentBar] != LastAlertTime)
            {
               Alert(Symbol(), " - Bullish RSI Divergence detected! Strength: ", 
                     DoubleToStr(DivStrength, 2));
               LastAlertTime = Time[CurrentBar];
            }
            
            return;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Check for bearish divergence                                     |
//+------------------------------------------------------------------+
void CheckBearishDivergence(int CurrentBar, const datetime &Time[])
{
   if(PriceHighsCount < 2 || RSIHighsCount < 2)
      return;
   
   PivotPoint CurrentPriceHigh = PriceHighs[0];
   PivotPoint CurrentRSIHigh = RSIHighs[0];
   
   // Look for previous pivots
   for(int i = 1; i < PriceHighsCount && i < RSIHighsCount; i++)
   {
      PivotPoint PrevPriceHigh = PriceHighs[i];
      PivotPoint PrevRSIHigh = RSIHighs[i];
      
      // Check time difference
      int BarsDiff = CurrentPriceHigh.bar_index - PrevPriceHigh.bar_index;
      if(BarsDiff <= 0 || BarsDiff > MaxDivBars)
         continue;
      
      // Check for regular bearish divergence
      if(CurrentPriceHigh.price > PrevPriceHigh.price && 
         CurrentRSIHigh.rsi_value < PrevRSIHigh.rsi_value)
      {
         double DivStrength = CalculateDivergenceStrength(
            CurrentPriceHigh.price, PrevPriceHigh.price,
            CurrentRSIHigh.rsi_value, PrevRSIHigh.rsi_value);
         
         if(DivStrength >= MinDivStrength)
         {
            // Draw divergence line
            DrawDivergenceLine(PrevPriceHigh.time, CurrentPriceHigh.time, 
                             PrevRSIHigh.rsi_value, CurrentRSIHigh.rsi_value, 
                             BearDivColor, "Bear_Div_" + IntegerToString(CurrentBar));
            
            // Send alert
            if(ShowAlerts && Time[CurrentBar] != LastAlertTime)
            {
               Alert(Symbol(), " - Bearish RSI Divergence detected! Strength: ", 
                     DoubleToStr(DivStrength, 2));
               LastAlertTime = Time[CurrentBar];
            }
            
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
   
   return PriceDiff + RSIDiff * 0.5;
}

//+------------------------------------------------------------------+
//| Draw divergence line on indicator                                |
//+------------------------------------------------------------------+
void DrawDivergenceLine(datetime Time1, datetime Time2, 
                       double RSI1, double RSI2, 
                       color LineColor, string LineName)
{
   ObjectDelete(LineName);
   ObjectCreate(LineName, OBJ_TREND, WindowFind(IndicatorShortName()), Time1, RSI1, Time2, RSI2);
   ObjectSet(LineName, OBJPROP_COLOR, LineColor);
   ObjectSet(LineName, OBJPROP_STYLE, STYLE_SOLID);
   ObjectSet(LineName, OBJPROP_WIDTH, 2);
   ObjectSet(LineName, OBJPROP_RAY, false);
}

//+------------------------------------------------------------------+
//| Color background based on RSI conditions                         |
//+------------------------------------------------------------------+
void ColorBackground(int RatesTotal, const datetime &Time[])
{
   // Only process recent bars to avoid performance issues
   int StartBar = MathMax(0, RatesTotal - 100);
   
   for(int i = StartBar; i < RatesTotal; i++)
   {
      // Check multi-timeframe RSI alignment
      bool AllOverbought = (RSI_Current[i] > OverboughtLevel && 
                           RSI_HTF1[i] > OverboughtLevel && 
                           RSI_HTF2[i] > OverboughtLevel);
      
      bool AllOversold = (RSI_Current[i] < OversoldLevel && 
                         RSI_HTF1[i] < OversoldLevel && 
                         RSI_HTF2[i] < OversoldLevel);
      
      string ObjName = "RSI_BG_" + IntegerToString(i);
      ObjectDelete(ObjName);
      
      if(AllOverbought)
      {
         ObjectCreate(ObjName, OBJ_RECTANGLE, WindowFind(IndicatorShortName()), 
                     Time[i], 0, Time[i], 100);
         ObjectSet(ObjName, OBJPROP_COLOR, Red);
         ObjectSet(ObjName, OBJPROP_FILL, true);
         ObjectSet(ObjName, OBJPROP_BACK, true);
      }
      else if(AllOversold)
      {
         ObjectCreate(ObjName, OBJ_RECTANGLE, WindowFind(IndicatorShortName()), 
                     Time[i], 0, Time[i], 100);
         ObjectSet(ObjName, OBJPROP_COLOR, Green);
         ObjectSet(ObjName, OBJPROP_FILL, true);
         ObjectSet(ObjName, OBJPROP_BACK, true);
      }
   }
}

//+------------------------------------------------------------------+
//| Remove all divergence lines                                      |
//+------------------------------------------------------------------+
void RemoveAllDivergenceLines()
{
   for(int i = ObjectsTotal() - 1; i >= 0; i--)
   {
      string Name = ObjectName(i);
      if(StringFind(Name, "Bull_Div_") >= 0 || 
         StringFind(Name, "Bear_Div_") >= 0 ||
         StringFind(Name, "RSI_BG_") >= 0)
         ObjectDelete(Name);
   }
}

//+------------------------------------------------------------------+
//| Multi-Timeframe RSI Indicator Features for MT4:                 |
//| 1. Displays RSI from 3 different timeframes                     |
//| 2. Automatic divergence detection and visualization             |
//| 3. Multi-timeframe RSI alignment background coloring           |
//| 4. Configurable overbought/oversold levels                     |
//| 5. Alert system for divergence signals                         |
//| 6. Divergence strength calculation                              |
//| 7. Visual divergence lines drawn on indicator                  |
//| 8. Comprehensive parameter customization                       |
//| 9. Compatible with MetaTrader 4 and IFX Terminal               |
//+------------------------------------------------------------------+