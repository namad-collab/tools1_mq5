//+------------------------------------------------------------------+
//| TradingViewDrawingTools_DIAGNOSTIC.mq5                           |
//| Diagnostic build: no toolbar, timer, or mouse-move events.       |
//| Use chart focus + R, then click the chart to draw one horizontal  |
//| line. This file is separate; the normal indicator is unchanged.  |
//+------------------------------------------------------------------+
#include <Trade/Trade.mqh>
CTrade g_trade;

#property copyright "OpenAI"
#property version "2.20"
#property indicator_chart_window
#property indicator_plots 0
#property description "Minimal drawing tool with configurable keyboard shortcuts and toggleable RSI/MACD panes"

input group "Label"
input int InpLabelFontSize=9;
input string InpLabelFont="Arial";
input int InpLabelOffsetPoints=80;

input group "M1"
input int InpM1Bars=40;
input color InpM1Color=clrGold;
input int InpM1Width=2;
input group "M5"
input int InpM5Bars=40;
input color InpM5Color=clrDeepSkyBlue;
input int InpM5Width=2;
input group "M15"
input int InpM15Bars=50;
input color InpM15Color=clrLimeGreen;
input int InpM15Width=2;
input group "M30"
input int InpM30Bars=60;
input color InpM30Color=clrOrange;
input int InpM30Width=2;
input group "H1"
input int InpH1Bars=80;
input color InpH1Color=clrMagenta;
input int InpH1Width=2;
input group "H4"
input int InpH4Bars=100;
input color InpH4Color=clrTomato;
input int InpH4Width=2;
input group "D1"
input int InpD1Bars=120;
input color InpD1Color=clrAqua;
input int InpD1Width=2;
input group "W1 / MN1 / Other"
input int InpHigherBars=120;
input color InpHigherColor=clrWhite;
input int InpHigherWidth=2;


string PREFIX="TVHLINE_DIAG_";
bool g_active=false;
bool g_rr_active=false;
bool g_rr_dragging=false;
bool g_rr_cleanup=false;
string g_rr_selected_base="";
double g_rr_last_stop_price=0.0;
double g_rr_last_half_price=0.0;
datetime g_rr_last_half_time=0;
bool g_rr_dragging_half=false;
string g_rr_group_objects[];
struct RRAlertLineCache
{
   string name;
   string base;
   int level;
   double price;
};

struct RRAlertGroupCache
{
   string base;
   double entry;
   double stop;
   int levels;
};

RRAlertLineCache g_rr_alert_lines[];
RRAlertGroupCache g_rr_alert_groups[];
string g_rr_alerted_lines[];
// RR group bases already scheduled for full deletion. Names are unique per drawing.
string g_rr_deleted_groups[];
double g_rr_previous_bid=0.0;
double g_rr_previous_ask=0.0;
string g_rr_sound_queue[];
bool g_rr_sound_timer_active=false;
bool g_mouse_move_original=false;
bool g_mouse_scroll_original=true;
bool g_mouse_scroll_locked=false;
bool g_keyboard_control_original=true;
bool g_keyboard_control_locked=false;
int g_rr_start_x=0, g_rr_start_y=0;
datetime g_rr_entry_time=0;
double g_rr_entry_price=0.0;
int g_seq=0;
string g_rr_config_base="";
int g_rr_config_levels=3;
string g_rr_latest_base="";
bool g_bookmark_active=false;
string g_bookmark_cursor="";
string BOOKMARK_PREFIX="TVBOOKMARK_";
string BOOKMARK_END="__TVBOOKMARK_END__";

int g_rsi_window=-1, g_macd_window=-1;
int g_rsi_original_height=0, g_macd_original_height=0;
bool g_rsi_found=false, g_macd_found=false;
bool g_rsi_visible=false, g_macd_visible=false;

input group "Keyboard Shortcuts"
input string InpDrawKey="R";
input string InpMACDKey="A";
input string InpRSIKey="Z";
input string InpRiskRewardKey="Q";
input string InpBookmarkKey="B";
input string InpBookmarkPreviousKey="S";
input string InpBookmarkNextKey="D";
input string InpHelpKey="H";

enum ENUM_RR_RISK_MODE
{
   RR_RISK_PERCENT, // Risk as a percentage of account equity
   RR_RISK_MONEY    // Fixed risk amount in account currency
};
input group "Position Size"
input ENUM_RR_RISK_MODE InpRiskMode=RR_RISK_PERCENT;
input double InpRiskPercent=0.5;
input double InpRiskMoney=5.0;

input group "Risk / Reward"
input int InpRRLevels=3;
input color InpRiskColor=clrTomato;
input color InpRewardColor=clrMediumSeaGreen;
input color InpEntryColor=clrDodgerBlue;
input color InpRiskBackgroundColor=clrDeepPink;
input color InpRewardBackgroundColor=clrLimeGreen;
input bool InpRRShowBackground=true;
input ENUM_LINE_STYLE InpRRLineStyle=STYLE_SOLID;
input int InpRRLineWidth=1;
enum ENUM_RR_ALERT_SOUND
{
   RR_SOUND_ALERT,       // alert.wav
   RR_SOUND_CONNECT,     // connect.wav
   RR_SOUND_DISCONNECT,  // disconnect.wav
   RR_SOUND_EMAIL,       // email.wav
   RR_SOUND_EXPERT,      // expert.wav
   RR_SOUND_NEWS,        // news.wav
   RR_SOUND_OK,          // ok.wav
   RR_SOUND_OK2,         // ok2.wav
   RR_SOUND_REQUEST,     // request.wav
   RR_SOUND_STOPS,       // stops.wav
   RR_SOUND_TIMEOUT,     // timeout.wav
   RR_SOUND_WAIT         // wait.wav
};

input group "Risk / Reward Alerts"
input bool InpEnableRRAlerts=true;
input ENUM_RR_ALERT_SOUND InpSLAlertSound=RR_SOUND_ALERT;
input ENUM_RR_ALERT_SOUND InpTPAlertSound=RR_SOUND_ALERT;
input ENUM_RR_ALERT_SOUND InpSpecialTPAlertSound=RR_SOUND_EXPERT;
input int InpSLAlertRepeats=3;
input int InpTPAlertRepeats=2;
input int InpSpecialTPAlertRepeats=5;
input int InpAlertRepeatIntervalMs=650;

input group "Indicator Panel Heights"
input int InpRSIPanelHeight=130;
input int InpMACDPanelHeight=140;

ushort NormalizeKey(string key)
{
   if(StringLen(key)<1)return 0;
   ushort c=StringGetCharacter(key,0);
   if(c>=97 && c<=122)c-=32;
   return c;
}
bool KeyPressed(long key_code,string configured_key)
{
   return (key_code==NormalizeKey(configured_key));
}
bool IsRSIName(string name)
{
   string n=name;
   StringToUpper(n);
   return (StringFind(n,"RSI")>=0 || StringFind(n,"RELATIVE STRENGTH")>=0);
}
bool IsMACDName(string name)
{
   string n=name;
   StringToUpper(n);
   return (StringFind(n,"MACD")>=0 || StringFind(n,"MOVING AVERAGE CONVERGENCE")>=0);
}
void FindIndicatorWindows()
{
   g_rsi_window=-1; g_macd_window=-1;
   g_rsi_found=false; g_macd_found=false;
   int total=(int)ChartGetInteger(0,CHART_WINDOWS_TOTAL);
   for(int w=1; w<total; w++)
   {
      int count=ChartIndicatorsTotal(0,w);
      for(int i=0; i<count; i++)
      {
         string name=ChartIndicatorName(0,w,i);
         if(!g_rsi_found && IsRSIName(name))
         {
            g_rsi_window=w;
            g_rsi_original_height=(int)ChartGetInteger(0,CHART_HEIGHT_IN_PIXELS,w);
            g_rsi_found=true;
         }
         if(!g_macd_found && IsMACDName(name))
         {
            g_macd_window=w;
            g_macd_original_height=(int)ChartGetInteger(0,CHART_HEIGHT_IN_PIXELS,w);
            g_macd_found=true;
         }
      }
   }
}
void SetPaneHeight(int window,int height)
{
   if(window<1 || height<1)return;
   ChartSetInteger(0,CHART_HEIGHT_IN_PIXELS,window,height);
}
void HideRSI()
{
   if(g_rsi_found) SetPaneHeight(g_rsi_window,1);
   g_rsi_visible=false;
}
void HideMACD()
{
   if(g_macd_found) SetPaneHeight(g_macd_window,1);
   g_macd_visible=false;
}
void ToggleMACD()
{
   if(!g_macd_found)
   {
      Print("DrawingTools: MACD indicator pane not found. Add MACD in a separate subwindow first.");
      return;
   }
   if(g_macd_visible) HideMACD();
   else
   {
      SetPaneHeight(g_macd_window,(int)MathMax(50,InpMACDPanelHeight));
      g_macd_visible=true;
   }
   ChartRedraw(0);
}
void ToggleRSI()
{
   if(!g_rsi_found)
   {
      Print("DrawingTools: RSI indicator pane not found. Add RSI in a separate subwindow first.");
      return;
   }
   if(g_rsi_visible) HideRSI();
   else
   {
      SetPaneHeight(g_rsi_window,(int)MathMax(50,InpRSIPanelHeight));
      g_rsi_visible=true;
   }
   ChartRedraw(0);
}

