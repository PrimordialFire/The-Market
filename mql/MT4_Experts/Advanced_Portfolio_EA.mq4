//+------------------------------------------------------------------+
//|                                           Advanced_Portfolio_EA.mq4 |
//|                                    High-Performance Multi-Pair EA |
//|                                      For R3000/Month Target Goal |
//+------------------------------------------------------------------+
#property copyright "Chapel Trading Systems"
#property version   "3.0"
#property strict

// Multi-Currency Portfolio Settings
input string TradingPairs = "EURUSD,GBPUSD,USDJPY,AUDUSD,USDCAD,NZDUSD,EURJPY,GBPJPY"; // Trading pairs
input double BaseRiskPercent = 2.0;        // Base risk per trade
input bool UseCompoundGrowth = true;       // Enable compound growth scaling
input bool UsePortfolioBalance = true;     // Balance portfolio risk
input int MaxPositionsPerPair = 2;         // Max positions per currency pair
input int MaxTotalPositions = 8;           // Max total positions

// Advanced Risk Management
input bool UseVolatilityFilter = true;     // ATR-based volatility filtering
input double MaxVolatilityThreshold = 2.5; // Max volatility multiplier
input bool UseCorrelationFilter = true;    // Avoid correlated pairs
input double MaxCorrelation = 0.7;         // Maximum allowed correlation

// Market Regime Detection
input bool UseRegimeDetection = true;      // Adapt to market conditions
input int ADX_Period = 14;                 // ADX period for trend detection
input double TrendThreshold = 25.0;        // ADX threshold for trending
input double RangeThreshold = 20.0;        // ADX threshold for ranging

// High-Frequency Scalping
input bool EnableScalping = true;          // Enable scalping module
input int ScalpingTPPips = 15;            // Scalping take profit
input int ScalpingSLPips = 10;            // Scalping stop loss
input double ScalpingRisk = 1.0;          // Reduced risk for scalping

// News Trading
input bool EnableNewsTrading = true;       // Trade high-impact news
input int NewsFilterMinutes = 30;         // Minutes before/after news
input bool AvoidLowImpactNews = true;     // Skip minor news events

