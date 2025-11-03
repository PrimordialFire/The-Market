//+------------------------------------------------------------------+
//|                                        Multi_Timeframe_RSI.mq5 |
//|                                    Copyright 2023, Chapel Trading|
//|                                          https://chapel-trading   |
//+------------------------------------------------------------------+
#property copyright \"Copyright 2023, Chapel Trading\"
#property link      \"https://chapel-trading\"
#property version   \"1.00\"
#property description \"Multi-Timeframe RSI Indicator with Divergence Detection\"

#property indicator_separate_window
#property indicator_buffers 6
#property indicator_plots   3

//--- Plot RSI lines
#property indicator_label1  \"RSI Current TF\"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrDodgerBlue
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2

#property indicator_label2  \"RSI Higher TF1\"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrOrange
#property indicator_style2  STYLE_SOLID
#property indicator_width2  1

#property indicator_label3  \"RSI Higher TF2\"
#property indicator_type3   DRAW_LINE
#property indicator_color3  clrLimeGreen
#property indicator_style3  STYLE_DASH
#property indicator_width3  1

//--- Indicator levels
#property indicator_level1 70
#property indicator_level2 50
#property indicator_level3 30
#property indicator_levelcolor clrGray
#property indicator_levelstyle STYLE_DOT

//+------------------------------------------------------------------+
//| Input parameters                                                 |
//+------------------------------------------------------------------+
input group \"=== RSI Settings ===\"
input int                  RSI_Period         = 14;           // RSI Period
input ENUM_APPLIED_PRICE   RSI_Price          = PRICE_CLOSE;  // Applied Price

input group \"=== Multi-Timeframe Settings ===\"
input ENUM_TIMEFRAMES      HigherTF1          = PERIOD_H1;    // Higher Timeframe 1
input ENUM_TIMEFRAMES      HigherTF2          = PERIOD_H4;    // Higher Timeframe 2

input group \"=== Overbought/Oversold Levels ===\"
input double               OverboughtLevel    = 70.0;         // Overbought Level
input double               OversoldLevel      = 30.0;         // Oversold Level

input group \"=== Divergence Detection ===\"
input bool                 ShowDivergences    = true;         // Show Divergences
input int                  LookbackPeriod     = 5;            // Pivot Lookback Period
input int                  MaxDivBars         = 50;           // Max Bars for Divergence
input double               MinDivStrength     = 2.0;          // Min Divergence Strength

input group \"=== Visual Settings ===\"
input bool                 ShowLevels         = true;         // Show OB/OS Levels
input bool                 ColorBars          = true;         // Color Background
input bool                 ShowAlerts         = true;         // Show Alerts
input color                BullDivColor       = clrLime;      // Bullish Divergence Color
input color                BearDivColor       = clrRed;       // Bearish Divergence Color

//+------------------------------------------------------------------+
//| Indicator buffers                                                |
//+------------------------------------------------------------------+
double RSI_Current[];      // Current timeframe RSI
double RSI_HTF1[];         // Higher timeframe 1 RSI
double RSI_HTF2[];         // Higher timeframe 2 RSI
double RSI_Temp1[];        // Temporary buffer 1
double RSI_Temp2[];        // Temporary buffer 2  
double RSI_Temp3[];        // Temporary buffer 3

//+------------------------------------------------------------------+
//| Custom indicator handles                                         |
//+------------------------------------------------------------------+
int rsi_handle_current;
int rsi_handle_htf1;
int rsi_handle_htf2;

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

PivotPoint price_highs[];
PivotPoint price_lows[];
PivotPoint rsi_highs[];
PivotPoint rsi_lows[];

datetime lastAlertTime = 0;