string TFName(ENUM_TIMEFRAMES tf)
{
 switch(tf) {
 case PERIOD_M1:return "M1"; case PERIOD_M2:return "M2"; case PERIOD_M3:return "M3";
 case PERIOD_M4:return "M4"; case PERIOD_M5:return "M5"; case PERIOD_M6:return "M6";
 case PERIOD_M10:return "M10"; case PERIOD_M12:return "M12"; case PERIOD_M15:return "M15";
 case PERIOD_M20:return "M20"; case PERIOD_M30:return "M30"; case PERIOD_H1:return "H1";
 case PERIOD_H2:return "H2"; case PERIOD_H3:return "H3"; case PERIOD_H4:return "H4";
 case PERIOD_H6:return "H6"; case PERIOD_H8:return "H8"; case PERIOD_H12:return "H12";
 case PERIOD_D1:return "D1"; case PERIOD_W1:return "W1"; case PERIOD_MN1:return "MN1";
 }
 return EnumToString(tf);
}
int TFLength(ENUM_TIMEFRAMES tf)
{
 switch(tf) {
 case PERIOD_M1:return InpM1Bars; case PERIOD_M5:return InpM5Bars;
 case PERIOD_M15:return InpM15Bars; case PERIOD_M30:return InpM30Bars;
 case PERIOD_H1:return InpH1Bars; case PERIOD_H4:return InpH4Bars;
 case PERIOD_D1:return InpD1Bars;
 }
 return InpHigherBars;
}
color TFColor(ENUM_TIMEFRAMES tf)
{
 switch(tf) {
 case PERIOD_M1:return InpM1Color; case PERIOD_M5:return InpM5Color;
 case PERIOD_M15:return InpM15Color; case PERIOD_M30:return InpM30Color;
 case PERIOD_H1:return InpH1Color; case PERIOD_H4:return InpH4Color;
 case PERIOD_D1:return InpD1Color;
 }
 return InpHigherColor;
}
int TFWidth(ENUM_TIMEFRAMES tf)
{
 int w=InpHigherWidth;
 switch(tf) {
 case PERIOD_M1:w=InpM1Width;break; case PERIOD_M5:w=InpM5Width;break;
 case PERIOD_M15:w=InpM15Width;break; case PERIOD_M30:w=InpM30Width;break;
 case PERIOD_H1:w=InpH1Width;break; case PERIOD_H4:w=InpH4Width;break;
 case PERIOD_D1:w=InpD1Width;break;
 }
 return (int)MathMax(1,MathMin(5,w));
}
void SetMouseMoveTracking(bool enabled)
{
   ChartSetInteger(0,CHART_EVENT_MOUSE_MOVE,(enabled || g_mouse_move_original));
}
void SetRRChartLock(bool locked)
{
   if(locked)
   {
      if(!g_mouse_scroll_locked)
      {
         g_mouse_scroll_original=(bool)ChartGetInteger(0,CHART_MOUSE_SCROLL);
         g_mouse_scroll_locked=true;
      }
      if(!g_keyboard_control_locked)
      {
         g_keyboard_control_original=(bool)ChartGetInteger(0,CHART_KEYBOARD_CONTROL);
         g_keyboard_control_locked=true;
      }
      // Lock mouse panning while drawing, but keep chart keyboard
      // events enabled so configured shortcuts (including H for Help)
      // continue to reach OnChartEvent.
      ChartSetInteger(0,CHART_MOUSE_SCROLL,false);
   }
   else
   {
      if(g_mouse_scroll_locked)
      {
         ChartSetInteger(0,CHART_MOUSE_SCROLL,g_mouse_scroll_original);
         g_mouse_scroll_locked=false;
      }
      if(g_keyboard_control_locked)
      {
         ChartSetInteger(0,CHART_KEYBOARD_CONTROL,g_keyboard_control_original);
         g_keyboard_control_locked=false;
      }
   }
}
bool ConvertXY(int x,int y,datetime &t,double &price)
{
   int sub=0;
   return ChartXYToTimePrice(0,x,y,sub,t,price);
}
void CreateRRLine(string name,datetime t1,datetime t2,double price,color clr,int width,bool selectable=false)
{
   if(!ObjectCreate(0,name,OBJ_TREND,0,t1,price,t2,price)) return;
   ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,false);
   ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,false);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,width);
   ObjectSetInteger(0,name,OBJPROP_STYLE,InpRRLineStyle);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,selectable);
   ObjectSetInteger(0,name,OBJPROP_SELECTED,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,false);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
}
void CreateRRLabel(string name,string caption,datetime t,double price,color clr)
{
   if(!ObjectCreate(0,name,OBJ_TEXT,0,t,price)) return;
   ObjectSetString(0,name,OBJPROP_TEXT,caption);
   ObjectSetString(0,name,OBJPROP_FONT,InpLabelFont);
   int label_font_size=InpLabelFontSize;
   if(EndsWith(name,"_ENTRY_TXT")) label_font_size+=2;
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,label_font_size);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
   ObjectSetInteger(0,name,OBJPROP_ANCHOR,ANCHOR_LEFT);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,false);
}
void CreateRRBackground(string name,datetime t1,double p1,datetime t2,double p2,color clr)
{
   if(!InpRRShowBackground) return;
   if(!ObjectCreate(0,name,OBJ_RECTANGLE,0,t1,p1,t2,p2)) return;
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
   ObjectSetInteger(0,name,OBJPROP_STYLE,STYLE_SOLID);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,1);
   ObjectSetInteger(0,name,OBJPROP_FILL,true);
   ObjectSetInteger(0,name,OBJPROP_BACK,true);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_SELECTED,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,false);
}

string RRBaseFromName(string name)
{
   int cut=-1;
   string suffixes[6]={"_RISK","_REWARD","_ENTRY","_HALF","_SL","_TP"};
   for(int i=0;i<6;i++)
   {
      int p=StringFind(name,suffixes[i]);
      if(p>=0 && (cut<0 || p<cut)) cut=p;
   }
   if(cut<0) return "";
   return StringSubstr(name,0,cut);
}
bool RRGroupDeletionStarted(string base)
{
   for(int i=0;i<ArraySize(g_rr_deleted_groups);i++)
      if(g_rr_deleted_groups[i]==base) return true;
   return false;
}
void DeleteRRGroup(string any_name)
{
   if(g_rr_cleanup) return;
   string base=RRBaseFromName(any_name);
   if(base=="" || RRGroupDeletionStarted(base)) return;

   int n=ArraySize(g_rr_deleted_groups);
   ArrayResize(g_rr_deleted_groups,n+1);
   g_rr_deleted_groups[n]=base;

   if(g_rr_config_base==base) HideRRConfigPanel();
   if(g_rr_latest_base==base) g_rr_latest_base="";
   g_rr_cleanup=true;
   ObjectsDeleteAll(0,base+"_");
   g_rr_cleanup=false;
   if(g_rr_latest_base=="") g_rr_latest_base=LatestRRGroupOnChart();
   RefreshRRAlertLines();
   ChartRedraw(0);
}

bool EndsWith(string value,string suffix)
{
   int lv=StringLen(value), ls=StringLen(suffix);
   if(lv<ls) return false;
   return (StringSubstr(value,lv-ls)==suffix);
}
int RRAlertLevel(string name)
{
   if(EndsWith(name,"_RISK")) return -1;
   int pos=StringFind(name,"_TP");
   if(pos<0) return 0;
   string tail=StringSubstr(name,pos+3);
   if(StringLen(tail)<1) return 0;
   for(int i=0;i<StringLen(tail);i++)
   {
      ushort ch=StringGetCharacter(tail,i);
      if(ch<'0' || ch>'9') return 0;
   }
   return (int)StringToInteger(tail);
}
string RRAlertSoundFile(ENUM_RR_ALERT_SOUND sound)
{
   switch(sound)
   {
      case RR_SOUND_CONNECT:    return "connect.wav";
      case RR_SOUND_DISCONNECT: return "disconnect.wav";
      case RR_SOUND_EMAIL:      return "email.wav";
      case RR_SOUND_EXPERT:     return "expert.wav";
      case RR_SOUND_NEWS:       return "news.wav";
      case RR_SOUND_OK:         return "ok.wav";
      case RR_SOUND_OK2:        return "ok2.wav";
      case RR_SOUND_REQUEST:    return "request.wav";
      case RR_SOUND_STOPS:      return "stops.wav";
      case RR_SOUND_TIMEOUT:    return "timeout.wav";
      case RR_SOUND_WAIT:       return "wait.wav";
      case RR_SOUND_ALERT:
      default:                  return "alert.wav";
   }
}

// This is the only full chart-object scan for alerts. It runs when RR
// objects are created, changed, deleted, or their target count is applied.
void RefreshRRAlertLines()
{
   ArrayResize(g_rr_alert_lines,0);
   ArrayResize(g_rr_alert_groups,0);

   int total=ObjectsTotal(0,-1,-1);
   for(int i=0;i<total;i++)
   {
      string name=ObjectName(0,i,-1,-1);
      if(StringFind(name,"TVRR_DIAG_")!=0) continue;

      int level=RRAlertLevel(name);
      if(level==0) continue;

      string base=RRBaseFromName(name);
      if(base=="") continue;

      int group_index=-1;
      for(int j=0;j<ArraySize(g_rr_alert_groups);j++)
      {
         if(g_rr_alert_groups[j].base==base)
         {
            group_index=j;
            break;
         }
      }

      if(group_index<0)
      {
         string entry_name=base+"_ENTRY";
         string stop_name=base+"_RISK";
         if(ObjectFind(0,entry_name)<0 || ObjectFind(0,stop_name)<0) continue;

         group_index=ArraySize(g_rr_alert_groups);
         ArrayResize(g_rr_alert_groups,group_index+1);
         g_rr_alert_groups[group_index].base=base;
         g_rr_alert_groups[group_index].entry=ObjectGetDouble(0,entry_name,OBJPROP_PRICE,0);
         g_rr_alert_groups[group_index].stop=ObjectGetDouble(0,stop_name,OBJPROP_PRICE,0);
         g_rr_alert_groups[group_index].levels=RRGroupLevels(base);
      }

      // Hidden TP levels above the selected target count must not alert.
      if(level>0 && level>g_rr_alert_groups[group_index].levels) continue;

      int n=ArraySize(g_rr_alert_lines);
      ArrayResize(g_rr_alert_lines,n+1);
      g_rr_alert_lines[n].name=name;
      g_rr_alert_lines[n].base=base;
      g_rr_alert_lines[n].level=level;
      g_rr_alert_lines[n].price=ObjectGetDouble(0,name,OBJPROP_PRICE,0);
   }
}
bool RRAlertAlreadyPlayed(string name)
{
   for(int i=0;i<ArraySize(g_rr_alerted_lines);i++)
      if(g_rr_alerted_lines[i]==name) return true;
   return false;
}
void MarkRRAlertPlayed(string name)
{
   int n=ArraySize(g_rr_alerted_lines);
   ArrayResize(g_rr_alerted_lines,n+1);
   g_rr_alerted_lines[n]=name;
}
bool PlayRRAlertSound(string sound_file)
{
   if(sound_file=="") return false;
   bool ok=PlaySound(sound_file);
   if(!ok) Print("DrawingTools RR alert: PlaySound failed for '",sound_file,
                 "'. Check the file in MQL5\\Sounds or use a standard WAV filename.");
   return ok;
}
void QueueRRSound(string sound_file,int repeats)
{
   if(sound_file=="" || repeats<=0) return;
   int old_size=ArraySize(g_rr_sound_queue);
   ArrayResize(g_rr_sound_queue,old_size+repeats);
   for(int i=0;i<repeats;i++)
      g_rr_sound_queue[old_size+i]=sound_file;

   if(!g_rr_sound_timer_active && ArraySize(g_rr_sound_queue)>0)
   {
      PlayRRAlertSound(g_rr_sound_queue[0]);
      for(int i=1;i<ArraySize(g_rr_sound_queue);i++)
         g_rr_sound_queue[i-1]=g_rr_sound_queue[i];
      ArrayResize(g_rr_sound_queue,ArraySize(g_rr_sound_queue)-1);
      g_rr_sound_timer_active=EventSetMillisecondTimer((int)MathMax(200,InpAlertRepeatIntervalMs));
      if(!g_rr_sound_timer_active)
         g_rr_sound_timer_active=EventSetTimer(1);
      if(!g_rr_sound_timer_active)
      {
         Print("DrawingTools RR alert: timer could not be started; remaining sound repeats cancelled.");
         ArrayResize(g_rr_sound_queue,0);
      }
   }
}