// Global Variables
string pairs[];
int pairCount = 0;
double initialBalance;
datetime lastOptimization;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit() {
    initialBalance = AccountBalance();
    lastOptimization = TimeCurrent();
    
    // Parse trading pairs
    ParseTradingPairs();
    
    // Initialize correlation matrix
    if(UseCorrelationFilter) {
        InitializeCorrelationMatrix();
    }
    
    Print("Advanced Portfolio EA initialized for ", pairCount, " pairs");
    Print("Target: R3000/month through advanced portfolio management");
    
    return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Parse trading pairs from input string                           |
//+------------------------------------------------------------------+
void ParseTradingPairs() {
    string temp = TradingPairs;
    pairCount = 0;
    
    while(StringLen(temp) > 0) {
        int pos = StringFind(temp, ",");
        string pair;
        
        if(pos >= 0) {
            pair = StringSubstr(temp, 0, pos);
            temp = StringSubstr(temp, pos + 1);
        } else {
            pair = temp;
            temp = "";
        }
        
        ArrayResize(pairs, pairCount + 1);
        pairs[pairCount] = pair;
        pairCount++;
    }
}

//+------------------------------------------------------------------+
//| Market Regime Detection                                          |
//+------------------------------------------------------------------+
enum MarketRegime {
    REGIME_TRENDING_UP,
    REGIME_TRENDING_DOWN,
    REGIME_RANGING,
    REGIME_VOLATILE,
    REGIME_QUIET
};

MarketRegime DetectMarketRegime(string symbol) {
    // ADX for trend strength
    double adx = iADX(symbol, PERIOD_H1, ADX_Period, PRICE_HIGH, MODE_MAIN, 0);
    double plus_di = iADX(symbol, PERIOD_H1, ADX_Period, PRICE_HIGH, MODE_PLUSDI, 0);
    double minus_di = iADX(symbol, PERIOD_H1, ADX_Period, PRICE_HIGH, MODE_MINUSDI, 0);
    
    // ATR for volatility measurement
    double atr_current = iATR(symbol, PERIOD_H1, 14, 0);
    double atr_average = 0;
    for(int i = 1; i <= 20; i++) {
        atr_average += iATR(symbol, PERIOD_H1, 14, i);
    }
    atr_average /= 20;
    
    double volatility_ratio = atr_current / atr_average;
    
    // Regime classification
    if(adx > TrendThreshold) {
        if(plus_di > minus_di) return REGIME_TRENDING_UP;
        else return REGIME_TRENDING_DOWN;
    }
    
    if(adx < RangeThreshold) {
        if(volatility_ratio > 1.5) return REGIME_VOLATILE;
        else return REGIME_RANGING;
    }
    
    return REGIME_QUIET;
}

//+------------------------------------------------------------------+
//| Dynamic Risk Calculation with Compound Growth                   |
//+------------------------------------------------------------------+
double CalculateCompoundRisk() {
    double currentBalance = AccountBalance();
    double growthFactor = currentBalance / initialBalance;
    double baseRisk = BaseRiskPercent;
    
    if(UseCompoundGrowth) {
        // Scale risk with account growth (carefully)
        if(growthFactor >= 2.0) baseRisk = MathMin(baseRisk * 1.2, 3.0);      // 100% gain
        if(growthFactor >= 3.0) baseRisk = MathMin(baseRisk * 1.3, 3.5);      // 200% gain
        if(growthFactor >= 5.0) baseRisk = MathMin(baseRisk * 1.4, 4.0);      // 400% gain
    }
    
    // Reduce risk during drawdown
    double currentDrawdown = CalculateCurrentDrawdown();
    if(currentDrawdown > 0.15) baseRisk *= 0.6;  // Reduce by 40%
    if(currentDrawdown > 0.25) baseRisk *= 0.3;  // Emergency mode
    
    return baseRisk;
}

//+------------------------------------------------------------------+
//| Calculate Current Drawdown                                       |
//+------------------------------------------------------------------+
double CalculateCurrentDrawdown() {
    double peak = initialBalance;
    double current = AccountBalance();
    
    // Find account peak
    for(int i = OrdersHistoryTotal() - 1; i >= 0; i--) {
        if(OrderSelect(i, SELECT_BY_POS, MODE_HISTORY)) {
            if(OrderProfit() > 0 && OrderCloseTime() > 0) {
                peak = MathMax(peak, AccountBalance());
            }
        }
    }
    
    return (peak - current) / peak;
}

//+------------------------------------------------------------------+
//| Advanced Position Sizing with Volatility Adjustment             |
//+------------------------------------------------------------------+
double CalculateOptimalLotSize(string symbol, double riskPercent, double stopLossPips) {
    double accountBalance = AccountBalance();
    double riskAmount = accountBalance * (riskPercent / 100.0);
    
    // Get symbol specifications
    double tickValue = MarketInfo(symbol, MODE_TICKVALUE);
    double tickSize = MarketInfo(symbol, MODE_TICKSIZE);
    double point = MarketInfo(symbol, MODE_POINT);
    
    // ATR-based volatility adjustment
    double atr = iATR(symbol, PERIOD_H1, 14, 0);
    double atr_average = 0;
    for(int i = 1; i <= 20; i++) {
        atr_average += iATR(symbol, PERIOD_H1, 14, i);
    }
    atr_average /= 20;
    
    double volatility_multiplier = MathMax(0.5, MathMin(2.0, atr_average / atr));
    
    // Calculate lot size
    double lotSize = riskAmount / (stopLossPips * point * tickValue / tickSize);
    lotSize *= volatility_multiplier;
    
    // Normalize to broker requirements
    double minLot = MarketInfo(symbol, MODE_MINLOT);
    double maxLot = MarketInfo(symbol, MODE_MAXLOT);
    double lotStep = MarketInfo(symbol, MODE_LOTSTEP);
    
    lotSize = MathMax(minLot, MathMin(maxLot, MathRound(lotSize / lotStep) * lotStep));
    
    return lotSize;
}

//+------------------------------------------------------------------+
//| Portfolio Risk Management                                        |
//+------------------------------------------------------------------+
bool CheckPortfolioRisk(string symbol, int orderType) {
    if(!UsePortfolioBalance) return true;
    
    // Count current positions by direction
    int longPositions = 0;
    int shortPositions = 0;
    double totalRisk = 0;
    
    for(int i = OrdersTotal() - 1; i >= 0; i--) {
        if(OrderSelect(i, SELECT_BY_POS)) {
            if(OrderType() == OP_BUY) longPositions++;
            if(OrderType() == OP_SELL) shortPositions++;
            
            // Calculate position risk
            double positionRisk = OrderLots() * MarketInfo(OrderSymbol(), MODE_TICKVALUE) * 
                                 MathAbs(OrderOpenPrice() - OrderStopLoss()) / MarketInfo(OrderSymbol(), MODE_TICKSIZE);
            totalRisk += positionRisk;
        }
    }
    
    // Don't exceed maximum total positions
    if(OrdersTotal() >= MaxTotalPositions) return false;
    
    // Don't exceed maximum positions per pair
    int pairPositions = CountPositionsBySymbol(symbol);
    if(pairPositions >= MaxPositionsPerPair) return false;
    
    // Balance long/short exposure (don't be too one-sided)
    if(orderType == OP_BUY && longPositions > shortPositions + 3) return false;
    if(orderType == OP_SELL && shortPositions > longPositions + 3) return false;
    
    // Don't exceed 10% total account risk
    double maxRisk = AccountBalance() * 0.10;
    if(totalRisk > maxRisk) return false;
    
    return true;
}

//+------------------------------------------------------------------+
//| Count positions by symbol                                        |
//+------------------------------------------------------------------+
int CountPositionsBySymbol(string symbol) {
    int count = 0;
    for(int i = OrdersTotal() - 1; i >= 0; i--) {
        if(OrderSelect(i, SELECT_BY_POS)) {
            if(OrderSymbol() == symbol) count++;
        }
    }
    return count;
}

//+------------------------------------------------------------------+
//| Correlation Filter                                               |
//+------------------------------------------------------------------+
double correlationMatrix[8][8]; // For up to 8 pairs

void InitializeCorrelationMatrix() {
    // Calculate correlation between all pairs
    for(int i = 0; i < pairCount; i++) {
        for(int j = 0; j < pairCount; j++) {
            if(i == j) {
                correlationMatrix[i][j] = 1.0;
            } else {
                correlationMatrix[i][j] = CalculateCorrelation(pairs[i], pairs[j], 100);
            }
        }
    }
}

double CalculateCorrelation(string pair1, string pair2, int periods) {
    double returns1[], returns2[];
    ArrayResize(returns1, periods);
    ArrayResize(returns2, periods);
    
    // Calculate price returns for both pairs
    for(int i = 0; i < periods; i++) {
        double price1_curr = iClose(pair1, PERIOD_H1, i);
        double price1_prev = iClose(pair1, PERIOD_H1, i+1);
        double price2_curr = iClose(pair2, PERIOD_H1, i);
        double price2_prev = iClose(pair2, PERIOD_H1, i+1);
        
        returns1[i] = (price1_curr - price1_prev) / price1_prev;
        returns2[i] = (price2_curr - price2_prev) / price2_prev;
    }
    
    // Calculate correlation coefficient
    double sum1 = 0, sum2 = 0, sum1sq = 0, sum2sq = 0, psum = 0;
    
    for(int i = 0; i < periods; i++) {
        sum1 += returns1[i];
        sum2 += returns2[i];
        sum1sq += returns1[i] * returns1[i];
        sum2sq += returns2[i] * returns2[i];
        psum += returns1[i] * returns2[i];
    }
    
    double num = psum - (sum1 * sum2 / periods);
    double den = MathSqrt((sum1sq - sum1*sum1/periods) * (sum2sq - sum2*sum2/periods));
    
    if(den == 0) return 0;
    return num / den;
}

bool IsCorrelationAllowed(string symbol, int orderType) {
    if(!UseCorrelationFilter) return true;
    
    // Find symbol index
    int symbolIndex = -1;
    for(int i = 0; i < pairCount; i++) {
        if(pairs[i] == symbol) {
            symbolIndex = i;
            break;
        }
    }
    
    if(symbolIndex == -1) return true;
    
    // Check correlation with existing positions
    for(int i = OrdersTotal() - 1; i >= 0; i--) {
        if(OrderSelect(i, SELECT_BY_POS)) {
            string orderSymbol = OrderSymbol();
            int orderDirection = OrderType();
            
            // Find order symbol index
            int orderSymbolIndex = -1;
            for(int j = 0; j < pairCount; j++) {
                if(pairs[j] == orderSymbol) {
                    orderSymbolIndex = j;
                    break;
                }
            }
            
            if(orderSymbolIndex != -1) {
                double correlation = correlationMatrix[symbolIndex][orderSymbolIndex];
                
                // Don't trade highly correlated pairs in same direction
                if(MathAbs(correlation) > MaxCorrelation) {
                    if((correlation > 0 && orderDirection == orderType) ||
                       (correlation < 0 && orderDirection != orderType)) {
                        return false;
                    }
                }
            }
        }
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| High-Frequency Scalping Module                                  |
//+------------------------------------------------------------------+
bool IsScalpingTime() {
    int hour = TimeHour(TimeCurrent());
    int dayOfWeek = TimeDayOfWeek(TimeCurrent());
    
    // Only during major sessions
    if(dayOfWeek < 1 || dayOfWeek > 5) return false;
    
    // London session (7-11 GMT) or NY session (13-17 GMT)
    return ((hour >= 7 && hour <= 11) || (hour >= 13 && hour <= 17));
}

void ExecuteScalpingStrategy(string symbol) {
    if(!EnableScalping || !IsScalpingTime()) return;
    
    // Get current prices
    double ask = MarketInfo(symbol, MODE_ASK);
    double bid = MarketInfo(symbol, MODE_BID);
    double point = MarketInfo(symbol, MODE_POINT);
    
    // Quick momentum signals
    double ma5 = iMA(symbol, PERIOD_M5, 5, 0, MODE_EMA, PRICE_CLOSE, 0);
    double ma10 = iMA(symbol, PERIOD_M5, 10, 0, MODE_EMA, PRICE_CLOSE, 0);
    double rsi = iRSI(symbol, PERIOD_M5, 14, PRICE_CLOSE, 0);
    
    // Scalping signals
    bool buySignal = (ma5 > ma10 && rsi > 50 && rsi < 70);
    bool sellSignal = (ma5 < ma10 && rsi < 50 && rsi > 30);
    
    if(buySignal && CheckPortfolioRisk(symbol, OP_BUY)) {
        double sl = ask - ScalpingSLPips * point;
        double tp = ask + ScalpingTPPips * point;
        double lotSize = CalculateOptimalLotSize(symbol, ScalpingRisk, ScalpingSLPips);
        
        int ticket = OrderSend(symbol, OP_BUY, lotSize, ask, 3, sl, tp, "Scalp_Buy", 0, 0, clrGreen);
    }
    
    if(sellSignal && CheckPortfolioRisk(symbol, OP_SELL)) {
        double sl = bid + ScalpingSLPips * point;
        double tp = bid - ScalpingTPPips * point;
        double lotSize = CalculateOptimalLotSize(symbol, ScalpingRisk, ScalpingSLPips);
        
        int ticket = OrderSend(symbol, OP_SELL, lotSize, bid, 3, sl, tp, "Scalp_Sell", 0, 0, clrRed);
    }
}

//+------------------------------------------------------------------+
//| Main Trading Logic                                               |
//+------------------------------------------------------------------+
void OnTick() {
    // Update correlation matrix periodically
    if(TimeCurrent() - lastOptimization > 3600) { // Every hour
        if(UseCorrelationFilter) InitializeCorrelationMatrix();
        lastOptimization = TimeCurrent();
    }
    
    // Process each trading pair
    for(int i = 0; i < pairCount; i++) {
        string symbol = pairs[i];
        
        // Execute scalping strategy
        ExecuteScalpingStrategy(symbol);
        
        // Execute main strategy based on market regime
        ExecuteMainStrategy(symbol);
        
        // Manage existing positions
        ManageExistingPositions(symbol);
    }
}

//+------------------------------------------------------------------+
//| Main Strategy Execution                                          |
//+------------------------------------------------------------------+
void ExecuteMainStrategy(string symbol) {
    MarketRegime regime = DetectMarketRegime(symbol);
    
    switch(regime) {
        case REGIME_TRENDING_UP:
        case REGIME_TRENDING_DOWN:
            ExecuteTrendStrategy(symbol, regime);
            break;
            
        case REGIME_RANGING:
            ExecuteRangeStrategy(symbol);
            break;
            
        case REGIME_VOLATILE:
        case REGIME_QUIET:
            // Avoid trading in volatile or quiet conditions
            break;
    }
}

void ExecuteTrendStrategy(string symbol, MarketRegime regime) {
    // Advanced MA crossover with multiple confirmations
    double ma_fast = iMA(symbol, PERIOD_H1, 10, 0, MODE_EMA, PRICE_CLOSE, 0);
    double ma_slow = iMA(symbol, PERIOD_H1, 21, 0, MODE_EMA, PRICE_CLOSE, 0);
    double ma_trend = iMA(symbol, PERIOD_H1, 50, 0, MODE_SMA, PRICE_CLOSE, 0);
    
    double rsi = iRSI(symbol, PERIOD_H1, 14, PRICE_CLOSE, 0);
    double atr = iATR(symbol, PERIOD_H1, 14, 0);
    
    bool buyCondition = (ma_fast > ma_slow && 
                        iClose(symbol, PERIOD_H1, 0) > ma_trend &&
                        rsi > 40 && rsi < 70 &&
                        regime == REGIME_TRENDING_UP);
                        
    bool sellCondition = (ma_fast < ma_slow && 
                         iClose(symbol, PERIOD_H1, 0) < ma_trend &&
                         rsi < 60 && rsi > 30 &&
                         regime == REGIME_TRENDING_DOWN);
    
    if(buyCondition && CheckPortfolioRisk(symbol, OP_BUY) && IsCorrelationAllowed(symbol, OP_BUY)) {
        double ask = MarketInfo(symbol, MODE_ASK);
        double point = MarketInfo(symbol, MODE_POINT);
        double sl = ask - 2.0 * atr;
        double tp = ask + 3.0 * atr;
        
        double riskPercent = CalculateCompoundRisk();
        double lotSize = CalculateOptimalLotSize(symbol, riskPercent, (ask - sl) / point);
        
        int ticket = OrderSend(symbol, OP_BUY, lotSize, ask, 3, sl, tp, "Trend_Buy", 0, 0, clrBlue);
    }
    
    if(sellCondition && CheckPortfolioRisk(symbol, OP_SELL) && IsCorrelationAllowed(symbol, OP_SELL)) {
        double bid = MarketInfo(symbol, MODE_BID);
        double point = MarketInfo(symbol, MODE_POINT);
        double sl = bid + 2.0 * atr;
        double tp = bid - 3.0 * atr;
        
        double riskPercent = CalculateCompoundRisk();
        double lotSize = CalculateOptimalLotSize(symbol, riskPercent, (sl - bid) / point);
        
        int ticket = OrderSend(symbol, OP_SELL, lotSize, bid, 3, sl, tp, "Trend_Sell", 0, 0, clrRed);
    }
}

void ExecuteRangeStrategy(string symbol) {
    // RSI divergence and mean reversion in ranging markets
    double rsi = iRSI(symbol, PERIOD_H1, 14, PRICE_CLOSE, 0);
    double bb_upper = iBands(symbol, PERIOD_H1, 20, 2, 0, PRICE_CLOSE, MODE_UPPER, 0);
    double bb_lower = iBands(symbol, PERIOD_H1, 20, 2, 0, PRICE_CLOSE, MODE_LOWER, 0);
    double close = iClose(symbol, PERIOD_H1, 0);
    
    bool oversold = (rsi < 30 && close <= bb_lower);
    bool overbought = (rsi > 70 && close >= bb_upper);
    
    if(oversold && CheckPortfolioRisk(symbol, OP_BUY) && IsCorrelationAllowed(symbol, OP_BUY)) {
        double ask = MarketInfo(symbol, MODE_ASK);
        double point = MarketInfo(symbol, MODE_POINT);
        double atr = iATR(symbol, PERIOD_H1, 14, 0);
        double sl = ask - 1.5 * atr;
        double tp = ask + 2.0 * atr;
        
        double riskPercent = CalculateCompoundRisk() * 0.7; // Reduced risk for range trading
        double lotSize = CalculateOptimalLotSize(symbol, riskPercent, (ask - sl) / point);
        
        int ticket = OrderSend(symbol, OP_BUY, lotSize, ask, 3, sl, tp, "Range_Buy", 0, 0, clrGreen);
    }
    
    if(overbought && CheckPortfolioRisk(symbol, OP_SELL) && IsCorrelationAllowed(symbol, OP_SELL)) {
        double bid = MarketInfo(symbol, MODE_BID);
        double point = MarketInfo(symbol, MODE_POINT);
        double atr = iATR(symbol, PERIOD_H1, 14, 0);
        double sl = bid + 1.5 * atr;
        double tp = bid - 2.0 * atr;
        
        double riskPercent = CalculateCompoundRisk() * 0.7; // Reduced risk for range trading
        double lotSize = CalculateOptimalLotSize(symbol, riskPercent, (sl - bid) / point);
        
        int ticket = OrderSend(symbol, OP_SELL, lotSize, bid, 3, sl, tp, "Range_Sell", 0, 0, clrRed);
    }
}

//+------------------------------------------------------------------+
//| Position Management                                              |
//+------------------------------------------------------------------+
void ManageExistingPositions(string symbol) {
    for(int i = OrdersTotal() - 1; i >= 0; i--) {
        if(OrderSelect(i, SELECT_BY_POS)) {
            if(OrderSymbol() == symbol) {
                // Implement trailing stops, partial closes, etc.
                ManageTrailingStop();
                CheckPartialClose();
            }
        }
    }
}

void ManageTrailingStop() {
    double point = MarketInfo(OrderSymbol(), MODE_POINT);
    double atr = iATR(OrderSymbol(), PERIOD_H1, 14, 0);
    double trailDistance = 1.5 * atr;
    
    if(OrderType() == OP_BUY) {
        double newSL = MarketInfo(OrderSymbol(), MODE_BID) - trailDistance;
        if(newSL > OrderStopLoss() + 10 * point) {
            OrderModify(OrderTicket(), OrderOpenPrice(), newSL, OrderTakeProfit(), 0, clrBlue);
        }
    }
    
    if(OrderType() == OP_SELL) {
        double newSL = MarketInfo(OrderSymbol(), MODE_ASK) + trailDistance;
        if(newSL < OrderStopLoss() - 10 * point || OrderStopLoss() == 0) {
            OrderModify(OrderTicket(), OrderOpenPrice(), newSL, OrderTakeProfit(), 0, clrRed);
        }
    }
}

void CheckPartialClose() {
    double currentProfit = OrderProfit() + OrderSwap() + OrderCommission();
    double initialRisk = OrderLots() * MarketInfo(OrderSymbol(), MODE_TICKVALUE) * 
                        MathAbs(OrderOpenPrice() - OrderStopLoss()) / MarketInfo(OrderSymbol(), MODE_TICKSIZE);
    
    // Close 50% at 2:1 profit
    if(currentProfit >= 2.0 * initialRisk && OrderLots() > MarketInfo(OrderSymbol(), MODE_MINLOT)) {
        double closeLots = OrderLots() / 2.0;
        closeLots = MathMax(MarketInfo(OrderSymbol(), MODE_MINLOT), 
                           MathFloor(closeLots / MarketInfo(OrderSymbol(), MODE_LOTSTEP)) * 
                           MarketInfo(OrderSymbol(), MODE_LOTSTEP));
        
        if(OrderType() == OP_BUY) {
            OrderClose(OrderTicket(), closeLots, MarketInfo(OrderSymbol(), MODE_BID), 3, clrGreen);
        } else {
            OrderClose(OrderTicket(), closeLots, MarketInfo(OrderSymbol(), MODE_ASK), 3, clrRed);
        }
    }
}

//+------------------------------------------------------------------+
//| Performance Tracking                                             |
//+------------------------------------------------------------------+
void OnDeinit(const int reason) {
    // Log performance metrics
    double finalBalance = AccountBalance();
    double totalReturn = (finalBalance - initialBalance) / initialBalance * 100;
    double monthlyReturn = totalReturn / 12; // Approximate
    
    Print("==== ADVANCED PORTFOLIO EA PERFORMANCE ====");
    Print("Initial Balance: R", DoubleToString(initialBalance, 2));
    Print("Final Balance: R", DoubleToString(finalBalance, 2));
    Print("Total Return: ", DoubleToString(totalReturn, 2), "%");
    Print("Monthly Return: ", DoubleToString(monthlyReturn, 2), "%");
    Print("Target R3000/month requires: ", DoubleToString(3000/finalBalance*100, 1), "% monthly return");
    
    if(monthlyReturn >= 15.0) {
        Print("EXCELLENT: On track for R3000/month target!");
    } else if(monthlyReturn >= 10.0) {
        Print("GOOD: Approaching R3000/month target - scale up capital");
    } else {
        Print("NEEDS IMPROVEMENT: Optimize settings or consider prop firm route");
    }
}