//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
{
   //--- Set indicator buffers
   SetIndexBuffer(0, RSI_Current, INDICATOR_DATA);
   SetIndexBuffer(1, RSI_HTF1, INDICATOR_DATA);
   SetIndexBuffer(2, RSI_HTF2, INDICATOR_DATA);
   SetIndexBuffer(3, RSI_Temp1, INDICATOR_CALCULATIONS);
   SetIndexBuffer(4, RSI_Temp2, INDICATOR_CALCULATIONS);
   SetIndexBuffer(5, RSI_Temp3, INDICATOR_CALCULATIONS);
   
   //--- Set plot properties
   PlotIndexSetString(0, PLOT_LABEL, \"RSI (\" + IntegerToString(RSI_Period) + \") - Current TF\");
   PlotIndexSetString(1, PLOT_LABEL, \"RSI (\" + IntegerToString(RSI_Period) + \") - \" + EnumToString(HigherTF1));
   PlotIndexSetString(2, PLOT_LABEL, \"RSI (\" + IntegerToString(RSI_Period) + \") - \" + EnumToString(HigherTF2));
   
   //--- Initialize indicator handles
   rsi_handle_current = iRSI(_Symbol, PERIOD_CURRENT, RSI_Period, RSI_Price);
   rsi_handle_htf1 = iRSI(_Symbol, HigherTF1, RSI_Period, RSI_Price);
   rsi_handle_htf2 = iRSI(_Symbol, HigherTF2, RSI_Period, RSI_Price);
   
   //--- Check handles
   if(rsi_handle_current == INVALID_HANDLE || 
      rsi_handle_htf1 == INVALID_HANDLE || 
      rsi_handle_htf2 == INVALID_HANDLE)
   {
      Print(\"Error creating RSI indicators\");
      return(INIT_FAILED);
   }
   
   //--- Set indicator name
   IndicatorSetString(INDICATOR_SHORTNAME, \"Multi-TF RSI(\" + IntegerToString(RSI_Period) + \")\");
   
   //--- Set indicator digits
   IndicatorSetInteger(INDICATOR_DIGITS, 2);
   
   //--- Initialize pivot arrays
   ArrayResize(price_highs, 10);
   ArrayResize(price_lows, 10);
   ArrayResize(rsi_highs, 10);
   ArrayResize(rsi_lows, 10);
   
   //--- Set levels if enabled
   if(ShowLevels)
   {
      IndicatorSetDouble(INDICATOR_LEVELVALUE, 0, OverboughtLevel);
      IndicatorSetDouble(INDICATOR_LEVELVALUE, 1, 50.0);
      IndicatorSetDouble(INDICATOR_LEVELVALUE, 2, OversoldLevel);
   }
   
   Print(\"Multi-Timeframe RSI indicator initialized successfully\");
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Custom indicator deinitialization function                       |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   //--- Release indicator handles
   if(rsi_handle_current != INVALID_HANDLE)
      IndicatorRelease(rsi_handle_current);
   if(rsi_handle_htf1 != INVALID_HANDLE)
      IndicatorRelease(rsi_handle_htf1);
   if(rsi_handle_htf2 != INVALID_HANDLE)
      IndicatorRelease(rsi_handle_htf2);
   
   Print(\"Multi-Timeframe RSI indicator deinitialized\");
}

//+------------------------------------------------------------------+
//| Custom indicator iteration function                              |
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
   //--- Check if we have enough data
   if(rates_total < RSI_Period + 1)
      return(0);
   
   //--- Calculate start position
   int start = prev_calculated;
   if(start == 0)
      start = RSI_Period;
   
   //--- Get RSI values for current timeframe
   if(CopyBuffer(rsi_handle_current, 0, 0, rates_total, RSI_Current) <= 0)
   {
      Print(\"Error copying current TF RSI buffer\");
      return(0);
   }
   
   //--- Get RSI values for higher timeframes
   GetHigherTimeframeRSI(rates_total, time);
   
   //--- Detect divergences if enabled
   if(ShowDivergences && rates_total > prev_calculated + 1)
   {
      DetectDivergences(rates_total, time, high, low, close);
   }
   
   //--- Color background based on RSI conditions
   if(ColorBars)
   {
      ColorBackground(rates_total, time);
   }
   
   //--- Return number of calculated bars
   return(rates_total);
}

//+------------------------------------------------------------------+
//| Get higher timeframe RSI values                                  |
//+------------------------------------------------------------------+
void GetHigherTimeframeRSI(int rates_total, const datetime &time[])
{
   //--- Arrays for higher timeframe data
   double htf1_rsi[];
   double htf2_rsi[];
   datetime htf1_time[];
   datetime htf2_time[];
   
   //--- Get HTF1 data
   int htf1_bars = CopyBuffer(rsi_handle_htf1, 0, 0, rates_total, htf1_rsi);
   CopyTime(_Symbol, HigherTF1, 0, rates_total, htf1_time);
   
   //--- Get HTF2 data  
   int htf2_bars = CopyBuffer(rsi_handle_htf2, 0, 0, rates_total, htf2_rsi);
   CopyTime(_Symbol, HigherTF2, 0, rates_total, htf2_time);
   
   //--- Fill HTF buffers by matching timestamps
   for(int i = 0; i < rates_total; i++)
   {
      //--- Find corresponding HTF1 bar
      RSI_HTF1[i] = EMPTY_VALUE;
      for(int j = htf1_bars - 1; j >= 0; j--)
      {
         if(htf1_time[j] <= time[i])
         {
            RSI_HTF1[i] = htf1_rsi[j];
            break;
         }
      }
      
      //--- Find corresponding HTF2 bar
      RSI_HTF2[i] = EMPTY_VALUE;
      for(int j = htf2_bars - 1; j >= 0; j--)
      {
         if(htf2_time[j] <= time[i])
         {
            RSI_HTF2[i] = htf2_rsi[j];
            break;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Detect RSI divergences                                           |
//+------------------------------------------------------------------+
void DetectDivergences(int rates_total, const datetime &time[], 
                      const double &high[], const double &low[], 
                      const double &close[])
{
   //--- Only check on completed bars
   int current_bar = rates_total - 2;
   if(current_bar < LookbackPeriod * 2)
      return;
   
   //--- Update pivot points
   UpdatePivotPoints(current_bar, time, high, low, RSI_Current);
   
   //--- Check for bullish divergences
   CheckBullishDivergence(current_bar, time);
   
   //--- Check for bearish divergences  
   CheckBearishDivergence(current_bar, time);
}

//+------------------------------------------------------------------+
//| Update pivot points                                              |
//+------------------------------------------------------------------+
void UpdatePivotPoints(int bar, const datetime &time[], 
                      const double &high[], const double &low[], 
                      const double &rsi[])
{
   //--- Check for price high pivot
   if(IsPriceHighPivot(bar, high))
   {
      PivotPoint pivot;
      pivot.time = time[bar];
      pivot.price = high[bar];
      pivot.rsi_value = rsi[bar];
      pivot.bar_index = bar;
      pivot.is_high = true;
      
      AddPivotToArray(price_highs, pivot);
   }
   
   //--- Check for price low pivot
   if(IsPriceLowPivot(bar, low))
   {
      PivotPoint pivot;
      pivot.time = time[bar];
      pivot.price = low[bar];
      pivot.rsi_value = rsi[bar];
      pivot.bar_index = bar;
      pivot.is_high = false;
      
      AddPivotToArray(price_lows, pivot);
   }
   
   //--- Check for RSI high pivot
   if(IsRSIHighPivot(bar, rsi))
   {
      PivotPoint pivot;
      pivot.time = time[bar];
      pivot.price = high[bar];
      pivot.rsi_value = rsi[bar];
      pivot.bar_index = bar;
      pivot.is_high = true;
      
      AddPivotToArray(rsi_highs, pivot);
   }
   
   //--- Check for RSI low pivot
   if(IsRSILowPivot(bar, rsi))
   {
      PivotPoint pivot;
      pivot.time = time[bar];
      pivot.price = low[bar];
      pivot.rsi_value = rsi[bar];
      pivot.bar_index = bar;
      pivot.is_high = false;
      
      AddPivotToArray(rsi_lows, pivot);
   }
}

//+------------------------------------------------------------------+
//| Check if bar is a price high pivot                               |
//+------------------------------------------------------------------+
bool IsPriceHighPivot(int bar, const double &high[])
{
   if(bar < LookbackPeriod || bar > ArraySize(high) - LookbackPeriod - 1)
      return false;
   
   double centerValue = high[bar];
   
   //--- Check left and right sides
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(high[bar - i] >= centerValue || high[bar + i] >= centerValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Check if bar is a price low pivot                                |
//+------------------------------------------------------------------+
bool IsPriceLowPivot(int bar, const double &low[])
{
   if(bar < LookbackPeriod || bar > ArraySize(low) - LookbackPeriod - 1)
      return false;
   
   double centerValue = low[bar];
   
   //--- Check left and right sides
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(low[bar - i] <= centerValue || low[bar + i] <= centerValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Check if bar is an RSI high pivot                                |
//+------------------------------------------------------------------+
bool IsRSIHighPivot(int bar, const double &rsi[])
{
   if(bar < LookbackPeriod || bar > ArraySize(rsi) - LookbackPeriod - 1)
      return false;
   
   double centerValue = rsi[bar];
   
   //--- Check left and right sides
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(rsi[bar - i] >= centerValue || rsi[bar + i] >= centerValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Check if bar is an RSI low pivot                                 |
//+------------------------------------------------------------------+
bool IsRSILowPivot(int bar, const double &rsi[])
{
   if(bar < LookbackPeriod || bar > ArraySize(rsi) - LookbackPeriod - 1)
      return false;
   
   double centerValue = rsi[bar];
   
   //--- Check left and right sides
   for(int i = 1; i <= LookbackPeriod; i++)
   {
      if(rsi[bar - i] <= centerValue || rsi[bar + i] <= centerValue)
         return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Add pivot to array                                               |
//+------------------------------------------------------------------+
void AddPivotToArray(PivotPoint &array[], PivotPoint &pivot)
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
//| Check for bullish divergence                                     |
//+------------------------------------------------------------------+
void CheckBullishDivergence(int current_bar, const datetime &time[])
{
   if(ArraySize(price_lows) < 2 || ArraySize(rsi_lows) < 2)
      return;
   
   PivotPoint currentPriceLow = price_lows[0];
   PivotPoint currentRSILow = rsi_lows[0];
   
   //--- Look for previous pivots
   for(int i = 1; i < ArraySize(price_lows) && i < ArraySize(rsi_lows); i++)
   {
      PivotPoint prevPriceLow = price_lows[i];
      PivotPoint prevRSILow = rsi_lows[i];
      
      //--- Check time difference
      int barsDiff = currentPriceLow.bar_index - prevPriceLow.bar_index;
      if(barsDiff <= 0 || barsDiff > MaxDivBars)
         continue;
      
      //--- Check for regular bullish divergence
      if(currentPriceLow.price < prevPriceLow.price && 
         currentRSILow.rsi_value > prevRSILow.rsi_value)
      {
         double divStrength = CalculateDivergenceStrength(
            currentPriceLow.price, prevPriceLow.price,
            currentRSILow.rsi_value, prevRSILow.rsi_value);
         
         if(divStrength >= MinDivStrength)
         {
            //--- Draw divergence line
            DrawDivergenceLine(prevPriceLow.time, currentPriceLow.time, 
                             prevRSILow.rsi_value, currentRSILow.rsi_value, 
                             BullDivColor, \"Bull_Div_\" + IntegerToString(current_bar));
            
            //--- Send alert
            if(ShowAlerts && time[current_bar] != lastAlertTime)
            {
               Alert(_Symbol, \" - Bullish RSI Divergence detected! Strength: \", 
                     DoubleToString(divStrength, 2));
               lastAlertTime = time[current_bar];
            }
            
            return;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Check for bearish divergence                                     |
//+------------------------------------------------------------------+
void CheckBearishDivergence(int current_bar, const datetime &time[])
{
   if(ArraySize(price_highs) < 2 || ArraySize(rsi_highs) < 2)
      return;
   
   PivotPoint currentPriceHigh = price_highs[0];
   PivotPoint currentRSIHigh = rsi_highs[0];
   
   //--- Look for previous pivots
   for(int i = 1; i < ArraySize(price_highs) && i < ArraySize(rsi_highs); i++)
   {
      PivotPoint prevPriceHigh = price_highs[i];
      PivotPoint prevRSIHigh = rsi_highs[i];
      
      //--- Check time difference
      int barsDiff = currentPriceHigh.bar_index - prevPriceHigh.bar_index;
      if(barsDiff <= 0 || barsDiff > MaxDivBars)
         continue;
      
      //--- Check for regular bearish divergence
      if(currentPriceHigh.price > prevPriceHigh.price && 
         currentRSIHigh.rsi_value < prevRSIHigh.rsi_value)
      {
         double divStrength = CalculateDivergenceStrength(
            currentPriceHigh.price, prevPriceHigh.price,
            currentRSIHigh.rsi_value, prevRSIHigh.rsi_value);
         
         if(divStrength >= MinDivStrength)
         {
            //--- Draw divergence line
            DrawDivergenceLine(prevPriceHigh.time, currentPriceHigh.time, 
                             prevRSIHigh.rsi_value, currentRSIHigh.rsi_value, 
                             BearDivColor, \"Bear_Div_\" + IntegerToString(current_bar));
            
            //--- Send alert
            if(ShowAlerts && time[current_bar] != lastAlertTime)
            {
               Alert(_Symbol, \" - Bearish RSI Divergence detected! Strength: \", 
                     DoubleToString(divStrength, 2));
               lastAlertTime = time[current_bar];
            }
            
            return;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Calculate divergence strength                                    |
//+------------------------------------------------------------------+
double CalculateDivergenceStrength(double currentPrice, double prevPrice, 
                                  double currentRSI, double prevRSI)
{
   double priceDiff = MathAbs((currentPrice - prevPrice) / prevPrice * 100);
   double rsiDiff = MathAbs(currentRSI - prevRSI);
   
   return priceDiff + rsiDiff * 0.5;
}

//+------------------------------------------------------------------+
//| Draw divergence line on indicator                                |
//+------------------------------------------------------------------+
void DrawDivergenceLine(datetime time1, datetime time2, 
                       double rsi1, double rsi2, 
                       color lineColor, string lineName)
{
   //--- Delete existing line with same name
   ObjectDelete(0, lineName);
   
   //--- Create trend line
   ObjectCreate(0, lineName, OBJ_TREND, ChartWindowFind(), time1, rsi1, time2, rsi2);
   ObjectSetInteger(0, lineName, OBJPROP_COLOR, lineColor);
   ObjectSetInteger(0, lineName, OBJPROP_STYLE, STYLE_SOLID);
   ObjectSetInteger(0, lineName, OBJPROP_WIDTH, 2);
   ObjectSetInteger(0, lineName, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, lineName, OBJPROP_SELECTABLE, false);
   
   //--- Refresh chart
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| Color background based on RSI conditions                         |
//+------------------------------------------------------------------+
void ColorBackground(int rates_total, const datetime &time[])
{
   for(int i = rates_total - 100; i < rates_total; i++)
   {
      if(i < 0) continue;
      
      //--- Check multi-timeframe RSI alignment
      bool allOverbought = (RSI_Current[i] > OverboughtLevel && 
                           RSI_HTF1[i] > OverboughtLevel && 
                           RSI_HTF2[i] > OverboughtLevel);
      
      bool allOversold = (RSI_Current[i] < OversoldLevel && 
                         RSI_HTF1[i] < OversoldLevel && 
                         RSI_HTF2[i] < OversoldLevel);
      
      string objName = \"RSI_BG_\" + IntegerToString(i);
      ObjectDelete(0, objName);
      
      if(allOverbought)
      {
         ObjectCreate(0, objName, OBJ_RECTANGLE, ChartWindowFind(), 
                     time[i], 0, time[i] + PeriodSeconds(), 100);
         ObjectSetInteger(0, objName, OBJPROP_COLOR, clrRed);
         ObjectSetInteger(0, objName, OBJPROP_FILL, true);
         ObjectSetInteger(0, objName, OBJPROP_BACK, true);
         ObjectSetInteger(0, objName, OBJPROP_SELECTABLE, false);
      }
      else if(allOversold)
      {
         ObjectCreate(0, objName, OBJ_RECTANGLE, ChartWindowFind(), 
                     time[i], 0, time[i] + PeriodSeconds(), 100);
         ObjectSetInteger(0, objName, OBJPROP_COLOR, clrGreen);
         ObjectSetInteger(0, objName, OBJPROP_FILL, true);
         ObjectSetInteger(0, objName, OBJPROP_BACK, true);
         ObjectSetInteger(0, objName, OBJPROP_SELECTABLE, false);
      }
   }
}

//+------------------------------------------------------------------+
//| Multi-Timeframe RSI Indicator Features:                         |
//| 1. Displays RSI from 3 different timeframes                     |
//| 2. Automatic divergence detection and visualization             |
//| 3. Multi-timeframe RSI alignment background coloring           |
//| 4. Configurable overbought/oversold levels                     |
//| 5. Alert system for divergence signals                         |
//| 6. Divergence strength calculation                              |
//| 7. Visual divergence lines drawn on indicator                  |
//| 8. Comprehensive parameter customization                       |
//+------------------------------------------------------------------+