string LatestRRGroupOnChart()
{
   string best="";
   long best_time=-1;
   int best_seq=-1;
   string prefix="TVRR_DIAG_"+IntegerToString((int)ChartID())+"_";
   int total=ObjectsTotal(0,-1,-1);
   for(int i=0;i<total;i++)
   {
      string name=ObjectName(0,i,-1,-1);
      if(StringFind(name,prefix)!=0 || !EndsWith(name,"_ENTRY")) continue;
      string rest=StringSubstr(name,StringLen(prefix));
      int p1=StringFind(rest,"_");
      if(p1<0) continue;
      long stamp=StringToInteger(StringSubstr(rest,0,p1));
      string tail=StringSubstr(rest,p1+1);
      int p2=StringFind(tail,"_");
      if(p2<0) continue;
      int seq=(int)StringToInteger(StringSubstr(tail,0,p2));
      if(stamp>best_time || (stamp==best_time && seq>best_seq))
      {
         best_time=stamp; best_seq=seq;
         best=StringSubstr(name,0,StringLen(name)-6);
      }
   }
   return best;
}
int GetSymbolFloatingPL(double &net_pl)
{
   net_pl=0.0;
   int count=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0) continue;
      if(PositionGetString(POSITION_SYMBOL)!=_Symbol) continue;
      net_pl+=PositionGetDouble(POSITION_PROFIT)+PositionGetDouble(POSITION_SWAP);
      count++;
   }
   return count;
}
void SetRRTextObject(string name,string caption,datetime t,double price,color clr)
{
   if(ObjectFind(0,name)<0)
   {
      if(!ObjectCreate(0,name,OBJ_TEXT,0,t,price)) return;
      ObjectSetString(0,name,OBJPROP_FONT,InpLabelFont);
      ObjectSetInteger(0,name,OBJPROP_FONTSIZE,InpLabelFontSize);
      ObjectSetInteger(0,name,OBJPROP_ANCHOR,ANCHOR_LEFT);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,true);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,false);
      ObjectSetInteger(0,name,OBJPROP_BACK,false);
   }
   ObjectSetInteger(0,name,OBJPROP_ZORDER,(EndsWith(name,"_CLOSE_X") ? 1000 : 500));
   if(EndsWith(name,"_CLOSE_X"))
   {
      ObjectSetInteger(0,name,OBJPROP_FONTSIZE,32);
      ObjectSetString(0,name,OBJPROP_FONT,"Arial");
      ObjectSetInteger(0,name,OBJPROP_ANCHOR,ANCHOR_CENTER);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,true);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,false);
      ObjectSetInteger(0,name,OBJPROP_BACK,false);
   }
   else if(EndsWith(name,"_PL_TXT"))
   {
      ObjectSetInteger(0,name,OBJPROP_FONTSIZE,(int)MathMax(10,InpLabelFontSize+4));
      ObjectSetString(0,name,OBJPROP_FONT,"Arial");
   }
   ObjectMove(0,name,0,t,price);
   ObjectSetString(0,name,OBJPROP_TEXT,caption);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
}
void UpdateRRFloatingPL()
{
   if(g_rr_latest_base=="" || ObjectFind(0,g_rr_latest_base+"_ENTRY")<0)
      g_rr_latest_base=LatestRRGroupOnChart();
   string base=g_rr_latest_base;
   if(base=="") return;
   string pl_name=base+"_PL_TXT", close_name=base+"_CLOSE_X";
   double net_pl=0.0;
   int positions=GetSymbolFloatingPL(net_pl);
   if(positions<=0)
   {
      if(ObjectFind(0,pl_name)>=0) ObjectDelete(0,pl_name);
      if(ObjectFind(0,close_name)>=0) ObjectDelete(0,close_name);
      return;
   }
   string entry_name=base+"_ENTRY";
   datetime t=(datetime)ObjectGetInteger(0,entry_name,OBJPROP_TIME,1);
   double price=ObjectGetDouble(0,entry_name,OBJPROP_PRICE,0);
   int sec=PeriodSeconds((ENUM_TIMEFRAMES)_Period);
   if(sec<=0) sec=60;
   color pl_color=(net_pl>=0.0 ? clrLimeGreen : clrTomato);
   string amount=(net_pl>=0.0 ? "+" : "")+DoubleToString(net_pl,2);
   // Separate volume, P/L and close controls vertically so their captions never overlap.
   double label_gap=MathMax(_Point*100.0,SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE)*10.0);
   SetRRTextObject(pl_name,"("+amount+")",t+(datetime)(sec*2),price-label_gap,pl_color);
   // Keep the close control beside the P/L, not several bars away; give it top click priority.
   SetRRTextObject(close_name,"×",t+(datetime)(sec*3),price+label_gap,clrTomato);
}
string FindCloseControlAtXY(int x,int y)
{
   string prefix="TVRR_DIAG_"+IntegerToString((int)ChartID())+"_";
   int total=ObjectsTotal(0,-1,-1);
   for(int i=0;i<total;i++)
   {
      string name=ObjectName(0,i,-1,-1);
      if(StringFind(name,prefix)!=0 || !EndsWith(name,"_CLOSE_X")) continue;
      datetime when=(datetime)ObjectGetInteger(0,name,OBJPROP_TIME,0);
      double price=ObjectGetDouble(0,name,OBJPROP_PRICE,0);
      int object_x=0,object_y=0;
      if(!ChartTimePriceToXY(0,0,when,price,object_x,object_y)) continue;
      // Use a generous hit area around the visible close glyph.
      if(MathAbs(x-object_x)<=24 && MathAbs(y-object_y)<=24)
         return StringSubstr(name,0,StringLen(name)-StringLen("_CLOSE_X"));
   }
   return "";
}
void CloseCurrentSymbolPositions()
{
   double net_pl=0.0;
   int count=GetSymbolFloatingPL(net_pl);
   if(count<=0)
   {
      Print("DrawingTools: close handler reached, but no open positions were found for chart symbol ",
            _Symbol,". Terminal PositionsTotal()=",PositionsTotal(),
            ". Check that the open position belongs to this exact symbol.");
      return;
   }

   string question="Close all "+IntegerToString(count)+" open position(s) for "+_Symbol+"?";
   Print("DrawingTools: showing close confirmation for ",count,
         " position(s) on ",_Symbol,".");
   int answer=MessageBox(question,"Confirm close positions",MB_YESNO|MB_ICONWARNING);
   Print("DrawingTools: close confirmation returned ",answer,
         " (IDYES=",IDYES,", IDNO=",IDNO,").");
   if(answer!=IDYES) return;

   g_trade.SetAsyncMode(false);
   int closed=0;
   int attempted=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0 || !PositionSelectByTicket(ticket)) continue;
      string position_symbol=PositionGetString(POSITION_SYMBOL);
      if(position_symbol!=_Symbol) continue;

      attempted++;
      ResetLastError();
      if(g_trade.PositionClose(ticket)) closed++;
      else Print("DrawingTools: failed to close position #",ticket,
                 " for ",position_symbol,". Retcode=",g_trade.ResultRetcode(),
                 " ",g_trade.ResultRetcodeDescription(),
                 ". LastError=",GetLastError());
   }
   Print("DrawingTools: close request completed for ",_Symbol,
         ". Successfully closed: ",closed,"/",attempted,
         " (initially detected: ",count,").");
   UpdateRRFloatingPL();
}
void AddPriceBookmark(datetime when)
{
   g_seq++;
   string name=BOOKMARK_PREFIX+IntegerToString((int)ChartID())+"_"+
               IntegerToString((int)TimeLocal())+"_"+IntegerToString(g_seq);
   if(!ObjectCreate(0,name,OBJ_VLINE,0,when,0.0)) return;
   ENUM_TIMEFRAMES tf=(ENUM_TIMEFRAMES)_Period;
   color clr=TFColor(tf);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,2);
   ObjectSetInteger(0,name,OBJPROP_STYLE,STYLE_DASH);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,true);
   ObjectSetInteger(0,name,OBJPROP_SELECTED,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,false);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   string label=name+"_TXT";
   double top=ChartGetDouble(0,CHART_PRICE_MAX,0);
   if(!ObjectCreate(0,label,OBJ_TEXT,0,when,top)) return;
   ObjectSetString(0,label,OBJPROP_TEXT,TFName(tf));
   ObjectSetString(0,label,OBJPROP_FONT,InpLabelFont);
   ObjectSetInteger(0,label,OBJPROP_FONTSIZE,InpLabelFontSize);
   ObjectSetInteger(0,label,OBJPROP_COLOR,clr);
   ObjectSetInteger(0,label,OBJPROP_ANCHOR,ANCHOR_LEFT_UPPER);
   ObjectSetInteger(0,label,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,label,OBJPROP_HIDDEN,false);
   g_bookmark_cursor=name;
   g_bookmark_active=false;
   ChartRedraw(0);
}
void NavigateToBookmark(string name)
{
   if(ObjectFind(0,name)<0) return;
   datetime when=(datetime)ObjectGetInteger(0,name,OBJPROP_TIME,0);
   int shift=iBarShift(_Symbol,(ENUM_TIMEFRAMES)_Period,when,false);
   if(shift<0) return;
   int bars=Bars(_Symbol,(ENUM_TIMEFRAMES)_Period);
   int visible=(int)ChartGetInteger(0,CHART_VISIBLE_BARS);
   int first=(int)MathMax(0,bars-1-shift-visible/2);
   ChartSetInteger(0,CHART_AUTOSCROLL,false);
   ChartNavigate(0,CHART_BEGIN,first);
   g_bookmark_cursor=name;
   ChartRedraw(0);
}
void NavigateBookmark(int direction)
{
   string names[];
   datetime times[];
   int total=ObjectsTotal(0,-1,-1);
   for(int i=0;i<total;i++)
   {
      string name=ObjectName(0,i,-1,-1);
      if(StringFind(name,BOOKMARK_PREFIX)!=0 || EndsWith(name,"_TXT")) continue;
      int n=ArraySize(names);
      ArrayResize(names,n+1); ArrayResize(times,n+1);
      names[n]=name;
      times[n]=(datetime)ObjectGetInteger(0,name,OBJPROP_TIME,0);
   }
   int count=ArraySize(names);
   for(int i=0;i<count-1;i++)
      for(int j=i+1;j<count;j++)
         if(times[j]<times[i])
         {
            datetime tt=times[i]; times[i]=times[j]; times[j]=tt;
            string nn=names[i]; names[i]=names[j]; names[j]=nn;
         }

   // The chart end is a virtual bookmark: it is navigable but has no line or label.
   int current=count;
   for(int i=0;i<count;i++)
      if(names[i]==g_bookmark_cursor) { current=i; break; }
   int total_items=count+1;
   int target=(current+direction+total_items)%total_items;
   if(target==count)
   {
      ChartSetInteger(0,CHART_AUTOSCROLL,true);
      ChartNavigate(0,CHART_END,0);
      g_bookmark_cursor=BOOKMARK_END;
      ChartRedraw(0);
      return;
   }
   NavigateToBookmark(names[target]);
}

