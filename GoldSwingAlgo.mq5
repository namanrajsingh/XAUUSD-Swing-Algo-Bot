//+------------------------------------------------------------------+
//|                                              GoldSwingAlgo.mq5   |
//|                                  Converted from Pine Script v5   |
//+------------------------------------------------------------------+
#property copyright "Gold Swing Algo"
#property version   "1.00"
#property strict

#include <Trade\Trade.mqh>

//--- Input parameters
input double   RiskPercent = 1.0;              // Risk % per trade
input int      EmaFast = 8;                     // Fast EMA
input int      EmaSlow = 33;                    // Slow EMA
input int      EmaTrend = 65;                   // Trend EMA
input int      RsiLength = 14;                  // RSI Length
input int      MaLength = 14;                   // RSI MA Length
input ENUM_TRADE_DIRECTION TradeDirection = TRADE_BOTH;  // Trade Direction
input datetime StartDate = D'1970.01.01 00:00'; // Start Date
input datetime EndDate = D'2170.12.31 23:59';   // End Date

//--- Trade direction enumeration
enum ENUM_TRADE_DIRECTION
{
   TRADE_LONG,   // Long Only
   TRADE_SHORT,  // Short Only
   TRADE_BOTH    // Both
};

//--- Global variables
CTrade trade;
int handleFastEMA;
int handleSlowEMA;
int handleTrendEMA;
int handleRSI;
int handleATR;

double fastEMABuffer[];
double slowEMABuffer[];
double trendEMABuffer[];
double rsiBuffer[];
double atrBuffer[];

