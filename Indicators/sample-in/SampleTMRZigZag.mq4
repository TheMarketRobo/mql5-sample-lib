//+------------------------------------------------------------------+
//|                                              SampleTMRZigZag.mq4 |
//|                        Copyright 2025, TMKR Global, LLC          |
//|                                        https://themarketrobo.com |
//+------------------------------------------------------------------+
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
// SAMPLE INDICATOR: a swing line (ZigZag) with TheMarketRobo SDK (MQL4)
// =====================================================================
// Draws one line from swing high to swing low and back, and shows how an
// indicator joins the SDK: session registration, heartbeats, termination.
// Requires MetaTrader 4 build 600+. The class below is the MQL5 sample's,
// line for line; only the properties and the buffer setup in OnInit differ.
//
// What this sample shows:
//   1. Extending CTheMarketRobo_Base with PRODUCT_TYPE_INDICATOR (1-arg constructor)
//   2. Implementing on_calculate() so that a tick re-reads the last bar only
//   3. Global indicator buffers + SDK class for the logic
//   4. on_init(api_key): no magic_number; OnTimer/OnChartEvent for the SDK
//   5. MQL4-specific indicator buffer setup (2-arg SetIndexBuffer)
//
// USAGE:
//   1. Set InpApiKey in inputs
//   2. Attach to any chart; the line draws as usual; the SDK runs in background
//
// HOW THE LINE IS FOUND
//   The line is always on a leg, rising or falling, and remembers the leg's
//   extreme: the highest high of a rising leg, the lowest low of a falling one.
//   A rising leg goes on while bars make higher highs. It ends at its extreme
//   once a later bar
//     - has the lowest low of the last InpDepth bars,
//     - lies at least InpDeviation points below the extreme, and
//     - comes at least InpBackstep bars after it;
//   a falling leg starts there, and ends the same way with the sides swapped.
//   So the newest extreme can still move; every earlier one is final.
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, TMKR Global, LLC"
#property link      "https://themarketrobo.com"
#property version   "1.10"
#property description "Sample swing line (ZigZag, MQL4) with TheMarketRobo SDK (INDICATOR product type)"
#property description "Requires MetaTrader 4 build 600+"

//--- one line, drawn from two buffers; MQL4 gives each buffer one colour
#property indicator_chart_window
#property indicator_buffers 5
#property indicator_color1  clrMediumSeaGreen
#property indicator_color2  clrTomato
#property strict

// To disable SDK for this indicator (no session/heartbeats), uncomment the next line:
// #define TMR_SDK_DISABLED
#include <themarketrobo/TheMarketRobo_SDK.mqh>

input string InpApiKey    = "";  // API Key (required for SDK)
input int    InpDepth     = 12;  // Depth: bars a new swing must stand out from
input int    InpDeviation = 5;   // Deviation: points a leg must cover
input int    InpBackstep  = 3;   // Back step: bars between two swings

//--- indicator version UUID (replace with your indicator version UUID from server)
const string INDICATOR_VERSION_UUID = "faa058b2-37d9-439c-a449-6d19dd13f3f2";

//--- the line: a price on the bar of a swing, 0.0 on every other bar
double SwingHighBuffer[];
double SwingLowBuffer[];
double LegColorBuffer[];   // 0 = the leg up to a swing high, 1 = the leg down to a swing low

//--- the leg after each bar, so that the next call can go on from any bar
double LegBuffer[];        // +1 = rising, -1 = falling: one line of code then reads both ways
double ExtremeBuffer[];    // the bar of that leg's extreme

//--- deferred self-removal globals (for when OnInit fails)
bool   g_pending_removal = false;
string g_indicator_short_name = "";

//+------------------------------------------------------------------+
//| The sample indicator: a swing line on the SDK base class         |
//+------------------------------------------------------------------+
class CSampleZigZagIndicator : public CTheMarketRobo_Base
{
private:
   int m_leg;       // the direction of the leg the line is on: +1 or -1
   int m_extreme;   // the bar of that leg's extreme

   //--- the side of a bar that a leg follows: its high on the way up, its low on the way down
   double side(const double &high[], const double &low[], const int bar, const int leg) const
   {
      return leg > 0 ? high[bar] : low[bar];
   }

   //--- true when none of the last InpDepth bars went further in the leg's direction
   bool stands_out(const double &high[], const double &low[], const int bar, const int leg) const
   {
      int oldest = bar - InpDepth + 1;
      if(oldest < 0)
         oldest = 0;
      for(int other = oldest; other < bar; other++)
         if(leg * (side(high, low, other, leg) - side(high, low, bar, leg)) > 0.0)
            return false;
      return true;
   }