void OnTimer()
{
   double symbol_pl=0.0;
   int open_symbol_positions=GetSymbolFloatingPL(symbol_pl);
   if(open_symbol_positions<=0)
      ArrayResize(g_rr_sound_queue,0);
   else if(ArraySize(g_rr_sound_queue)>0)
   {
      PlayRRAlertSound(g_rr_sound_queue[0]);
      for(int i=1;i<ArraySize(g_rr_sound_queue);i++)
         g_rr_sound_queue[i-1]=g_rr_sound_queue[i];
      ArrayResize(g_rr_sound_queue,ArraySize(g_rr_sound_queue)-1);
   }
   if(ArraySize(g_rr_sound_queue)==0) g_rr_sound_timer_active=false;
   UpdateRRFloatingPL();
}
int VolumeDigits(double step)
{
   for(int digits=0;digits<=8;digits++)
      if(MathAbs(NormalizeDouble(step,digits)-step)<1e-10) return digits;
   return 8;
}

double CalculateRRVolume(double entry,double stop)
{
   double distance=MathAbs(entry-stop);
   if(entry<=0.0 || stop<=0.0 || distance<=_Point*0.1) return 0.0;

   double risk_money=0.0;
   if(InpRiskMode==RR_RISK_PERCENT)
      risk_money=AccountInfoDouble(ACCOUNT_EQUITY)*MathMax(0.0,InpRiskPercent)/100.0;
   else
      risk_money=MathMax(0.0,InpRiskMoney);
   if(risk_money<=0.0) return 0.0;

   ENUM_ORDER_TYPE order_type=(stop<entry ? ORDER_TYPE_BUY : ORDER_TYPE_SELL);
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   double min_volume=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
   double max_volume=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MAX);
   if(step<=0.0 || min_volume<=0.0 || max_volume<=0.0) return 0.0;

   // Use a broker-valid reference volume, then scale its estimated loss to one lot.
   double reference_volume=min_volume;
   double reference_result=0.0;
   double loss_per_lot=0.0;
   ResetLastError();
   if(OrderCalcProfit(order_type,_Symbol,reference_volume,entry,stop,reference_result))
      loss_per_lot=MathAbs(reference_result)/reference_volume;

   // Fallback for symbols/brokers where OrderCalcProfit cannot calculate
   // a hypothetical price range. Tick value is normally in deposit currency.
   if(loss_per_lot<=0.0)
   {
      double tick_size=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);
      double tick_value=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_VALUE_LOSS);
      if(tick_value<=0.0)
         tick_value=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_VALUE);
      if(tick_size>0.0 && tick_value>0.0)
         loss_per_lot=(distance/tick_size)*tick_value;
   }
   if(loss_per_lot<=0.0)
   {
      Print("DrawingTools: Cannot calculate volume. Check symbol tick size/value and contract settings.");
      return 0.0;
   }

   // Round down so the calculated volume does not exceed the selected risk.
   double raw_volume=risk_money/loss_per_lot;
   double volume=MathFloor(raw_volume/step+1e-10)*step;
   if(volume<min_volume) return 0.0;
   volume=MathMin(volume,max_volume);
   return NormalizeDouble(volume,VolumeDigits(step));
}

void UpdateRREntryVolumeLabel(string base,double entry,double stop)
{
   string label=base+"_ENTRY_TXT";
   if(ObjectFind(0,label)<0) return;
   double volume=CalculateRRVolume(entry,stop);
   int digits=VolumeDigits(SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP));
   string caption="Entry ("+DoubleToString(volume,digits)+")";
   ObjectSetString(0,label,OBJPROP_TEXT,caption);
}

int RRGroupLevels(string base)
{
   string entry_name=base+"_ENTRY";
   if(ObjectFind(0,entry_name)<0) return (int)MathMax(1,MathMin(50,InpRRLevels));
   string tip=ObjectGetString(0,entry_name,OBJPROP_TOOLTIP);
   int pos=StringFind(tip,"RR_LEVELS=");
   if(pos<0) return (int)MathMax(1,MathMin(50,InpRRLevels));
   int count=(int)StringToInteger(StringSubstr(tip,pos+10));
   return (int)MathMax(1,MathMin(50,count));
}
void CheckRRAlerts()
{
   double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
   if(bid<=0.0 || ask<=0.0) return;
   if(g_rr_previous_bid<=0.0 || g_rr_previous_ask<=0.0)
   {
      g_rr_previous_bid=bid;
      g_rr_previous_ask=ask;
      return;
   }

   double symbol_pl=0.0;
   int open_symbol_positions=GetSymbolFloatingPL(symbol_pl);
   if(InpEnableRRAlerts && open_symbol_positions>0 && ArraySize(g_rr_alert_lines)>0)
   {
      // Alerts are restricted to the newest RR drawing only. Older drawings
      // remain visible but can never trigger sounds.
      int active_group=-1;
      for(int i=0;i<ArraySize(g_rr_alert_groups);i++)
      {
         if(g_rr_alert_groups[i].base==g_rr_latest_base)
         {
            active_group=i;
            break;
         }
      }

      if(active_group>=0)
      {
         double entry=g_rr_alert_groups[active_group].entry;
         double stop=g_rr_alert_groups[active_group].stop;
         bool is_buy=(stop<entry);
         // Buy exits are triggered against Bid; sell exits against Ask.
         double current_quote=(is_buy ? bid : ask);
         double previous_quote=(is_buy ? g_rr_previous_bid : g_rr_previous_ask);

         for(int i=0;i<ArraySize(g_rr_alert_lines);i++)
         {
            if(g_rr_alert_lines[i].base!=g_rr_alert_groups[active_group].base) continue;
            string name=g_rr_alert_lines[i].name;
            if(RRAlertAlreadyPlayed(name)) continue;

            int level=g_rr_alert_lines[i].level;
            double price=g_rr_alert_lines[i].price;
            bool crossed=false;
            if(level<0)
            {
               crossed=is_buy ? (previous_quote>price && current_quote<=price)
                              : (previous_quote<price && current_quote>=price);
            }
            else
            {
               crossed=is_buy ? (previous_quote<price && current_quote>=price)
                              : (previous_quote>price && current_quote<=price);
            }
            if(!crossed) continue;

            if(level<0)
               QueueRRSound(RRAlertSoundFile(InpSLAlertSound),(int)MathMax(1,InpSLAlertRepeats));
            else if(level==g_rr_alert_groups[active_group].levels)
               QueueRRSound(RRAlertSoundFile(InpSpecialTPAlertSound),(int)MathMax(1,InpSpecialTPAlertRepeats));
            else
               QueueRRSound(RRAlertSoundFile(InpTPAlertSound),(int)MathMax(1,InpTPAlertRepeats));
            MarkRRAlertPlayed(name);
         }
      }
   }
   g_rr_previous_bid=bid;
   g_rr_previous_ask=ask;
}
void CacheRRGroupObjects(string base)
{
   ArrayResize(g_rr_group_objects,0);
   if(base=="") return;
   string prefix=base+"_";
   int total=ObjectsTotal(0,-1,-1);
   for(int i=0;i<total;i++)
   {
      string name=ObjectName(0,i,-1,-1);
      if(StringFind(name,prefix)!=0) continue;
      int n=ArraySize(g_rr_group_objects);
      ArrayResize(g_rr_group_objects,n+1);
      g_rr_group_objects[n]=name;
   }
}
void MoveRRObject(string name,datetime t1,double p1,datetime t2,double p2)
{
   if(ObjectFind(0,name)<0) return;
   ObjectMove(0,name,0,t1,p1);
   long type=ObjectGetInteger(0,name,OBJPROP_TYPE);
   if(type==OBJ_TREND || type==OBJ_RECTANGLE)
      ObjectMove(0,name,1,t2,p2);
}
bool FindRRHandleAtCursor(const int mouse_x,const int mouse_y,string &handle_name,bool &is_half)
{
   int total=ObjectsTotal(0,-1,-1);
   int best_distance=1000000;
   string best_name="";
   bool best_half=false;

   for(int i=0;i<total;i++)
   {
      string name=ObjectName(0,i,-1,-1);
      if(StringFind(name,"TVRR_DIAG_")!=0) continue;

      bool candidate_half=EndsWith(name,"_HALF");
      bool candidate_risk=EndsWith(name,"_RISK");
      if(!candidate_half && !candidate_risk) continue;
      if(!(bool)ObjectGetInteger(0,name,OBJPROP_SELECTED)) continue;

      datetime t1=(datetime)ObjectGetInteger(0,name,OBJPROP_TIME,0);
      datetime t2=(datetime)ObjectGetInteger(0,name,OBJPROP_TIME,1);
      double price=ObjectGetDouble(0,name,OBJPROP_PRICE,0);
      int x1=0,y1=0,x2=0,y2=0;
      if(!ChartTimePriceToXY(0,0,t1,price,x1,y1)) continue;
      if(!ChartTimePriceToXY(0,0,t2,price,x2,y2)) continue;

      int left=(int)MathMin(x1,x2)-8;
      int right=(int)MathMax(x1,x2)+8;
      if(mouse_x<left || mouse_x>right) continue;

      int distance=(int)MathAbs(mouse_y-y1);
      if(distance<best_distance)
      {
         best_distance=distance;
         best_name=name;
         best_half=candidate_half;
      }
   }

   if(best_name=="" || best_distance>14) return false;
   handle_name=best_name;
   is_half=best_half;
   return true;
}
void SyncRRGroupFromMaster(string master)
{
   string base=RRBaseFromName(master);
   if(base=="") return;
   if(ObjectFind(0,master)<0) return;
   datetime t1=(datetime)ObjectGetInteger(0,master,OBJPROP_TIME,0);
   datetime t2=(datetime)ObjectGetInteger(0,master,OBJPROP_TIME,1);
   double p0=ObjectGetDouble(0,master,OBJPROP_PRICE,0);
   double p1=ObjectGetDouble(0,master,OBJPROP_PRICE,1);
   double stop=p0;
   double tol=_Point*0.1;
   // Keep the master SL edge perfectly horizontal. If one endpoint was
   // dragged, use that endpoint; if the whole line moved, use its new level.
   if(g_rr_last_stop_price>0.0)
   {
      bool p0_changed=(MathAbs(p0-g_rr_last_stop_price)>tol);
      bool p1_changed=(MathAbs(p1-g_rr_last_stop_price)>tol);
      if(p0_changed && !p1_changed) stop=p0;
      else if(p1_changed && !p0_changed) stop=p1;
      else if(p0_changed && p1_changed) stop=(p0+p1)*0.5;
      else stop=g_rr_last_stop_price;
   }
   else stop=(p0+p1)*0.5;
   if(t2<t1){datetime tmp=t1;t1=t2;t2=tmp;}
   ObjectMove(0,master,0,t1,stop);
   ObjectMove(0,master,1,t2,stop);
   g_rr_last_stop_price=stop;
   double entry=ObjectGetDouble(0,base+"_ENTRY",OBJPROP_PRICE,0);
   double risk=MathAbs(entry-stop);
   if(risk<=_Point*0.1) return;
   bool is_long=(stop<entry);
   int levels=RRGroupLevels(base);
   int group_width=(int)ObjectGetInteger(0,master,OBJPROP_WIDTH);
   group_width=(int)MathMax(1,MathMin(5,group_width));
   ObjectSetInteger(0,base+"_ENTRY",OBJPROP_WIDTH,group_width);
   MoveRRObject(base+"_ENTRY",t1,entry,t2,entry);
   MoveRRObject(base+"_ENTRY_TXT",t2,entry,t2,entry);
   MoveRRObject(base+"_SL_TXT",t2,stop,t2,stop);
   double half=(entry+stop)*0.5;
   MoveRRObject(base+"_HALF",t1,half,t2,half);
   MoveRRObject(base+"_HALF_TXT",t2,half,t2,half);
   double far_tp=entry+(is_long?1.0:-1.0)*risk*levels;
   MoveRRObject(base+"_REWARD",t1,far_tp,t2,far_tp);
   if(InpRRShowBackground)
   {
      MoveRRObject(base+"_RISK_BG",t1,entry,t2,stop);
      MoveRRObject(base+"_REWARD_BG",t1,entry,t2,far_tp);
   }
   for(int level=1;level<=levels;level++)
   {
      double tp=entry+(is_long?1.0:-1.0)*risk*level;
      string suffix="_TP"+IntegerToString(level);
      ObjectSetInteger(0,base+suffix,OBJPROP_WIDTH,group_width);
      MoveRRObject(base+suffix,t1,tp,t2,tp);
      MoveRRObject(base+suffix+"_TXT",t2,tp,t2,tp);
   }
   // Avoid forcing a full chart redraw on every mouse-move event.
}

