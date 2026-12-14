//+------------------------------------------------------------------+
//| TradingViewDrawingTools.mq5 - Horizontal Ray for MT5             |
//+------------------------------------------------------------------+
#property copyright "OpenAI"
#property version "2.00"
#property indicator_chart_window
#property indicator_plots 0
#property description "Single-click strictly horizontal ray with adjustable bar length"

input group "General"
input bool InpShowToolbar=true;
input int InpPanelX=12;
input int InpPanelY=35;
input color InpPanelBackground=C'28,30,35';
input color InpPanelForeground=clrWhiteSmoke;
input color InpPanelAccent=clrDeepSkyBlue;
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

string PREFIX="TVHLINE_", PANEL="TVHLINE_PANEL", HEADER="TVHLINE_HEADER";
string BUTTON="TVHLINE_BUTTON", BUTTON_TEXT="TVHLINE_BUTTON_TEXT", STATUS="TVHLINE_STATUS";
bool g_active=false, g_panel_place_mode=false;
int g_px=12,g_py=35,g_seq=0;
int g_grab_dx=0,g_grab_dy=0;

string PanelXKey()
{
 return "TVHLINE_X_"+IntegerToString((long)ChartID());
}
string PanelYKey()
{
 return "TVHLINE_Y_"+IntegerToString((long)ChartID());
}
void SavePanelPosition()
{
 GlobalVariableSet(PanelXKey(),(double)g_px);
 GlobalVariableSet(PanelYKey(),(double)g_py);
}
void LoadPanelPosition()
{
 g_px=InpPanelX;
 g_py=InpPanelY;
 if(GlobalVariableCheck(PanelXKey())) g_px=(int)GlobalVariableGet(PanelXKey());
 if(GlobalVariableCheck(PanelYKey())) g_py=(int)GlobalVariableGet(PanelYKey());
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
void Status(string s) { if(ObjectFind(0,STATUS)>=0) ObjectSetString(0,STATUS,OBJPROP_TEXT,s); }
void RefreshButton()
{
 if(ObjectFind(0,BUTTON)>=0)
  ObjectSetInteger(0,BUTTON,OBJPROP_BGCOLOR,g_active?InpPanelAccent:C'48,51,58');
 if(ObjectFind(0,BUTTON_TEXT)>=0)
  ObjectSetString(0,BUTTON_TEXT,OBJPROP_TEXT,g_active?"Horizontal Ray [ON]":"Horizontal Ray");
}
void CreateToolbar()
{
 if(!InpShowToolbar)return;

 if(ObjectFind(0,PANEL)<0) {
  ObjectCreate(0,PANEL,OBJ_RECTANGLE_LABEL,0,0,0);
  ObjectSetInteger(0,PANEL,OBJPROP_CORNER,CORNER_LEFT_UPPER);
  ObjectSetInteger(0,PANEL,OBJPROP_XDISTANCE,g_px); ObjectSetInteger(0,PANEL,OBJPROP_YDISTANCE,g_py);
  ObjectSetInteger(0,PANEL,OBJPROP_XSIZE,190); ObjectSetInteger(0,PANEL,OBJPROP_YSIZE,86);
  ObjectSetInteger(0,PANEL,OBJPROP_BGCOLOR,InpPanelBackground);
  ObjectSetInteger(0,PANEL,OBJPROP_BORDER_COLOR,C'75,79,87');
  ObjectSetInteger(0,PANEL,OBJPROP_SELECTABLE,false); ObjectSetInteger(0,PANEL,OBJPROP_HIDDEN,true);
 }
 if(ObjectFind(0,HEADER)<0) {
  ObjectCreate(0,HEADER,OBJ_LABEL,0,0,0);
  ObjectSetInteger(0,HEADER,OBJPROP_CORNER,CORNER_LEFT_UPPER);
  ObjectSetInteger(0,HEADER,OBJPROP_XDISTANCE,g_px+9); ObjectSetInteger(0,HEADER,OBJPROP_YDISTANCE,g_py+6);
  ObjectSetString(0,HEADER,OBJPROP_TEXT,"DRAWING TOOLS - drag here");
  ObjectSetInteger(0,HEADER,OBJPROP_COLOR,InpPanelAccent); ObjectSetInteger(0,HEADER,OBJPROP_FONTSIZE,8);
  ObjectSetInteger(0,HEADER,OBJPROP_SELECTABLE,false); ObjectSetInteger(0,HEADER,OBJPROP_SELECTED,false);
  ObjectSetInteger(0,HEADER,OBJPROP_HIDDEN,true);
 }
 if(ObjectFind(0,BUTTON)<0) {
  ObjectCreate(0,BUTTON,OBJ_RECTANGLE_LABEL,0,0,0);
  ObjectSetInteger(0,BUTTON,OBJPROP_CORNER,CORNER_LEFT_UPPER);
  ObjectSetInteger(0,BUTTON,OBJPROP_XDISTANCE,g_px+9); ObjectSetInteger(0,BUTTON,OBJPROP_YDISTANCE,g_py+27);
  ObjectSetInteger(0,BUTTON,OBJPROP_XSIZE,171); ObjectSetInteger(0,BUTTON,OBJPROP_YSIZE,25);
  ObjectSetInteger(0,BUTTON,OBJPROP_BGCOLOR,C'48,51,58'); ObjectSetInteger(0,BUTTON,OBJPROP_BORDER_COLOR,C'75,79,87');
  ObjectSetInteger(0,BUTTON,OBJPROP_SELECTABLE,false); ObjectSetInteger(0,BUTTON,OBJPROP_BACK,false);
  ObjectSetInteger(0,BUTTON,OBJPROP_HIDDEN,true);
 }
 if(ObjectFind(0,BUTTON_TEXT)<0) {
  ObjectCreate(0,BUTTON_TEXT,OBJ_LABEL,0,0,0);
  ObjectSetInteger(0,BUTTON_TEXT,OBJPROP_CORNER,CORNER_LEFT_UPPER);
  ObjectSetInteger(0,BUTTON_TEXT,OBJPROP_XDISTANCE,g_px+20); ObjectSetInteger(0,BUTTON_TEXT,OBJPROP_YDISTANCE,g_py+32);
  ObjectSetInteger(0,BUTTON_TEXT,OBJPROP_COLOR,InpPanelForeground); ObjectSetInteger(0,BUTTON_TEXT,OBJPROP_FONTSIZE,9);
  ObjectSetInteger(0,BUTTON_TEXT,OBJPROP_SELECTABLE,false); ObjectSetInteger(0,BUTTON_TEXT,OBJPROP_HIDDEN,true);
 }
 if(ObjectFind(0,STATUS)<0) {
  ObjectCreate(0,STATUS,OBJ_LABEL,0,0,0);
  ObjectSetInteger(0,STATUS,OBJPROP_CORNER,CORNER_LEFT_UPPER);
  ObjectSetInteger(0,STATUS,OBJPROP_XDISTANCE,g_px+9); ObjectSetInteger(0,STATUS,OBJPROP_YDISTANCE,g_py+60);
  ObjectSetInteger(0,STATUS,OBJPROP_COLOR,clrSilver); ObjectSetInteger(0,STATUS,OBJPROP_FONTSIZE,8);
  ObjectSetInteger(0,STATUS,OBJPROP_SELECTABLE,false); ObjectSetInteger(0,STATUS,OBJPROP_HIDDEN,true);
 }
 RefreshButton();
 if(ObjectGetString(0,STATUS,OBJPROP_TEXT)=="") Status("Click tool, then click chart");
}
void MoveToolbar(int x,int y)
{
 g_px=(int)MathMax(0,x); g_py=(int)MathMax(0,y);
 ObjectSetInteger(0,PANEL,OBJPROP_XDISTANCE,g_px); ObjectSetInteger(0,PANEL,OBJPROP_YDISTANCE,g_py);
 ObjectSetInteger(0,HEADER,OBJPROP_XDISTANCE,g_px+9); ObjectSetInteger(0,HEADER,OBJPROP_YDISTANCE,g_py+6);
 ObjectSetInteger(0,BUTTON,OBJPROP_XDISTANCE,g_px+9); ObjectSetInteger(0,BUTTON,OBJPROP_YDISTANCE,g_py+27);
 ObjectSetInteger(0,BUTTON_TEXT,OBJPROP_XDISTANCE,g_px+20); ObjectSetInteger(0,BUTTON_TEXT,OBJPROP_YDISTANCE,g_py+32);
 ObjectSetInteger(0,STATUS,OBJPROP_XDISTANCE,g_px+9); ObjectSetInteger(0,STATUS,OBJPROP_YDISTANCE,g_py+60);
}
void DrawHorizontal(datetime t,double price)
{
 ENUM_TIMEFRAMES tf=(ENUM_TIMEFRAMES)_Period;
 int bars=(int)MathMax(1,MathMin(5000,TFLength(tf)));
 int sec=PeriodSeconds(tf); if(sec<=0)sec=60;
 datetime t2=t+(datetime)(sec*bars);
 g_seq++;
 string name=PREFIX+IntegerToString((int)ChartID())+"_"+IntegerToString((int)TimeLocal())+"_"+IntegerToString(g_seq);
 if(!ObjectCreate(0,name,OBJ_TREND,0,t,price,t2,price)) { Status("Could not create line"); return; }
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
 Status(TFName(tf)+" | "+IntegerToString(bars)+" bars");
 // One click creates exactly one line; immediately disarm the drawing tool.
 g_active=false;
 RefreshButton();
 ChartRedraw(0);
}
// Enforce equal anchor prices after every drag/change: the line cannot become diagonal.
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
int OnInit()
{
 LoadPanelPosition();
 if(InpShowToolbar)CreateToolbar();
 ChartSetInteger(0,CHART_EVENT_MOUSE_MOVE,false);
 EventSetTimer(1);
 return INIT_SUCCEEDED;
}
void OnDeinit(const int reason)
{
 EventKillTimer();
 SavePanelPosition();
 ChartSetInteger(0,CHART_EVENT_MOUSE_MOVE,false);
 ObjectDelete(0,PANEL); ObjectDelete(0,HEADER); ObjectDelete(0,BUTTON); ObjectDelete(0,BUTTON_TEXT); ObjectDelete(0,STATUS);
}
int OnCalculate(const int rates_total,const int prev_calculated,const datetime &time[],
 const double &open[],const double &high[],const double &low[],const double &close[],
 const long &tick_volume[],const long &volume[],const int &spread[])
{
 // Keep the calculation path lightweight: no object scans or redraws per tick.
 return rates_total;
}
void OnTimer()
{
 // Check the toolbar once per second, independently of incoming market ticks.
 if(!InpShowToolbar)return;
 if(ObjectFind(0,PANEL)<0 || ObjectFind(0,HEADER)<0 ||
    ObjectFind(0,BUTTON)<0 || ObjectFind(0,BUTTON_TEXT)<0 ||
    ObjectFind(0,STATUS)<0)
 {
  CreateToolbar();
  ChartRedraw(0);
 }
}
void OnChartEvent(const int id,const long &lp,const double &dp,const string &sp)
{
 // R key toggles the one-shot horizontal-line drawing tool.
 if(id==CHARTEVENT_KEYDOWN && !g_panel_place_mode && (lp==82 || lp==114)) {
  g_active=!g_active;
  RefreshButton();
  Status(g_active?"Active (R): click a price level":"Tool disabled (R)");
  ChartRedraw(0);
  return;
 }
 // Detect a click on the header using chart coordinates. The header itself
 // is non-selectable, so MT5 cannot nudge it during native object selection.
 if(id==CHARTEVENT_CLICK && !g_panel_place_mode && InpShowToolbar) {
  int x=(int)lp,y=(int)dp;
  if(x>=g_px && x<=g_px+190 && y>=g_py && y<=g_py+22) {
   g_panel_place_mode=true;
   ChartSetInteger(0,CHART_EVENT_MOUSE_MOVE,true);
   g_active=false;
   g_grab_dx=x-g_px;
   g_grab_dy=y-g_py;
   RefreshButton();
   Status("Move panel: click to place");
   ChartRedraw(0);
   return;
  }
 }
 // Handle the custom-drawn button by chart coordinates (no native OBJ_BUTTON event).
 if(id==CHARTEVENT_CLICK && !g_panel_place_mode && InpShowToolbar) {
  int bx=(int)lp,by=(int)dp;
  if(bx>=g_px+9 && bx<=g_px+180 && by>=g_py+27 && by<=g_py+52) {
   g_active=!g_active;
   RefreshButton();
   Status(g_active?"Active: click a price level":"Tool disabled");
   ChartRedraw(0);
   return;
  }
 }
 // While relocation mode is active, keep the entire toolbar locked to the cursor.
 if(id==CHARTEVENT_MOUSE_MOVE && g_panel_place_mode) {
  MoveToolbar((int)lp-g_grab_dx,(int)dp-g_grab_dy);
  ChartRedraw(0);
  return;
 }
 if(id==CHARTEVENT_CLICK && g_panel_place_mode) {
  int x=(int)lp-g_grab_dx,y=(int)dp-g_grab_dy;
  MoveToolbar(x,y);
  g_panel_place_mode=false;
  ChartSetInteger(0,CHART_EVENT_MOUSE_MOVE,false);
  SavePanelPosition();
  Status("Panel moved");
  ChartRedraw(0);
  return;
 }
 if(id==CHARTEVENT_CLICK && g_active) {
  int x=(int)lp,y=(int)dp;
  if(InpShowToolbar && x>=g_px && x<=g_px+190 && y>=g_py && y<=g_py+86)return;
  datetime t; double p; int sub=0;
  if(ChartXYToTimePrice(0,x,y,sub,t,p))DrawHorizontal(t,p);
  return;
 }
 if(id==CHARTEVENT_OBJECT_DELETE && StringFind(sp,PREFIX)==0 &&
    StringFind(sp,"_TXT")<0) {
  // Remove the paired timeframe label when its horizontal line is deleted.
  ObjectDelete(0,sp+"_TXT");
  ChartRedraw(0);
  return;
 }
 if((id==CHARTEVENT_OBJECT_DRAG || id==CHARTEVENT_OBJECT_CHANGE) &&
    StringFind(sp,PREFIX)==0 && StringFind(sp,"_TXT")<0) {
  EnforceHorizontal(sp); ChartRedraw(0);
 }
}
//+------------------------------------------------------------------+