   //--- puts a swing on the line, or takes it off again with price 0.0
   void mark(const int bar, const int leg, const double price)
   {
      if(leg > 0)
      {
         SwingHighBuffer[bar] = price;
         LegColorBuffer[bar]  = 0.0;
      }
      else
      {
         SwingLowBuffer[bar] = price;
         LegColorBuffer[bar] = 1.0;
      }
   }

   //--- the leg's extreme is now at this bar
   void set_extreme(const double &high[], const double &low[], const int bar, const int leg)
   {
      m_leg     = leg;
      m_extreme = bar;
      mark(bar, leg, side(high, low, bar, leg));
   }

   //--- reads one bar: it moves the leg's extreme, ends the leg, or changes nothing
   void read_bar(const double &high[], const double &low[], const int bar)
   {
      SwingHighBuffer[bar] = 0.0;
      SwingLowBuffer[bar]  = 0.0;
      LegColorBuffer[bar]  = 0.0;

      if(bar == 0)
      {
         set_extreme(high, low, bar, +1);   // the oldest bar has no past: call it a high
      }
      else
      {
         const double extreme  = side(high, low, m_extreme, m_leg);
         const double advance  = m_leg * (side(high, low, bar, m_leg) - extreme);
         const double pullback = m_leg * (extreme - side(high, low, bar, -m_leg));

         if(advance > 0.0)
         {
            mark(m_extreme, m_leg, 0.0);
            set_extreme(high, low, bar, m_leg);
         }
         else if(pullback >= InpDeviation * _Point &&
                 bar - m_extreme >= InpBackstep &&
                 stands_out(high, low, bar, -m_leg))
         {
            set_extreme(high, low, bar, -m_leg);
         }
      }

      LegBuffer[bar]     = m_leg;
      ExtremeBuffer[bar] = m_extreme;
   }

public:
   CSampleZigZagIndicator() : CTheMarketRobo_Base(INDICATOR_VERSION_UUID)
   {
      m_leg     = +1;
      m_extreme = 0;
      Print("SampleTMRZigZag: Indicator instance created (SDK product type: INDICATOR)");
   }

   virtual int on_calculate(const int rates_total,
                           const int prev_calculated,
                           const datetime &time[],
                           const double   &open[],
                           const double   &high[],
                           const double   &low[],
                           const double   &close[],
                           const long     &tick_volume[],
                           const long     &volume[],
                           const int      &spread[]) override
   {
      //--- index 0 is the oldest bar here; MetaTrader 4 and 5 do not agree on the default
      ArraySetAsSeries(high, false);
      ArraySetAsSeries(low, false);
      ArraySetAsSeries(SwingHighBuffer, false);
      ArraySetAsSeries(SwingLowBuffer, false);
      ArraySetAsSeries(LegColorBuffer, false);
      ArraySetAsSeries(LegBuffer, false);
      ArraySetAsSeries(ExtremeBuffer, false);

      //--- the last bar of the previous call may have grown since: read it again,
      //    from the leg as it was one bar earlier
      int bar = prev_calculated - 1;
      if(bar > 0)
         set_extreme(high, low, (int)ExtremeBuffer[bar - 1], (int)LegBuffer[bar - 1]);
      else
         bar = 0;

      while(bar < rates_total && !IsStopped())
      {
         read_bar(high, low, bar);
         bar++;
      }
      return rates_total;
   }
};

CSampleZigZagIndicator *g_indicator = NULL;

