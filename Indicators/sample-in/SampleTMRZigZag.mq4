//+------------------------------------------------------------------+
//|                                            SampleTMRZigZag.mq4     |
//|                        Copyright 2024, TMKR Global, LLC           |
//|                                        https://themarketrobo.com   |
//+------------------------------------------------------------------+
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
// SAMPLE INDICATOR — ZigZagColor + TheMarketRobo SDK (MQL4)
// ==========================================================
// MQL4 version. Based on ZigZag logic. Integrates with SDK for
// session registration, heartbeats, and termination handling.
// Requires MetaTrader 4 build 600+.
//
// What this sample shows:
//   1. Extending CTheMarketRobo_Base with PRODUCT_TYPE_INDICATOR (1-arg constructor)
//   2. Implementing on_calculate() with full ZigZag logic
//   3. Global indicator buffers + SDK class for logic
//   4. on_init(api_key) — no magic_number; OnTimer/OnChartEvent for SDK
//   5. MQL4-specific indicator buffer setup (2-arg SetIndexBuffer)
//
// USAGE:
//   1. Set InpApiKey in inputs
//   2. Attach to any chart; ZigZag draws as usual; SDK runs in background
//
//+------------------------------------------------------------------+
#property copyright "Copyright 2024, TMKR Global, LLC"
#property link      "https://themarketrobo.com"
#property version   "1.00"
#property description "Sample ZigZag indicator (MQL4) with TheMarketRobo SDK (INDICATOR product type)"
#property description "Requires MetaTrader 4 build 600+"

//--- indicator settings (MQL4 style)
#property indicator_chart_window
#property indicator_buffers 5
#property indicator_color1  clrDodgerBlue
#property indicator_color2  clrRed
#property strict

// To disable SDK for this indicator (no session/heartbeats), uncomment the next line:
// #define TMR_SDK_DISABLED
#include <themarketrobo/TheMarketRobo_SDK.mqh>

//--- input parameters
input string InpApiKey     = "";  // API Key (required for SDK)
input int    InpDepth     = 12;  // Depth
input int    InpDeviation = 5;   // Deviation
input int    InpBackstep  = 3;   // Back Step

//--- indicator version UUID (replace with your indicator version UUID from server)
const string INDICATOR_VERSION_UUID = "faa058b2-37d9-439c-a449-6d19dd13f3f2";

//--- indicator buffers (must be global for SetIndexBuffer)
double ZigzagPeakBuffer[];
double ZigzagBottomBuffer[];
double HighMapBuffer[];
double LowMapBuffer[];
double ColorBuffer[];

int ExtRecalc = 3; // recounting's depth

//--- deferred self-removal globals (for when OnInit fails)
bool   g_pending_removal = false;
string g_indicator_short_name = "";

enum EnSearchMode
{
   Extremum = 0,  // searching for the first extremum
   Peak     = 1,  // searching for the next ZigZag peak
   Bottom   = -1  // searching for the next ZigZag bottom
};

//+------------------------------------------------------------------+
//| Get highest value for range                                      |
//+------------------------------------------------------------------+
double Highest(const double &array[], int count, int start)
{
   double res = array[start];
   for(int i = start - 1; i > start - count && i >= 0; i--)
      if(res < array[i])
         res = array[i];
   return res;
}

//+------------------------------------------------------------------+
//| Get lowest value for range                                       |
//+------------------------------------------------------------------+
double Lowest(const double &array[], int count, int start)
{
   double res = array[start];
   for(int i = start - 1; i > start - count && i >= 0; i--)
      if(res > array[i])
         res = array[i];
   return res;
}