void SyncRRGroupFromHalf(string half_line)
{
   string base=RRBaseFromName(half_line);
   if(base=="" || ObjectFind(0,half_line)<0) return;

   double current_price=ObjectGetDouble(0,half_line,OBJPROP_PRICE,0);
   datetime current_time=(datetime)ObjectGetInteger(0,half_line,OBJPROP_TIME,0);
   if(g_rr_last_half_time<=0)
   {
      g_rr_last_half_price=current_price;
      g_rr_last_half_time=current_time;
      return;
   }

   // HALF is the master handle: translate every sibling by the exact
   // horizontal (time) and vertical (price) displacement of the dragged line.
   long delta_seconds=(long)current_time-(long)g_rr_last_half_time;
   double delta_price=current_price-g_rr_last_half_price;
   if(delta_seconds==0 && MathAbs(delta_price)<=_Point*0.1) return;

   if(ArraySize(g_rr_group_objects)==0)
      CacheRRGroupObjects(base);
   for(int i=ArraySize(g_rr_group_objects)-1;i>=0;i--)
   {
      string name=g_rr_group_objects[i];
      if(name==half_line) continue;
      if(ObjectFind(0,name)<0) continue;

      long type=ObjectGetInteger(0,name,OBJPROP_TYPE);
      datetime t1=(datetime)ObjectGetInteger(0,name,OBJPROP_TIME,0);
      double p1=ObjectGetDouble(0,name,OBJPROP_PRICE,0);
      datetime t2=t1;
      double p2=p1;
      if(type==OBJ_TREND || type==OBJ_RECTANGLE)
      {
         t2=(datetime)ObjectGetInteger(0,name,OBJPROP_TIME,1);
         p2=ObjectGetDouble(0,name,OBJPROP_PRICE,1);
      }

      datetime moved_t1=(datetime)((long)t1+delta_seconds);
      datetime moved_t2=(datetime)((long)t2+delta_seconds);
      MoveRRObject(name,moved_t1,p1+delta_price,moved_t2,p2+delta_price);
   }

   g_rr_last_half_price=current_price;
   g_rr_last_half_time=current_time;
   // The terminal redraws the chart after this event; no forced redraw here.
}

void UpdateRRPreview(datetime stop_time,double stop_price)
{
   if(g_rr_entry_time<=0 || MathAbs(g_rr_entry_price-stop_price)<=_Point*0.1) return;
   datetime t1=g_rr_entry_time,t2=stop_time;
   if(t2<t1){datetime tmp=t1;t1=t2;t2=tmp;}
   if(t1==t2)
   {
      int sec=PeriodSeconds((ENUM_TIMEFRAMES)_Period); if(sec<=0)sec=60;
      t2=t1+(datetime)(sec*5);
   }
   bool is_long=(stop_price<g_rr_entry_price);
   double risk=MathAbs(g_rr_entry_price-stop_price);
   int levels=(int)MathMax(1,MathMin(50,InpRRLevels));
   double far_tp=g_rr_entry_price+(is_long?1.0:-1.0)*risk*levels;
   string p="TVRR_PREVIEW_";
   if(ObjectFind(0,p+"RISK")<0)
   {
      CreateRRBackground(p+"RISK_BG",t1,g_rr_entry_price,t2,stop_price,InpRiskBackgroundColor);
      CreateRRBackground(p+"REWARD_BG",t1,g_rr_entry_price,t2,far_tp,InpRewardBackgroundColor);
      CreateRRLine(p+"RISK",t1,t2,stop_price,InpRiskColor,InpRRLineWidth,true);
      CreateRRLine(p+"REWARD",t1,t2,far_tp,InpRewardColor,InpRRLineWidth);
      CreateRRLine(p+"ENTRY",t1,t2,g_rr_entry_price,InpEntryColor,InpRRLineWidth);
   }
   MoveRRObject(p+"RISK",t1,stop_price,t2,stop_price);
   MoveRRObject(p+"REWARD",t1,far_tp,t2,far_tp);
   MoveRRObject(p+"ENTRY",t1,g_rr_entry_price,t2,g_rr_entry_price);
   if(InpRRShowBackground)
   {
      MoveRRObject(p+"RISK_BG",t1,g_rr_entry_price,t2,stop_price);
      MoveRRObject(p+"REWARD_BG",t1,g_rr_entry_price,t2,far_tp);
   }
   for(int level=1;level<=levels;level++)
   {
      double tp=g_rr_entry_price+(is_long?1.0:-1.0)*risk*level;
      string name=p+"TP"+IntegerToString(level);
      if(ObjectFind(0,name)<0) CreateRRLine(name,t1,t2,tp,InpRewardColor,InpRRLineWidth);
      MoveRRObject(name,t1,tp,t2,tp);
   }
   ChartRedraw(0);
}