//+------------------------------------------------------------------+
//| Start: the buffers, the API key, then the SDK session            |
//+------------------------------------------------------------------+
int OnInit()
{
   //--- MQL4-style buffer registration (2-arg SetIndexBuffer)
   SetIndexBuffer(0, SwingHighBuffer);
   SetIndexBuffer(1, SwingLowBuffer);
   SetIndexBuffer(2, LegColorBuffer);
   SetIndexBuffer(3, LegBuffer);
   SetIndexBuffer(4, ExtremeBuffer);

   //--- MQL4-style drawing: the two swing buffers make the line, the rest stay hidden
   SetIndexStyle(0, DRAW_ZIGZAG, STYLE_SOLID, 1, clrMediumSeaGreen);
   SetIndexStyle(1, DRAW_ZIGZAG, STYLE_SOLID, 1, clrTomato);
   SetIndexStyle(2, DRAW_NONE);
   SetIndexStyle(3, DRAW_NONE);
   SetIndexStyle(4, DRAW_NONE);
   SetIndexEmptyValue(0, 0.0);
   SetIndexEmptyValue(1, 0.0);

   string short_name = StringFormat("SampleTMRZigZag(%d,%d,%d)", InpDepth, InpDeviation, InpBackstep);
   IndicatorShortName(short_name);
   IndicatorDigits(Digits);

   //--- Save short name for deferred self-removal
   g_indicator_short_name = short_name;
   g_pending_removal = false;

#ifdef TMKR_SDK_ENABLED
   // In Strategy Tester no API key is needed — the SDK runs offline.
   if(InpApiKey == "" && !TMR_IsInTester())
   {
      Print("SampleTMRZigZag: API Key is required. Set InpApiKey for SDK integration.");
      TMKRUserError("API Key is required. Please set it in the indicator settings.");
      g_pending_removal = true;
      EventSetTimer(1);  // Start timer so deferred removal can execute
      return INIT_SUCCEEDED;  // Return SUCCEEDED so timer/events fire for removal
   }
#endif

   g_indicator = new CSampleZigZagIndicator();
   if(CheckPointer(g_indicator) == POINTER_INVALID)
   {
      Print("SampleTMRZigZag: Failed to create indicator instance.");
      TMKRUserError("Failed to start. Please try removing and re-adding the indicator.");
      g_pending_removal = true;
      EventSetTimer(1);
      return INIT_SUCCEEDED;
   }

   //--- Tell the SDK our short name so it can self-remove if needed
   g_indicator.set_indicator_short_name(short_name);
   g_indicator.set_indicator_buffer_count(5);  // Security: SDK clears all draws on termination

   int result = g_indicator.on_init(InpApiKey);
   if(result != INIT_SUCCEEDED)
   {
      Print("SampleTMRZigZag: SDK init failed (code=", result, ")");
      // SDK already showed user-friendly alert and set pending_removal
      g_pending_removal = g_indicator.is_pending_removal();
      if(!g_pending_removal)
      {
         // Fallback: SDK didn't set removal flag, set it ourselves
         TMKRUserError("Could not connect to TheMarketRobo service. Please check your internet connection and try again.");
         g_pending_removal = true;
      }
      delete g_indicator;
      g_indicator = NULL;
      EventSetTimer(1);
      return INIT_SUCCEEDED;
   }

#ifdef TMKR_SDK_ENABLED
   Print("SampleTMRZigZag: Initialized with SDK. ZigZag + heartbeat/termination active.");
#else
   Print("SampleTMRZigZag: Initialized (SDK disabled — ZigZag only).");
#endif
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Stop: close the SDK session                                      |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   if(CheckPointer(g_indicator) != POINTER_INVALID)
   {
      g_indicator.on_deinit(reason);
      delete g_indicator;
      g_indicator = NULL;
   }
   Print("SampleTMRZigZag: Deinitialized (reason=", reason, ")");
}

//+------------------------------------------------------------------+
//| New prices: hand them to the class, unless the SDK stopped us    |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double   &open[],
                const double   &high[],
                const double   &low[],
                const double   &close[],
                const long     &tick_volume[],
                const long     &volume[],
                const int      &spread[])
{
   //--- Security: indicator was killed — no processing
   if(CheckPointer(g_indicator) != POINTER_INVALID && g_indicator.is_killed())
      return rates_total;

   //--- Deferred self-removal: indicator failed during init
   if(g_pending_removal)
   {
      TMKRRemoveIndicatorFromChart(g_indicator_short_name);
      return rates_total;
   }

   if(CheckPointer(g_indicator) != POINTER_INVALID)
      return g_indicator.on_calculate(rates_total, prev_calculated, time, open, high, low, close, tick_volume, volume, spread);
   return rates_total;
}

//+------------------------------------------------------------------+
//| Timer: the SDK heartbeat                                         |
//+------------------------------------------------------------------+
void OnTimer()
{
   //--- Deferred self-removal: indicator failed during init
   if(g_pending_removal)
   {
      EventKillTimer();
      TMKRRemoveIndicatorFromChart(g_indicator_short_name);
      return;
   }

   if(CheckPointer(g_indicator) != POINTER_INVALID)
      g_indicator.on_timer();
}

//+------------------------------------------------------------------+
//| Chart events: the SDK's own (termination, token refresh, etc.)   |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(CheckPointer(g_indicator) != POINTER_INVALID)
      g_indicator.on_chart_event(id, lparam, dparam, sparam);
}

//+------------------------------------------------------------------+
