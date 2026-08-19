//+------------------------------------------------------------------+
//|                                               FlipTrader.mq5      |
//|          Perpetual flip-flop trader. No TP. Trailing 10-point SL. |
//|                                                                   |
//|  Logic:                                                            |
//|   1) On attach -> instant market BUY, SL 10 points, no TP.        |
//|   2) Every tick the SL trails so it stays exactly 10 points        |
//|      behind the market. For a BUY it only ever moves UP.           |
//|   3) When the SL is hit the position closes and the EA             |
//|      immediately opens the opposite trade (SELL) at market.        |
//|   4) The SELL trails its SL down only, 10 points above market.     |
//|   5) When that SL is hit it flips back to BUY. And so on forever.  |
//+------------------------------------------------------------------+
#property copyright "FlipTrader"
#property version   "1.00"
#property strict

#include <Trade\Trade.mqh>

enum ENUM_INITIAL_DIRECTION
  {
   INITIAL_BUY  = 0,   // BUY
   INITIAL_SELL = 1    // SELL
  };

//--- inputs
input double   InpLotSize         = 0.01;      // Lot size per trade
input int      InpSLPoints        = 10;        // Stop-loss distance in points
input long     InpMagic           = 20260818;  // Magic number (identifies our trades)
input ENUM_INITIAL_DIRECTION InpFirstDirection = INITIAL_BUY; // First trade direction

CTrade trade;
int    g_lastDir  = -1;      // 0 = BUY, 1 = SELL, -1 = unknown (first run)
double g_usedDist = 0;       // SL distance that the broker actually accepted

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
   if(InpLotSize <= 0)
     {
      Print("ERROR: Lot size must be > 0");
      return(INIT_PARAMETERS_INCORRECT);
     }

   trade.SetExpertMagicNumber(InpMagic);
   trade.SetDeviationInPoints(20);
   trade.SetAsyncMode(false);

   Print("FlipTrader started. Symbol=", _Symbol, " Lot=", InpLotSize,
         " SL=", InpSLPoints, " points (", InpSLPoints*_Point, ").");
   return(INIT_SUCCEEDED);
   }
//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   Print("FlipTrader stopped (reason ", reason, ").");
  }
//+------------------------------------------------------------------+
//| Expert tick function - runs on every market tick                 |
//+------------------------------------------------------------------+
void OnTick()
  {
   ulong ticket = FindPosition();

   if(ticket != 0)
     {
      //--- we have a live position: keep last direction in sync + trail SL
      CPositionInfo pos;
      if(!pos.SelectByTicket(ticket))
        {
         Print("ERROR: cannot select position #", ticket);
         return;
        }

      g_lastDir = (pos.PositionType() == POSITION_TYPE_BUY) ? 0 : 1;

      TrailStopLoss(pos);
     }
   else
     {
      //--- no position: open the opposite of the last trade (or the first direction)
      int nextDir;
      if(g_lastDir == -1)
         nextDir = (InpFirstDirection == INITIAL_BUY) ? 0 : 1;
      else
         nextDir = (g_lastDir == 0) ? 1 : 0;   // flip

      if(OpenMarket(nextDir))
         g_lastDir = nextDir;
     }
  }
//+------------------------------------------------------------------+
//| Find an open position with our magic number (returns ticket)     |
//+------------------------------------------------------------------+
ulong FindPosition()
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == InpMagic)
         return(ticket);
     }
   return(0);
  }