void ClearRRPreview()
{
   ObjectsDeleteAll(0,"TVRR_PREVIEW_");
}
void CreateRRConfigButton(string name,string caption,int x,int width)
{
   if(ObjectFind(0,name)>=0) ObjectDelete(0,name);
   if(!ObjectCreate(0,name,OBJ_BUTTON,0,0,0)) return;
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_LOWER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,28);
   ObjectSetInteger(0,name,OBJPROP_XSIZE,width);
   ObjectSetInteger(0,name,OBJPROP_YSIZE,22);
   ObjectSetString(0,name,OBJPROP_TEXT,caption);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,9);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,true);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,false);
   ObjectSetInteger(0,name,OBJPROP_STATE,false);
}
void UpdateRRConfigPanel()
{
   if(g_rr_config_base=="") return;
   if(ObjectFind(0,"TVRR_CFG_VALUE")>=0)
      ObjectSetString(0,"TVRR_CFG_VALUE",OBJPROP_TEXT,IntegerToString(g_rr_config_levels));
}
void ShowRRConfigPanel(string base,int levels)
{
   g_rr_config_base=base;
   g_rr_config_levels=(int)MathMax(1,MathMin(50,levels));
   CreateRRConfigButton("TVRR_CFG_MINUS","-",10,24);
   CreateRRConfigButton("TVRR_CFG_VALUE",IntegerToString(g_rr_config_levels),36,42);
   CreateRRConfigButton("TVRR_CFG_PLUS","+",80,24);
   CreateRRConfigButton("TVRR_CFG_APPLY","OK",108,38);
   ChartRedraw(0);
}
void HideRRConfigPanel()
{
   ObjectDelete(0,"TVRR_CFG_MINUS");
   ObjectDelete(0,"TVRR_CFG_VALUE");
   ObjectDelete(0,"TVRR_CFG_PLUS");
   ObjectDelete(0,"TVRR_CFG_APPLY");
   g_rr_config_base="";
   ChartRedraw(0);
}
void ApplyRRGroupLevels(string base,int levels)
{
   if(base=="" || ObjectFind(0,base+"_ENTRY")<0 || ObjectFind(0,base+"_RISK")<0) return;
   levels=(int)MathMax(1,MathMin(50,levels));
   string entry_name=base+"_ENTRY";
   datetime t1=(datetime)ObjectGetInteger(0,entry_name,OBJPROP_TIME,0);
   datetime t2=(datetime)ObjectGetInteger(0,entry_name,OBJPROP_TIME,1);
   double entry=ObjectGetDouble(0,entry_name,OBJPROP_PRICE,0);
   double stop=ObjectGetDouble(0,base+"_RISK",OBJPROP_PRICE,0);
   double risk=MathAbs(entry-stop);
   if(risk<=_Point*0.1) return;
   bool is_buy=(stop<entry);
   int width=(int)MathMax(1,MathMin(5,(int)ObjectGetInteger(0,entry_name,OBJPROP_WIDTH)));
   // Keep TP objects allocated and hide unused levels instead of deleting them.
   // This avoids asynchronous MT5 OBJECT_DELETE events during target resizing.
   for(int level=1;level<=50;level++)
   {
      string suffix="_TP"+IntegerToString(level);
      string line=base+suffix;
      string label=line+"_TXT";
      if(level<=levels)
      {
         double tp=entry+(is_buy?1.0:-1.0)*risk*level;
         if(ObjectFind(0,line)<0) CreateRRLine(line,t1,t2,tp,InpRewardColor,width,false);
         else MoveRRObject(line,t1,tp,t2,tp);
         if(ObjectFind(0,label)<0) CreateRRLabel(label,"TP"+IntegerToString(level),t2,tp,InpRewardColor);
         else MoveRRObject(label,t2,tp,t2,tp);
         if(ObjectFind(0,line)>=0) ObjectSetInteger(0,line,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
         if(ObjectFind(0,label)>=0) ObjectSetInteger(0,label,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
      }
      else
      {
         if(ObjectFind(0,line)>=0) ObjectSetInteger(0,line,OBJPROP_TIMEFRAMES,0);
         if(ObjectFind(0,label)>=0) ObjectSetInteger(0,label,OBJPROP_TIMEFRAMES,0);
      }
   }
   double far_tp=entry+(is_buy?1.0:-1.0)*risk*levels;
   MoveRRObject(base+"_REWARD",t1,far_tp,t2,far_tp);
   if(InpRRShowBackground) MoveRRObject(base+"_REWARD_BG",t1,entry,t2,far_tp);
   ObjectSetString(0,entry_name,OBJPROP_TOOLTIP,"RR_LEVELS="+IntegerToString(levels));
   ArrayResize(g_rr_alerted_lines,0);
   CacheRRGroupObjects(base);
   RefreshRRAlertLines();
   ChartRedraw(0);
}
void DrawRiskReward(datetime stop_time,double stop_price)
{
   double risk=MathAbs(g_rr_entry_price-stop_price);
   if(risk<=_Point*0.1 || g_rr_entry_time<=0) return;
   datetime t1=g_rr_entry_time,t2=stop_time;
   if(t2<t1){datetime tmp=t1;t1=t2;t2=tmp;}
   if(t2==t1)
   {
      int sec=PeriodSeconds((ENUM_TIMEFRAMES)_Period); if(sec<=0)sec=60;
      t2=t1+(datetime)(sec*10);
   }
   bool is_long=(stop_price<g_rr_entry_price);
   int levels=(int)MathMax(1,MathMin(50,InpRRLevels));
   double far_tp=g_rr_entry_price+(is_long?1.0:-1.0)*risk*levels;
   g_seq++;
   string base="TVRR_DIAG_"+IntegerToString((int)ChartID())+"_"+IntegerToString((int)TimeLocal())+"_"+IntegerToString(g_seq);
   int width=(int)MathMax(1,MathMin(5,InpRRLineWidth));
   // Background rectangles are optional and non-selectable; visible boundaries are horizontal lines only.
   CreateRRBackground(base+"_RISK_BG",t1,g_rr_entry_price,t2,stop_price,InpRiskBackgroundColor);
   CreateRRBackground(base+"_REWARD_BG",t1,g_rr_entry_price,t2,far_tp,InpRewardBackgroundColor);
   // The stop line is the single master handle for moving/resizing the group.
   CreateRRLine(base+"_RISK",t1,t2,stop_price,InpRiskColor,width,true);
   CreateRRLine(base+"_REWARD",t1,t2,far_tp,InpRewardColor,width,false);
   CreateRRLine(base+"_ENTRY",t1,t2,g_rr_entry_price,InpEntryColor,width,false);
   ObjectSetString(0,base+"_ENTRY",OBJPROP_TOOLTIP,"RR_LEVELS="+IntegerToString(levels));
   g_rr_latest_base=base;
   double initial_volume=CalculateRRVolume(g_rr_entry_price,stop_price);
   int volume_digits=VolumeDigits(SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP));
   string entry_caption="Entry ("+DoubleToString(initial_volume,volume_digits)+")";
   CreateRRLabel(base+"_ENTRY_TXT",entry_caption,t2,g_rr_entry_price,InpEntryColor);
   CreateRRLabel(base+"_SL_TXT","SL ("+DoubleToString(stop_price,_Digits)+")",t2,stop_price,InpRiskColor);
   double half_price=(g_rr_entry_price+stop_price)*0.5;
   CreateRRLine(base+"_HALF",t1,t2,half_price,clrSilver,width,true);
   CreateRRLabel(base+"_HALF_TXT","HALF",t2,half_price,clrSilver);
   for(int level=1;level<=levels;level++)
   {
      double tp=g_rr_entry_price+(is_long?1.0:-1.0)*risk*level;
      string suffix="_TP"+IntegerToString(level);
      CreateRRLine(base+suffix,t1,t2,tp,InpRewardColor,width,false);
      CreateRRLabel(base+suffix+"_TXT","TP"+IntegerToString(level),t2,tp,InpRewardColor);
   }
   CacheRRGroupObjects(base);
   RefreshRRAlertLines();
   ShowRRConfigPanel(base,levels);
   UpdateRRFloatingPL();
   ChartRedraw(0);
}

void FinishRiskReward(int x,int y)
{
   if(!g_rr_dragging) return;
   datetime stop_time; double stop_price;
   if(ConvertXY(x,y,stop_time,stop_price))
      DrawRiskReward(stop_time,stop_price);
   ClearRRPreview();
   g_rr_dragging=false;
   g_rr_active=false;
   // Mouse tracking remains enabled for live synchronization of existing RR groups.
   SetRRChartLock(false);
   ChartRedraw(0);
}
void DrawHorizontal(datetime t,double price)
{
 ENUM_TIMEFRAMES tf=(ENUM_TIMEFRAMES)_Period;
 int bars=(int)MathMax(1,MathMin(5000,TFLength(tf)));
 int sec=PeriodSeconds(tf); if(sec<=0)sec=60;
 datetime t2=t+(datetime)(sec*bars);
 g_seq++;
 string name=PREFIX+IntegerToString((int)ChartID())+"_"+IntegerToString((int)TimeLocal())+"_"+IntegerToString(g_seq);
 if(!ObjectCreate(0,name,OBJ_TREND,0,t,price,t2,price)) { return; }
 ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,false);
 ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,false);
 ObjectSetInteger(0,name,OBJPROP_COLOR,TFColor(tf));
 ObjectSetInteger(0,name,OBJPROP_WIDTH,TFWidth(tf));
 ObjectSetInteger(0,name,OBJPROP_STYLE,STYLE_SOLID);
 ObjectSetInteger(0,name,OBJPROP_SELECTABLE,true);
 ObjectSetInteger(0,name,OBJPROP_SELECTED,false);
 ObjectSetInteger(0,name,OBJPROP_HIDDEN,false);
 ObjectSetInteger(0,name,OBJPROP_BACK,false);
 ObjectSetString(0,name,OBJPROP_TOOLTIP,"Horizontal | "+TFName(tf)+" | "+IntegerToString(bars)+" bars");
 string caption=TFName(tf);
 string label=name+"_TXT";
 if(ObjectCreate(0,label,OBJ_TEXT,0,t,price+InpLabelOffsetPoints*_Point)) {
  ObjectSetString(0,label,OBJPROP_TEXT,caption);
  ObjectSetString(0,label,OBJPROP_FONT,InpLabelFont);
  ObjectSetInteger(0,label,OBJPROP_FONTSIZE,InpLabelFontSize);
  ObjectSetInteger(0,label,OBJPROP_COLOR,TFColor(tf));
  ObjectSetInteger(0,label,OBJPROP_ANCHOR,ANCHOR_LEFT_LOWER);
  ObjectSetInteger(0,label,OBJPROP_SELECTABLE,true);
  ObjectSetInteger(0,label,OBJPROP_HIDDEN,false);
 }
 // One click creates exactly one line; immediately disarm the drawing tool.
 g_active=false;
 ChartRedraw(0);
}
void EnforceHorizontal(string name)
{
 if(ObjectFind(0,name)<0)return;
 datetime t0=(datetime)ObjectGetInteger(0,name,OBJPROP_TIME,0);
 datetime t1=(datetime)ObjectGetInteger(0,name,OBJPROP_TIME,1);
 double p0=ObjectGetDouble(0,name,OBJPROP_PRICE,0);
 double p1=ObjectGetDouble(0,name,OBJPROP_PRICE,1);
 if(t1<=t0) {
  int sec=PeriodSeconds((ENUM_TIMEFRAMES)_Period); if(sec<=0)sec=60;
  t1=t0+(datetime)(sec*TFLength((ENUM_TIMEFRAMES)_Period));
 }
 if(p1!=p0 || t1<=t0) ObjectMove(0,name,1,t1,p0);
 string label=name+"_TXT";
 if(ObjectFind(0,label)>=0)
  ObjectMove(0,label,0,t0,p0+InpLabelOffsetPoints*_Point);
}


string HelpPanelBase()
{
   return "TVHELP_"+IntegerToString((int)ChartID());
}
void HideIndicatorHelp()
{
   string base=HelpPanelBase();
   ObjectDelete(0,base+"_BG");
   ObjectDelete(0,base+"_TEXT");
   ObjectDelete(0,base+"_CLOSE");
   // Remove the old graphic help button left behind by earlier builds.
   ObjectDelete(0,base+"_OPEN");
   int total=ObjectsTotal(0,0,-1);
   for(int i=total-1;i>=0;i--)
   {
      string name=ObjectName(0,i,0,-1);
      if(StringFind(name,base+"_LINE_")==0)
         ObjectDelete(0,name);
   }
   ChartRedraw(0);
}
string HelpLTR(string value)
{
   // Unicode LTR isolate preserves English token order inside Persian RTL text.
   return ShortToString(0x2066)+value+ShortToString(0x2069);
}