//+------------------------------------------------------------------+
//| Sample ZigZag indicator class — SDK + ZigZag logic                |
//+------------------------------------------------------------------+
class CSampleZigZagIndicator : public CTheMarketRobo_Base
{
public:
   CSampleZigZagIndicator() : CTheMarketRobo_Base(INDICATOR_VERSION_UUID)
   {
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
      if(rates_total < 100)
         return 0;

      int    i, start = 0;
      int    extreme_counter = 0, extreme_search = Extremum;
      int    shift, back = 0, last_high_pos = 0, last_low_pos = 0;
      double val = 0, res = 0;
      double cur_low = 0, cur_high = 0, last_high = 0, last_low = 0;

      if(prev_calculated == 0)
      {
         ArrayInitialize(ZigzagPeakBuffer, 0.0);
         ArrayInitialize(ZigzagBottomBuffer, 0.0);
         ArrayInitialize(HighMapBuffer, 0.0);
         ArrayInitialize(LowMapBuffer, 0.0);
         start = InpDepth - 1;
      }

      if(prev_calculated > 0)
      {
         i = rates_total - 1;
         while(extreme_counter < ExtRecalc && i > rates_total - 100)
         {
            res = (ZigzagPeakBuffer[i] + ZigzagBottomBuffer[i]);
            if(res != 0)
               extreme_counter++;
            i--;
         }
         i++;
         start = i;
         if(LowMapBuffer[i] != 0)
         {
            cur_low = LowMapBuffer[i];
            extreme_search = Peak;
         }
         else
         {
            cur_high = HighMapBuffer[i];
            extreme_search = Bottom;
         }
         for(i = start + 1; i < rates_total && !IsStopped(); i++)
         {
            ZigzagPeakBuffer[i]   = 0.0;
            ZigzagBottomBuffer[i] = 0.0;
            LowMapBuffer[i]       = 0.0;
            HighMapBuffer[i]      = 0.0;
         }
      }

      for(shift = start; shift < rates_total && !IsStopped(); shift++)
      {
         val = Lowest(low, InpDepth, shift);
         if(val == last_low)
            val = 0.0;
         else
         {
            last_low = val;
            if((low[shift] - val) > (InpDeviation * _Point))
               val = 0.0;
            else
            {
               for(back = InpBackstep; back >= 1; back--)
               {
                  res = LowMapBuffer[shift - back];
                  if((res != 0) && (res > val))
                     LowMapBuffer[shift - back] = 0.0;
               }
            }
         }
         if(low[shift] == val)
            LowMapBuffer[shift] = val;
         else
            LowMapBuffer[shift] = 0.0;

         val = Highest(high, InpDepth, shift);
         if(val == last_high)
            val = 0.0;
         else
         {
            last_high = val;
            if((val - high[shift]) > (InpDeviation * _Point))
               val = 0.0;
            else
            {
               for(back = InpBackstep; back >= 1; back--)
               {
                  res = HighMapBuffer[shift - back];
                  if((res != 0) && (res < val))
                     HighMapBuffer[shift - back] = 0.0;
               }
            }
         }
         if(high[shift] == val)
            HighMapBuffer[shift] = val;
         else
            HighMapBuffer[shift] = 0.0;
      }

      if(extreme_search == 0)
      {
         last_low  = 0;
         last_high = 0;
      }
      else
      {
         last_low  = cur_low;
         last_high = cur_high;
      }

      for(shift = start; shift < rates_total && !IsStopped(); shift++)
      {
         res = 0.0;
         switch(extreme_search)
         {
            case Extremum:
               if(last_low == 0 && last_high == 0)
               {
                  if(HighMapBuffer[shift] != 0)
                  {
                     last_high = high[shift];
                     last_high_pos = shift;
                     extreme_search = -1;
                     ZigzagPeakBuffer[shift] = last_high;
                     ColorBuffer[shift] = 0;
                     res = 1;
                  }
                  if(LowMapBuffer[shift] != 0)
                  {
                     last_low = low[shift];
                     last_low_pos = shift;
                     extreme_search = 1;
                     ZigzagBottomBuffer[shift] = last_low;
                     ColorBuffer[shift] = 1;
                     res = 1;
                  }
               }
               break;
            case Peak:
               if(LowMapBuffer[shift] != 0.0 && LowMapBuffer[shift] < last_low &&
                  HighMapBuffer[shift] == 0.0)
               {
                  ZigzagBottomBuffer[last_low_pos] = 0.0;
                  last_low_pos = shift;
                  last_low = LowMapBuffer[shift];
                  ZigzagBottomBuffer[shift] = last_low;
                  ColorBuffer[shift] = 1;
                  res = 1;
               }
               if(HighMapBuffer[shift] != 0.0 && LowMapBuffer[shift] == 0.0)
               {
                  last_high = HighMapBuffer[shift];
                  last_high_pos = shift;
                  ZigzagPeakBuffer[shift] = last_high;
                  ColorBuffer[shift] = 0;
                  extreme_search = Bottom;
                  res = 1;
               }
               break;
            case Bottom:
               if(HighMapBuffer[shift] != 0.0 &&
                  HighMapBuffer[shift] > last_high &&
                  LowMapBuffer[shift] == 0.0)
               {
                  ZigzagPeakBuffer[last_high_pos] = 0.0;
                  last_high_pos = shift;
                  last_high = HighMapBuffer[shift];
                  ZigzagPeakBuffer[shift] = last_high;
                  ColorBuffer[shift] = 0;
               }
               if(LowMapBuffer[shift] != 0.0 && HighMapBuffer[shift] == 0.0)
               {
                  last_low = LowMapBuffer[shift];
                  last_low_pos = shift;
                  ZigzagBottomBuffer[shift] = last_low;
                  ColorBuffer[shift] = 1;
                  extreme_search = Peak;
               }
               break;
            default:
               return rates_total;
         }
      }

      return rates_total;
   }
};

CSampleZigZagIndicator *g_indicator = NULL;

//+------------------------------------------------------------------+
//| Custom indicator initialization function                           |
//+------------------------------------------------------------------+
int OnInit()
{
   //--- MQL4-style buffer registration (2-arg SetIndexBuffer)
   SetIndexBuffer(0, ZigzagPeakBuffer);
   SetIndexBuffer(1, ZigzagBottomBuffer);
   SetIndexBuffer(2, ColorBuffer);
   SetIndexBuffer(3, HighMapBuffer);
   SetIndexBuffer(4, LowMapBuffer);

   //--- MQL4-style drawing configuration
   SetIndexStyle(0, DRAW_ZIGZAG, STYLE_SOLID, 1, clrDodgerBlue);
   SetIndexStyle(1, DRAW_ZIGZAG, STYLE_SOLID, 1, clrRed);
   SetIndexStyle(2, DRAW_NONE);
   SetIndexStyle(3, DRAW_NONE);
   SetIndexStyle(4, DRAW_NONE);

   SetIndexEmptyValue(0, 0.0);
   SetIndexEmptyValue(1, 0.0);

   IndicatorDigits(Digits);
   string short_name = StringFormat("SampleTMRZigZag(%d,%d,%d)", InpDepth, InpDeviation, InpBackstep);
   IndicatorShortName(short_name);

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
//| Custom indicator deinitialization function                         |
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
//| Custom indicator iteration function                               |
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
//| Timer — SDK heartbeat                                             |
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
//| Chart event — SDK events (termination, token refresh, etc.)        |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(CheckPointer(g_indicator) != POINTER_INVALID)
      g_indicator.on_chart_event(id, lparam, dparam, sparam);
}

//+------------------------------------------------------------------+