//+------------------------------------------------------------------+
//| Open a market order in the given direction with initial SL       |
//+------------------------------------------------------------------+
bool OpenMarket(int dir)
  {
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick))
     {
      Print("ERROR: cannot get market tick");
      return(false);
     }

   double volume = NormalizeVolume(InpLotSize);

   if(volume <= 0)
     {
      Print("ERROR: volume is invalid");
      return(false);
     }

   //--- start at the requested distance and widen until the broker accepts
   double dist = EffectiveSLDistance();

   for(int attempt = 0; attempt < 10; attempt++)
     {
      MqlTradeRequest req = {};
      MqlTradeResult  res = {};

      req.action    = TRADE_ACTION_DEAL;
      req.symbol    = _Symbol;
      req.volume    = volume;
      req.deviation = 20;
      req.magic     = InpMagic;
      req.comment   = (dir == 0) ? "FlipTrader BUY" : "FlipTrader SELL";
      req.type_filling = GetFillingMode();

      if(dir == 0)
        {
         req.type  = ORDER_TYPE_BUY;
         req.price = tick.ask;
         req.sl    = NormalizePrice(tick.ask - dist);
         req.tp    = 0;
        }
      else
        {
         req.type  = ORDER_TYPE_SELL;
         req.price = tick.bid;
         req.sl    = NormalizePrice(tick.bid + dist);
         req.tp    = 0;
        }

      if(!trade.OrderSend(req, res))
        {
         //--- OrderSend returned false -> inspect the retcode
         if(res.retcode == TRADE_RETCODE_INVALID_STOPS)
           {
            //--- broker demands a wider stop distance: double it and retry
            double next = dist * 2;
            Print("SL distance ", DoubleToString(dist, _Digits),
                  " rejected (invalid stops) -> retrying with ",
                  DoubleToString(next, _Digits));
            dist = next;
            continue;
           }

         Print("ERROR opening ", (dir==0?"BUY":"SELL"),
               " retcode=", res.retcode, " comment=", res.comment);
         return(false);
        }

      if(res.retcode == TRADE_RETCODE_DONE || res.retcode == TRADE_RETCODE_PLACED)
        {
         g_usedDist = dist;
         Print("OPENED ", (dir==0?"BUY":"SELL"), " volume=", volume,
               " price=", req.price, " SL=", req.sl,
               " distance=", DoubleToString(dist, _Digits), " (no TP)");
         return(true);
        }

      //--- any other rejection: no point retrying, report it
      Print("ERROR: order rejected. retcode=", res.retcode, " ", res.comment);
      return(false);
     }

   Print("ERROR: could not place ", (dir==0?"BUY":"SELL"),
         " after 10 attempts (broker keeps rejecting the stop-loss).");
   return(false);
  }
//+------------------------------------------------------------------+
//| Trail the stop-loss: only in the profitable direction            |
//+------------------------------------------------------------------+
void TrailStopLoss(CPositionInfo &pos)
  {
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick))
      return;

   double point     = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double freeze    = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL) * point;

   double dist   = (g_usedDist > 0) ? g_usedDist : EffectiveSLDistance();
   double curSL  = pos.StopLoss();
   double newSL  = 0;
   double price  = 0;
   bool   improve = false;

   if(pos.PositionType() == POSITION_TYPE_BUY)
     {
      price = tick.bid;
      newSL = NormalizePrice(price - dist);
      if(curSL == 0 || newSL > curSL + tickSize/2.0)
         improve = true;
     }
   else
     {
      price = tick.ask;
      newSL = NormalizePrice(price + dist);
      if(curSL == 0 || newSL < curSL - tickSize/2.0)
         improve = true;
     }

   if(!improve)
      return;

   //--- cannot modify while price is inside the freeze level
   if(freeze > 0 && MathAbs(price - pos.PriceOpen()) < freeze)
      return;

   if(trade.PositionModify(pos.Ticket(), newSL, pos.TakeProfit()))
      Print("TRAILED ", (pos.PositionType()==POSITION_TYPE_BUY?"BUY":"SELL"),
            " SL -> ", DoubleToString(newSL, _Digits));
   else
      Print("ERROR trailing SL -> ", DoubleToString(newSL, _Digits),
            " (freeze/stops level may block it)");
  }
//+------------------------------------------------------------------+
//| Stop distance in price = max(user points, broker stops level)    |
//+------------------------------------------------------------------+
double EffectiveSLDistance()
  {
   double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   double stops = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * point;
   double dist  = InpSLPoints * point;

   if(dist < stops)
      dist = stops;

   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickSize > 0)
      dist = MathCeil(dist / tickSize) * tickSize;

   return(dist);
  }
//+------------------------------------------------------------------+
//| Normalize a price to tick size and digits                        |
//+------------------------------------------------------------------+
double NormalizePrice(double price)
  {
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickSize > 0)
      price = MathRound(price / tickSize) * tickSize;
   return(NormalizeDouble(price, _Digits));
  }
//+------------------------------------------------------------------+
//| Normalize volume to the broker's step                            |
//+------------------------------------------------------------------+
double NormalizeVolume(double vol)
  {
   double step  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double minv  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxv  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);

   if(step > 0)
      vol = MathFloor(vol / step) * step;

   if(vol < minv)
      vol = minv;
   if(vol > maxv)
      vol = maxv;

   return(NormalizeDouble(vol, 2));
  }
//+------------------------------------------------------------------+
//| Pick a market filling mode supported by the broker               |
//+------------------------------------------------------------------+
ENUM_ORDER_TYPE_FILLING GetFillingMode()
  {
   long mode = SymbolInfoInteger(_Symbol, SYMBOL_FILLING_MODE);

   if((mode & SYMBOL_FILLING_IOC) != 0)
      return(ORDER_FILLING_IOC);
   if((mode & SYMBOL_FILLING_FOK) != 0)
      return(ORDER_FILLING_FOK);
   return(ORDER_FILLING_RETURN);
  }
//+------------------------------------------------------------------+