void ShowIndicatorHelp()
{
   string base=HelpPanelBase();
   HideIndicatorHelp();

   string lines[];
   ArrayResize(lines,0);
   #define ADD_HELP_LINE(txt) { int n=ArraySize(lines); ArrayResize(lines,n+1); lines[n]=(txt); }
   ADD_HELP_LINE("راهنمای اندیکاتور - میانبرها و امکانات");
   ADD_HELP_LINE("کلیدهای میانبر (مقادیر از بخش Keyboard Shortcuts خوانده می‌شوند):");
   ADD_HELP_LINE(HelpLTR(InpHelpKey)+" : نمایش دوباره این راهنما");
   ADD_HELP_LINE(HelpLTR(InpDrawKey)+" : فعال/لغو رسم خط افقی؛ سپس روی محل دلخواه چارت کلیک کنید");
   ADD_HELP_LINE(HelpLTR(InpRiskRewardKey)+" : فعال/لغو ابزار Risk/Reward؛ با کشیدن ماوس محدوده را مشخص کنید");
   ADD_HELP_LINE(HelpLTR(InpBookmarkKey)+" : فعال/لغو ثبت بوکمارک؛ سپس روی زمان دلخواه کلیک کنید");
   ADD_HELP_LINE(HelpLTR(InpBookmarkPreviousKey)+" : رفتن به بوکمارک قبلی");
   ADD_HELP_LINE(HelpLTR(InpBookmarkNextKey)+" : رفتن به بوکمارک بعدی و انتهای چارت");
   ADD_HELP_LINE(HelpLTR(InpMACDKey)+" : نمایش/مخفی کردن پنل "+HelpLTR("MACD")+"؛ اندیکاتور MACD باید روی چارت باشد");
   ADD_HELP_LINE(HelpLTR(InpRSIKey)+" : نمایش/مخفی کردن پنل "+HelpLTR("RSI")+"؛ اندیکاتور RSI باید روی چارت باشد");
   ADD_HELP_LINE("");
   ADD_HELP_LINE("ابزار "+HelpLTR("Risk/Reward")+":");
   ADD_HELP_LINE("• با کلید مربوطه ابزار را فعال کنید؛ سپس با ماوس محدوده را رسم کنید.");
   ADD_HELP_LINE("• خط "+HelpLTR("SL")+" را جابه‌جا کنید تا خطوط گروه و تارگت‌ها هماهنگ شوند.");
   ADD_HELP_LINE("• خط "+HelpLTR("HALF")+" برای جابه‌جایی گروه از نقطه میانی استفاده می‌شود.");
   ADD_HELP_LINE("• دکمه‌های + و - تعداد تارگت‌ها را تغییر می‌دهند؛ "+HelpLTR("OK")+" تغییر را اعمال می‌کند.");
   ADD_HELP_LINE("• حجم پیشنهادی بر اساس درصد ریسک یا مبلغ ثابتِ تنظیم‌شده محاسبه می‌شود.");
   ADD_HELP_LINE("• نمایش سود/زیان شناور و × بستن پوزیشن‌ها فقط مربوط به نماد همین چارت است.");
   ADD_HELP_LINE("");
   ADD_HELP_LINE("هشدارهای صوتی:");
   ADD_HELP_LINE("• فقط آخرین ابزار Risk/Reward رسم‌شده برای هشدار بررسی می‌شود.");
   ADD_HELP_LINE("• هشدارها فقط با وجود پوزیشن باز روی نماد همین چارت فعال هستند.");
   ADD_HELP_LINE("• صدای هشدار و تعداد تکرار هر نوع هشدار از تنظیمات اندیکاتور قابل تغییر است.");
   ADD_HELP_LINE("");
   ADD_HELP_LINE("برای بستن راهنما روی × کلیک کنید. با کلید راهنما دوباره باز می‌شود.");
   #undef ADD_HELP_LINE

   if(!ObjectCreate(0,base+"_BG",OBJ_RECTANGLE_LABEL,0,0,0))
      Print("DrawingTools: help background creation failed. Error=",GetLastError());
   ObjectSetInteger(0,base+"_BG",OBJPROP_CORNER,CORNER_RIGHT_UPPER);
   ObjectSetInteger(0,base+"_BG",OBJPROP_XDISTANCE,12);
   ObjectSetInteger(0,base+"_BG",OBJPROP_YDISTANCE,50);
   ObjectSetInteger(0,base+"_BG",OBJPROP_XSIZE,730);
   ObjectSetInteger(0,base+"_BG",OBJPROP_YSIZE,470);
   ObjectSetInteger(0,base+"_BG",OBJPROP_BGCOLOR,C'35,39,48');
   ObjectSetInteger(0,base+"_BG",OBJPROP_COLOR,clrSilver);
   ObjectSetInteger(0,base+"_BG",OBJPROP_BORDER_TYPE,BORDER_FLAT);
   ObjectSetInteger(0,base+"_BG",OBJPROP_BACK,false);
   ObjectSetInteger(0,base+"_BG",OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,base+"_BG",OBJPROP_HIDDEN,true);

   for(int i=0;i<ArraySize(lines);i++)
   {
      string name=base+"_LINE_"+IntegerToString(i);
      if(!ObjectCreate(0,name,OBJ_LABEL,0,0,0))
      {
         Print("DrawingTools: help line creation failed. Error=",GetLastError());
         continue;
      }
      ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_RIGHT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_XDISTANCE,28);
      ObjectSetInteger(0,name,OBJPROP_YDISTANCE,64+i*19);
      ObjectSetInteger(0,name,OBJPROP_COLOR,clrWhite);
      ObjectSetInteger(0,name,OBJPROP_FONTSIZE,10);
      ObjectSetString(0,name,OBJPROP_FONT,"Arial");
      ObjectSetString(0,name,OBJPROP_TEXT,lines[i]);
      ObjectSetInteger(0,name,OBJPROP_ANCHOR,ANCHOR_RIGHT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   }

   if(!ObjectCreate(0,base+"_CLOSE",OBJ_LABEL,0,0,0))
      Print("DrawingTools: help close control creation failed. Error=",GetLastError());
   ObjectSetInteger(0,base+"_CLOSE",OBJPROP_CORNER,CORNER_RIGHT_UPPER);
   ObjectSetInteger(0,base+"_CLOSE",OBJPROP_XDISTANCE,15);
   ObjectSetInteger(0,base+"_CLOSE",OBJPROP_YDISTANCE,52);
   ObjectSetInteger(0,base+"_CLOSE",OBJPROP_COLOR,clrWhite);
   ObjectSetInteger(0,base+"_CLOSE",OBJPROP_FONTSIZE,14);
   ObjectSetString(0,base+"_CLOSE",OBJPROP_TEXT,"×");
   ObjectSetInteger(0,base+"_CLOSE",OBJPROP_SELECTABLE,true);
   ObjectSetInteger(0,base+"_CLOSE",OBJPROP_HIDDEN,true);
   ChartRedraw(0);
}