string latestCross = "none";
double initialCapital = 100.0;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   //--- Create indicator handles
   handleFastEMA = iMA(_Symbol, PERIOD_CURRENT, EmaFast, 0, MODE_EMA, PRICE_CLOSE);
   handleSlowEMA = iMA(_Symbol, PERIOD_CURRENT, EmaSlow, 0, MODE_EMA, PRICE_CLOSE);
   handleTrendEMA = iMA(_Symbol, PERIOD_CURRENT, EmaTrend, 0, MODE_EMA, PRICE_CLOSE);
   handleRSI = iRSI(_Symbol, PERIOD_CURRENT, RsiLength, PRICE_CLOSE);
   handleATR = iATR(_Symbol, PERIOD_CURRENT, 14);
   
   //--- Check if handles are valid
   if(handleFastEMA == INVALID_HANDLE || handleSlowEMA == INVALID_HANDLE || 
      handleTrendEMA == INVALID_HANDLE || handleRSI == INVALID_HANDLE || 
      handleATR == INVALID_HANDLE)
   {
      Print("Error creating indicators");
      return(INIT_FAILED);
   }
   
   //--- Set array as series
   ArraySetAsSeries(fastEMABuffer, true);
   ArraySetAsSeries(slowEMABuffer, true);
   ArraySetAsSeries(trendEMABuffer, true);
   ArraySetAsSeries(rsiBuffer, true);
   ArraySetAsSeries(atrBuffer, true);
   
   //--- Set trade parameters
   trade.SetExpertMagicNumber(123456);
   trade.SetDeviationInPoints(10);
   trade.SetTypeFilling(ORDER_FILLING_FOK);
   
   Print("Gold Swing Algo EA initialized successfully");
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   //--- Release indicator handles
   IndicatorRelease(handleFastEMA);
   IndicatorRelease(handleSlowEMA);
   IndicatorRelease(handleTrendEMA);
   IndicatorRelease(handleRSI);
   IndicatorRelease(handleATR);
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
   //--- Check if new bar
   static datetime lastBarTime = 0;
   datetime currentBarTime = iTime(_Symbol, PERIOD_CURRENT, 0);
   
   if(currentBarTime == lastBarTime)
      return;
   
   lastBarTime = currentBarTime;
   
   //--- Copy indicator data
   if(CopyBuffer(handleFastEMA, 0, 0, 3, fastEMABuffer) <= 0) return;
   if(CopyBuffer(handleSlowEMA, 0, 0, 3, slowEMABuffer) <= 0) return;
   if(CopyBuffer(handleTrendEMA, 0, 0, 3, trendEMABuffer) <= 0) return;
   if(CopyBuffer(handleRSI, 0, 0, MaLength + 1, rsiBuffer) <= 0) return;
   if(CopyBuffer(handleATR, 0, 0, 2, atrBuffer) <= 0) return;
   
   //--- Calculate RSI MA
   double rsiMA = CalculateRsiMA();
   
   //--- Get current values
   double fastEMA = fastEMABuffer[0];
   double slowEMA = slowEMABuffer[0];
   double trendEMA = trendEMABuffer[0];
   double rsiValue = rsiBuffer[0];
   double atr = atrBuffer[0];
   
   //--- Get previous values for crossover detection
   double fastEMAPrev = fastEMABuffer[1];
   double slowEMAPrev = slowEMABuffer[1];
   
   //--- Update latest cross
   if(fastEMAPrev <= slowEMAPrev && fastEMA > slowEMA)
      latestCross = "bull";
   if(fastEMAPrev >= slowEMAPrev && fastEMA < slowEMA)
      latestCross = "bear";
   
   //--- Check date range
   datetime currentTime = TimeCurrent();
   bool inDateRange = (currentTime >= StartDate && currentTime < EndDate);
   
   //--- Trade direction checks
   bool longOK = (TradeDirection == TRADE_LONG || TradeDirection == TRADE_BOTH);
   bool shortOK = (TradeDirection == TRADE_SHORT || TradeDirection == TRADE_BOTH);
   
   //--- Entry conditions
   bool longCondition = false;
   bool shortCondition = false;
   
   if(latestCross == "bull" && fastEMA > slowEMA && slowEMA > trendEMA && rsiValue > 70.6)
      longCondition = true;
      
   if(latestCross == "bear" && fastEMA < slowEMA && rsiMA < 48)
      shortCondition = true;
   
   //--- Calculate position size
   double virtualRiskPoints = atr * 1.5;
   double pointValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double riskAmount = initialCapital * RiskPercent / 100.0;
   double qty = riskAmount / (virtualRiskPoints * pointValue);
   
   if(qty < SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN))
      qty = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   
   //--- Round to valid lot size
   double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   qty = MathFloor(qty / lotStep) * lotStep;
   
   //--- Check position
   bool hasPosition = PositionSelect(_Symbol);
   long positionType = -1;
   
   if(hasPosition)
      positionType = PositionGetInteger(POSITION_TYPE);
   
   //--- LONG ENTRY
   if(longCondition && inDateRange && longOK && !hasPosition)
   {
      double price = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      if(trade.Buy(qty, _Symbol, price, 0, 0, "Long Entry"))
      {
         Print("LONG ENTRY | RSI: ", DoubleToString(rsiValue, 2));
      }
   }
   
   //--- LONG EXIT
   if(hasPosition && positionType == POSITION_TYPE_BUY && rsiMA < 40)
   {
      if(trade.PositionClose(_Symbol))
      {
         Print("LONG EXIT | RSI MA: ", DoubleToString(rsiMA, 2));
      }
   }
   
   // Note: Short trades are commented out in original Pine Script
   /*
   //--- SHORT ENTRY
   if(shortCondition && inDateRange && shortOK && !hasPosition)
   {
      double price = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      if(trade.Sell(qty, _Symbol, price, 0, 0, "Short Entry"))
      {
         Print("SHORT ENTRY | RSI: ", DoubleToString(rsiValue, 2));
      }
   }
   
   //--- SHORT EXIT
   if(hasPosition && positionType == POSITION_TYPE_SELL && rsiMA > 50)
   {
      if(trade.PositionClose(_Symbol))
      {
         Print("SHORT EXIT | RSI MA: ", DoubleToString(rsiMA, 2));
      }
   }
   */
}

//+------------------------------------------------------------------+
//| Calculate Simple Moving Average of RSI                           |
//+------------------------------------------------------------------+
double CalculateRsiMA()
{
   double sum = 0;
   for(int i = 0; i < MaLength; i++)
   {
      sum += rsiBuffer[i];
   }
   return sum / MaLength;
}

//+------------------------------------------------------------------+
