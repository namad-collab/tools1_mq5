//+------------------------------------------------------------------+
//| TradingViewDrawingTools_DIAGNOSTIC.mq5                           |
//| Diagnostic build: no toolbar, timer, or mouse-move events.       |
//| Use chart focus + R, then click the chart to draw one horizontal  |
//| line. This file is separate; the normal indicator is unchanged.  |
//+------------------------------------------------------------------+
#property copyright "OpenAI"
#property version "1.00"
#property indicator_chart_window
#property indicator_plots 0
#property description "Diagnostic build without toolbar/timer/mouse-move handling"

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
int g_seq=0;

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

int OnInit()
{
   return INIT_SUCCEEDED;
}
void OnDeinit(const int reason)
{
}
int OnCalculate(const int rates_total,const int prev_calculated,const datetime &time[],
 const double &open[],const double &high[],const double &low[],const double &close[],
 const long &tick_volume[],const long &volume[],const int &spread[])
{
   return rates_total;
}
void OnChartEvent(const int id,const long &lp,const double &dp,const string &sp)
{
   // Click the chart first to give it focus, then press R to arm/disarm.
   if(id==CHARTEVENT_KEYDOWN && (lp==82 || lp==114))
   {
      g_active=!g_active;
      ChartRedraw(0);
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
   if(id==CHARTEVENT_OBJECT_DELETE && StringFind(sp,PREFIX)==0 &&
      StringFind(sp,"_TXT")<0)
   {
      ObjectDelete(0,sp+"_TXT");
      ChartRedraw(0);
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