int OnInit()
{
   // Explicitly enable object-click events so the RR close control can receive clicks.
   ChartSetInteger(0,CHART_EVENT_OBJECT_CLICK,true);
   // Clean up the legacy help button from earlier indicator builds.
   ObjectDelete(0,HelpPanelBase()+"_OPEN");
   // Enable object-deletion notifications so deleting a line also removes its paired text.
   ChartSetInteger(0,CHART_EVENT_OBJECT_DELETE,true);
   g_mouse_move_original=(bool)ChartGetInteger(0,CHART_EVENT_MOUSE_MOVE);
   g_mouse_scroll_original=(bool)ChartGetInteger(0,CHART_MOUSE_SCROLL);
   // Keep mouse-move notifications enabled so the RR group can follow the
   // selected stop line continuously while it is being dragged.
   ChartSetInteger(0,CHART_EVENT_MOUSE_MOVE,true);
   FindIndicatorWindows();
   g_rr_latest_base=LatestRRGroupOnChart();
   g_bookmark_cursor=BOOKMARK_END;
   EventSetTimer(1);
   RefreshRRAlertLines();
   HideRSI();
   HideMACD();
   ChartRedraw(0);
   return INIT_SUCCEEDED;
}
void OnDeinit(const int reason)
{
   g_rr_active=false;
   g_rr_dragging=false;
   EventKillTimer();
   g_rr_sound_timer_active=false;
   ArrayResize(g_rr_sound_queue,0);
   HideRRConfigPanel();
   HideIndicatorHelp();
   ObjectDelete(0,HelpPanelBase()+"_OPEN");
   ClearRRPreview();
   SetRRChartLock(false);
   ChartSetInteger(0,CHART_EVENT_MOUSE_MOVE,g_mouse_move_original);
   // Restore both panes to their original heights when this indicator is removed/reinitialized.
   if(g_rsi_found) SetPaneHeight(g_rsi_window,g_rsi_original_height);
   if(g_macd_found) SetPaneHeight(g_macd_window,g_macd_original_height);
   ChartRedraw(0);
}
int OnCalculate(const int rates_total,const int prev_calculated,const datetime &time[],
 const double &open[],const double &high[],const double &low[],const double &close[],
 const long &tick_volume[],const long &volume[],const int &spread[])
{
   CheckRRAlerts();
   return rates_total;
}
void OnChartEvent(const int id,const long &lp,const double &dp,const string &sp)
{
   if(id==CHARTEVENT_CLICK)
   {
      string close_base=FindCloseControlAtXY((int)lp,(int)dp);
      if(close_base!="")
      {
         Print("DrawingTools: close control hit-tested for ",_Symbol);
         CloseCurrentSymbolPositions();
         return;
      }
   }
   if(id==CHARTEVENT_OBJECT_CLICK && sp==HelpPanelBase()+"_CLOSE")
   {
      HideIndicatorHelp();
      return;
   }
   // Help uses its own configurable shortcut from the indicator inputs.
   if(id==CHARTEVENT_KEYDOWN && KeyPressed(lp,InpHelpKey))
   {
      ShowIndicatorHelp();
      return;
   }
   if(id==CHARTEVENT_KEYDOWN && KeyPressed(lp,InpMACDKey))
   {
      ToggleMACD();
      return;
   }
   if(id==CHARTEVENT_KEYDOWN && KeyPressed(lp,InpRSIKey))
   {
      ToggleRSI();
      return;
   }
   // Start/stop the risk-reward drag tool. Mouse tracking is enabled only while armed.
   if(id==CHARTEVENT_KEYDOWN && KeyPressed(lp,InpRiskRewardKey))
   {
      g_rr_active=!g_rr_active;
      g_rr_dragging=false;
      SetMouseMoveTracking(g_rr_active);
      SetRRChartLock(g_rr_active);
      ChartRedraw(0);
      return;
   }
   if(id==CHARTEVENT_KEYDOWN && KeyPressed(lp,InpBookmarkPreviousKey))
   {
      NavigateBookmark(-1);
      return;
   }
   if(id==CHARTEVENT_KEYDOWN && KeyPressed(lp,InpBookmarkNextKey))
   {
      NavigateBookmark(1);
      return;
   }
   // Click the chart first to give it focus, then press the configured draw key.
   if(id==CHARTEVENT_KEYDOWN && KeyPressed(lp,InpBookmarkKey))
   {
      g_bookmark_active=!g_bookmark_active;
      g_active=false;
      ChartRedraw(0);
      return;
   }
   if(id==CHARTEVENT_KEYDOWN && KeyPressed(lp,InpDrawKey))
   {
      g_active=!g_active;
      ChartRedraw(0);
      return;
   }
   if(id==CHARTEVENT_MOUSE_MOVE && !g_rr_active)
   {
      bool left_down=((StringToInteger(sp)&1)!=0);
      if(!left_down && g_rr_selected_base=="") return;
      if(left_down && g_rr_selected_base!="")
      {
         string handle=g_rr_selected_base+(g_rr_dragging_half?"_HALF":"_RISK");
         if(ObjectFind(0,handle)>=0)
         {
            if(g_rr_dragging_half) SyncRRGroupFromHalf(handle);
            else SyncRRGroupFromMaster(handle);
         }
      }
      else if(left_down)
      {
         // More than one handle can remain selected in MT5 after successive
         // drags. Resolve the active handle by the cursor's actual distance
         // to each selected horizontal line, not by object enumeration order.
         string candidate="";
         bool is_half=false;
         if(FindRRHandleAtCursor((int)lp,(int)dp,candidate,is_half))
         {
            string candidate_base=RRBaseFromName(candidate);
            if(candidate_base!="" && candidate_base!=g_rr_selected_base)
            {
               g_rr_selected_base=candidate_base;
               g_rr_dragging_half=is_half;
               g_rr_last_stop_price=0.0;
               g_rr_last_half_price=0.0;
               g_rr_last_half_time=0;
               CacheRRGroupObjects(candidate_base);
               if(is_half)
               {
                  g_rr_last_half_price=ObjectGetDouble(0,candidate,OBJPROP_PRICE,0);
                  g_rr_last_half_time=(datetime)ObjectGetInteger(0,candidate,OBJPROP_TIME,0);
               }
               else
                  g_rr_last_stop_price=ObjectGetDouble(0,candidate,OBJPROP_PRICE,0);
            }
            if(g_rr_selected_base==candidate_base)
            {
               g_rr_dragging_half=is_half;
               if(is_half) SyncRRGroupFromHalf(candidate);
               else SyncRRGroupFromMaster(candidate);
            }
         }
      }
      else
      {
         if(g_rr_selected_base!="")
         {
            double entry=ObjectGetDouble(0,g_rr_selected_base+"_ENTRY",OBJPROP_PRICE,0);
            double stop=ObjectGetDouble(0,g_rr_selected_base+"_RISK",OBJPROP_PRICE,0);
            UpdateRREntryVolumeLabel(g_rr_selected_base,entry,stop);
            RefreshRRAlertLines();
         }
         g_rr_selected_base="";
         g_rr_last_stop_price=0.0;
         g_rr_last_half_price=0.0;
         g_rr_last_half_time=0;
         g_rr_dragging_half=false;
         ArrayResize(g_rr_group_objects,0);
      }
      return;
   }
   if(id==CHARTEVENT_MOUSE_MOVE && g_rr_active)
   {
      // Keep native chart panning disabled throughout the complete drag.
      SetRRChartLock(true);
      int x=(int)lp, y=(int)dp;
      bool left_down=((StringToInteger(sp)&1)!=0);
      if(left_down)
      {
         if(!g_rr_dragging)
         {
            g_rr_start_x=x; g_rr_start_y=y;
            if(ConvertXY(x,y,g_rr_entry_time,g_rr_entry_price))
               g_rr_dragging=true;
         }
         if(g_rr_dragging)
         {
            datetime st; double spx;
            if(ConvertXY(x,y,st,spx)) UpdateRRPreview(st,spx);
         }
      }
      else if(g_rr_dragging) FinishRiskReward(x,y);
      return;
   }
   if(id==CHARTEVENT_CLICK && g_rr_active && g_rr_dragging)
   {
      FinishRiskReward((int)lp,(int)dp);
      return;
   }
   if(id==CHARTEVENT_CLICK && g_bookmark_active)
   {
      datetime mark_time; double mark_price; int sub=0;
      if(ChartXYToTimePrice(0,(int)lp,(int)dp,sub,mark_time,mark_price))
         AddPriceBookmark(mark_time);
      return;
   }
   if(id==CHARTEVENT_CLICK && g_active)
   {
      datetime t;
      double price;
      int sub=0;
      if(ChartXYToTimePrice(0,(int)lp,(int)dp,sub,t,price))
         DrawHorizontal(t,price);
      return;
   }
   if(id==CHARTEVENT_OBJECT_CLICK && StringFind(sp,"TVRR_DIAG_")==0 && EndsWith(sp,"_CLOSE_X"))
   {
      ObjectSetInteger(0,sp,OBJPROP_SELECTED,false);
      Print("DrawingTools: close control clicked for ",_Symbol);
      CloseCurrentSymbolPositions();
      return;
   }
   if(id==CHARTEVENT_OBJECT_CLICK && sp=="TVRR_CFG_MINUS")
   {
      g_rr_config_levels=(int)MathMax(1,g_rr_config_levels-1);
      UpdateRRConfigPanel();
      return;
   }
   if(id==CHARTEVENT_OBJECT_CLICK && sp=="TVRR_CFG_PLUS")
   {
      g_rr_config_levels=(int)MathMin(50,g_rr_config_levels+1);
      UpdateRRConfigPanel();
      return;
   }
   if(id==CHARTEVENT_OBJECT_CLICK && sp=="TVRR_CFG_APPLY")
   {
      ApplyRRGroupLevels(g_rr_config_base,g_rr_config_levels);
      HideRRConfigPanel();
      return;
   }
   if(id==CHARTEVENT_OBJECT_DELETE && StringFind(sp,BOOKMARK_PREFIX)==0)
   {
      string paired=EndsWith(sp,"_TXT") ? StringSubstr(sp,0,StringLen(sp)-4) : sp+"_TXT";
      if(ObjectFind(0,paired)>=0) ObjectDelete(0,paired);
      if(g_bookmark_cursor==sp || g_bookmark_cursor==paired) g_bookmark_cursor="";
      return;
   }
   if((id==CHARTEVENT_OBJECT_DRAG || id==CHARTEVENT_OBJECT_CHANGE) &&
      StringFind(sp,BOOKMARK_PREFIX)==0 && !EndsWith(sp,"_TXT"))
   {
      string label=sp+"_TXT";
      if(ObjectFind(0,label)>=0)
      {
         datetime when=(datetime)ObjectGetInteger(0,sp,OBJPROP_TIME,0);
         double top=ChartGetDouble(0,CHART_PRICE_MAX,0);
         ObjectMove(0,label,0,when,top);
      }
      ChartRedraw(0);
      return;
   }
   // Deleting an RR object only rebuilds the alert cache; it never deletes siblings.
   if(id==CHARTEVENT_OBJECT_DELETE && StringFind(sp,"TVRR_DIAG_")==0)
   {
      // A manually deleted RR component removes its complete drawing group.
      // Programmatic bulk deletion is guarded and cannot recursively restart.
      if(!g_rr_cleanup) DeleteRRGroup(sp);
      return;
   }
   // Target resizing hides unused TP objects instead of deleting them.
   if(id==CHARTEVENT_OBJECT_DELETE && StringFind(sp,PREFIX)==0 &&
      StringFind(sp,"_TXT")<0)
   {
      ObjectDelete(0,sp+"_TXT");
      ChartRedraw(0);
      return;
   }
   if(id==CHARTEVENT_OBJECT_CLICK && StringFind(sp,"TVRR_DIAG_")==0 &&
      (StringFind(sp,"_RISK")>0 || StringFind(sp,"_HALF")>0))
   {
      g_rr_selected_base=RRBaseFromName(sp);
      g_rr_dragging_half=(StringFind(sp,"_HALF")>0);
      // Keep exactly one RR handle selected. MT5 can retain the previous
      // SL selection after a completed drag, which otherwise wins the
      // next mouse-move handle scan and prevents HALF from moving the group.
      string risk_handle=g_rr_selected_base+"_RISK";
      string half_handle=g_rr_selected_base+"_HALF";
      // Clear both handles first, then select only the handle clicked.
      if(ObjectFind(0,risk_handle)>=0)
         ObjectSetInteger(0,risk_handle,OBJPROP_SELECTED,false);
      if(ObjectFind(0,half_handle)>=0)
         ObjectSetInteger(0,half_handle,OBJPROP_SELECTED,false);
      if(ObjectFind(0,sp)>=0)
         ObjectSetInteger(0,sp,OBJPROP_SELECTED,true);
      // The group-object cache is global; refresh it for the exact drawing
      // the user clicked before applying HALF drag displacement.
      CacheRRGroupObjects(g_rr_selected_base);
      if(g_rr_dragging_half)
      {
         g_rr_last_half_price=ObjectGetDouble(0,sp,OBJPROP_PRICE,0);
         g_rr_last_half_time=(datetime)ObjectGetInteger(0,sp,OBJPROP_TIME,0);
      }
      else
         g_rr_last_stop_price=ObjectGetDouble(0,sp,OBJPROP_PRICE,0);
      return;
   }
   if((id==CHARTEVENT_OBJECT_DRAG || id==CHARTEVENT_OBJECT_CHANGE) &&
      StringFind(sp,"TVRR_DIAG_")==0 && StringFind(sp,"_RISK")>0)
   {
      string base=RRBaseFromName(sp);
      SyncRRGroupFromMaster(sp);
      double entry=ObjectGetDouble(0,base+"_ENTRY",OBJPROP_PRICE,0);
      double stop=ObjectGetDouble(0,sp,OBJPROP_PRICE,0);
      UpdateRREntryVolumeLabel(base,entry,stop);
      RefreshRRAlertLines();

      // A completed SL drag must not leave the previous handle in the
      // mouse-move state machine. Otherwise later HALF drags can keep
      // routing movement to the SL handle instead of the clicked HALF.
      if(id==CHARTEVENT_OBJECT_DRAG)
      {
         // Release the SL selection so it cannot be mistaken for the next
         // group-move handle when the user starts dragging HALF.
         if(ObjectFind(0,sp)>=0)
            ObjectSetInteger(0,sp,OBJPROP_SELECTED,false);
         g_rr_selected_base="";
         g_rr_dragging_half=false;
         g_rr_last_stop_price=0.0;
         g_rr_last_half_price=0.0;
         g_rr_last_half_time=0;
         ArrayResize(g_rr_group_objects,0);
      }
      return;
   }
   if((id==CHARTEVENT_OBJECT_DRAG || id==CHARTEVENT_OBJECT_CHANGE) &&
      StringFind(sp,"TVRR_DIAG_")==0 && StringFind(sp,"_HALF")>0)
   {
      if(g_rr_last_half_time<=0)
      {
         g_rr_last_half_price=ObjectGetDouble(0,sp,OBJPROP_PRICE,0);
         g_rr_last_half_time=(datetime)ObjectGetInteger(0,sp,OBJPROP_TIME,0);
      }
      else
         SyncRRGroupFromHalf(sp);
      RefreshRRAlertLines();
      return;
   }
   if((id==CHARTEVENT_OBJECT_DRAG || id==CHARTEVENT_OBJECT_CHANGE) &&
      StringFind(sp,PREFIX)==0 && StringFind(sp,"_TXT")<0)
   {
      EnforceHorizontal(sp);
      ChartRedraw(0);
   }
}
//+------------------------------------------------------------------+
