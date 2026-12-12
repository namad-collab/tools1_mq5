//+------------------------------------------------------------------+
//| TradingViewDrawingTools.mq5                                      |
//| Native chart-object drawing tools for MetaTrader 5               |
//+------------------------------------------------------------------+
#property copyright "OpenAI"
#property version   "1.00"
#property indicator_chart_window
#property indicator_plots 0
#property description "TradingView-inspired drawing toolbar for MT5"

input group "General"
input bool   InpShowToolbar=true;
input int    InpPanelX=12;
input int    InpPanelY=35;
input color  InpPanelBackground=C'28,30,35';
input color  InpPanelForeground=clrWhiteSmoke;
input color  InpPanelAccent=clrDeepSkyBlue;
input bool   InpLabelIncludesTimeframe=true;
input int    InpLabelFontSize=9;
input string InpLabelFont="Arial";
input int    InpLabelOffsetPoints=80;

input group "M1 appearance"
input color InpM1Color=clrGold;
input int InpM1Width=2;
input group "M5 appearance"
input color InpM5Color=clrDeepSkyBlue;
input int InpM5Width=2;
input group "M15 appearance"
input color InpM15Color=clrLimeGreen;
input int InpM15Width=2;
input group "M30 appearance"
input color InpM30Color=clrOrange;
input int InpM30Width=2;
input group "H1 appearance"
input color InpH1Color=clrMagenta;
input int InpH1Width=2;
input group "H4 appearance"
input color InpH4Color=clrTomato;
input int InpH4Width=2;
input group "D1 appearance"
input color InpD1Color=clrAqua;
input int InpD1Width=2;
input group "W1 / MN1 / other appearance"
input color InpHigherColor=clrWhite;
input int InpHigherWidth=2;

enum DRAW_TOOL
{
   TOOL_NONE=0,
   TOOL_TREND,
   TOOL_HLINE,
   TOOL_HRAY,
   TOOL_RAY,
   TOOL_EXTENDED,
   TOOL_VLINE,
   TOOL_RECTANGLE
};

string PREFIX="TVDTO_";
string PANEL="TVDTO_PANEL";
string HEADER="TVDTO_HEADER";
string STATUS="TVDTO_STATUS";
string BTN_PREFIX="TVDTO_BTN_";
DRAW_TOOL g_tool=TOOL_NONE;
bool g_wait_second=false;
datetime g_t1=0;
double g_p1=0;
bool g_panel_drag=false;
int g_drag_dx=0,g_drag_dy=0;
int g_panel_x=12,g_panel_y=35;
int g_seq=0;
string g_buttons[8]={"Trend","HLine","HRay","Ray","Extended","VLine","Box","Cursor"};
string g_captions[8]={"Trend line","Horizontal line","Horizontal ray","Ray","Extended line","Vertical line","Rectangle","Select / move"};

string TFName(ENUM_TIMEFRAMES tf)
{
   switch(tf)
   {
      case PERIOD_M1:return "M1"; case PERIOD_M2:return "M2";
      case PERIOD_M3:return "M3"; case PERIOD_M4:return "M4";
      case PERIOD_M5:return "M5"; case PERIOD_M6:return "M6";
      case PERIOD_M10:return "M10"; case PERIOD_M12:return "M12";
      case PERIOD_M15:return "M15"; case PERIOD_M20:return "M20";
      case PERIOD_M30:return "M30"; case PERIOD_H1:return "H1";
      case PERIOD_H2:return "H2"; case PERIOD_H3:return "H3";
      case PERIOD_H4:return "H4"; case PERIOD_H6:return "H6";
      case PERIOD_H8:return "H8"; case PERIOD_H12:return "H12";
      case PERIOD_D1:return "D1"; case PERIOD_W1:return "W1";
      case PERIOD_MN1:return "MN1";
   }
   return EnumToString(tf);
}
color TFColor(ENUM_TIMEFRAMES tf)
{
   switch(tf)
   {
      case PERIOD_M1:return InpM1Color;
      case PERIOD_M5:return InpM5Color;
      case PERIOD_M15:return InpM15Color;
      case PERIOD_M30:return InpM30Color;
      case PERIOD_H1:return InpH1Color;
      case PERIOD_H4:return InpH4Color;
      case PERIOD_D1:return InpD1Color;
   }
   return InpHigherColor;
}
int TFWidth(ENUM_TIMEFRAMES tf)
{
   int w=InpHigherWidth;
   switch(tf)
   {
      case PERIOD_M1:w=InpM1Width;break;
      case PERIOD_M5:w=InpM5Width;break;
      case PERIOD_M15:w=InpM15Width;break;
      case PERIOD_M30:w=InpM30Width;break;
      case PERIOD_H1:w=InpH1Width;break;
      case PERIOD_H4:w=InpH4Width;break;
      case PERIOD_D1:w=InpD1Width;break;
   }
   return (int)MathMax(1,MathMin(5,w));
}
string MakeLabel(DRAW_TOOL tool)
{
   string n="";
   if(tool==TOOL_TREND)n="Trend";
   if(tool==TOOL_HLINE)n="Horizontal";
   if(tool==TOOL_HRAY)n="Horizontal ray";
   if(tool==TOOL_RAY)n="Ray";
   if(tool==TOOL_EXTENDED)n="Extended";
   if(tool==TOOL_VLINE)n="Vertical";
   if(tool==TOOL_RECTANGLE)n="Box";
   if(InpLabelIncludesTimeframe)n+=" ["+TFName((ENUM_TIMEFRAMES)_Period)+"]";
   return n;
}
void SetStatus(string s)
{
   if(ObjectFind(0,STATUS)>=0) ObjectSetString(0,STATUS,OBJPROP_TEXT,s);
}
void DeletePrefixObjects()
{
   for(int i=ObjectsTotal(0,0,-1)-1;i>=0;i--)
   {
      string n=ObjectName(0,i,0,-1);
      if(StringFind(n,PREFIX)==0) ObjectDelete(0,n);
   }
}
void MakeButton(int index,int x,int y,int w,int h,string caption)
{
   string n=BTN_PREFIX+IntegerToString(index);
   if(ObjectFind(0,n)<0) ObjectCreate(0,n,OBJ_BUTTON,0,0,0);
   ObjectSetInteger(0,n,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,n,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,n,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,n,OBJPROP_XSIZE,w);
   ObjectSetInteger(0,n,OBJPROP_YSIZE,h);
   ObjectSetString(0,n,OBJPROP_TEXT,caption);
   ObjectSetInteger(0,n,OBJPROP_COLOR,InpPanelForeground);
   ObjectSetInteger(0,n,OBJPROP_BGCOLOR,(g_tool==(DRAW_TOOL)(index+1) ? InpPanelAccent : C'48,51,58'));
   ObjectSetInteger(0,n,OBJPROP_BORDER_COLOR,C'75,79,87');
   ObjectSetInteger(0,n,OBJPROP_FONTSIZE,8);
   ObjectSetInteger(0,n,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,n,OBJPROP_HIDDEN,true);
}
void CreateToolbar()
{
   if(!InpShowToolbar)return;
   if(ObjectFind(0,PANEL)<0)ObjectCreate(0,PANEL,OBJ_RECTANGLE_LABEL,0,0,0);
   ObjectSetInteger(0,PANEL,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,PANEL,OBJPROP_XDISTANCE,g_panel_x);
   ObjectSetInteger(0,PANEL,OBJPROP_YDISTANCE,g_panel_y);
   ObjectSetInteger(0,PANEL,OBJPROP_XSIZE,166);
   ObjectSetInteger(0,PANEL,OBJPROP_YSIZE,224);
   ObjectSetInteger(0,PANEL,OBJPROP_BGCOLOR,InpPanelBackground);
   ObjectSetInteger(0,PANEL,OBJPROP_BORDER_COLOR,C'75,79,87');
   ObjectSetInteger(0,PANEL,OBJPROP_BACK,false);
   ObjectSetInteger(0,PANEL,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,PANEL,OBJPROP_HIDDEN,true);

   if(ObjectFind(0,HEADER)<0)ObjectCreate(0,HEADER,OBJ_LABEL,0,0,0);
   ObjectSetInteger(0,HEADER,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,HEADER,OBJPROP_XDISTANCE,g_panel_x+9);
   ObjectSetInteger(0,HEADER,OBJPROP_YDISTANCE,g_panel_y+6);
   ObjectSetString(0,HEADER,OBJPROP_TEXT,"DRAWING TOOLS  -  drag here");
   ObjectSetInteger(0,HEADER,OBJPROP_COLOR,InpPanelAccent);
   ObjectSetInteger(0,HEADER,OBJPROP_FONTSIZE,8);
   ObjectSetInteger(0,HEADER,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,HEADER,OBJPROP_HIDDEN,true);

   for(int i=0;i<8;i++)MakeButton(i,g_panel_x+8,g_panel_y+26+i*23,150,20,g_captions[i]);
   if(ObjectFind(0,STATUS)<0)ObjectCreate(0,STATUS,OBJ_LABEL,0,0,0);
   ObjectSetInteger(0,STATUS,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,STATUS,OBJPROP_XDISTANCE,g_panel_x+8);
   ObjectSetInteger(0,STATUS,OBJPROP_YDISTANCE,g_panel_y+210);
   ObjectSetInteger(0,STATUS,OBJPROP_COLOR,clrSilver);
   ObjectSetInteger(0,STATUS,OBJPROP_FONTSIZE,8);
   ObjectSetString(0,STATUS,OBJPROP_TEXT,"Select a drawing tool");
   ObjectSetInteger(0,STATUS,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,STATUS,OBJPROP_HIDDEN,true);
}
void MoveToolbar(int x,int y)
{
   g_panel_x=(int)MathMax(0,x);g_panel_y=(int)MathMax(0,y);
   ObjectSetInteger(0,PANEL,OBJPROP_XDISTANCE,g_panel_x);
   ObjectSetInteger(0,PANEL,OBJPROP_YDISTANCE,g_panel_y);
   ObjectSetInteger(0,HEADER,OBJPROP_XDISTANCE,g_panel_x+9);
   ObjectSetInteger(0,HEADER,OBJPROP_YDISTANCE,g_panel_y+6);
   for(int i=0;i<8;i++)
   {
      string n=BTN_PREFIX+IntegerToString(i);
      ObjectSetInteger(0,n,OBJPROP_XDISTANCE,g_panel_x+8);
      ObjectSetInteger(0,n,OBJPROP_YDISTANCE,g_panel_y+26+i*23);
   }
   ObjectSetInteger(0,STATUS,OBJPROP_XDISTANCE,g_panel_x+8);
   ObjectSetInteger(0,STATUS,OBJPROP_YDISTANCE,g_panel_y+210);
}
void SelectTool(int index)
{
   if(index==7)g_tool=TOOL_NONE;
   else g_tool=(DRAW_TOOL)(index+1);
   g_wait_second=false;
   for(int i=0;i<8;i++)
   {
      string n=BTN_PREFIX+IntegerToString(i);
      if(ObjectFind(0,n)>=0)
         ObjectSetInteger(0,n,OBJPROP_BGCOLOR,(i==index ? InpPanelAccent : C'48,51,58'));
   }
   if(g_tool==TOOL_NONE)SetStatus("Select / move existing objects");
   else SetStatus(g_captions[index]+": click chart");
}
void SetObjectStyle(string name,DRAW_TOOL tool)
{
   color c=TFColor((ENUM_TIMEFRAMES)_Period);
   int w=TFWidth((ENUM_TIMEFRAMES)_Period);
   ObjectSetInteger(0,name,OBJPROP_COLOR,c);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,w);
   ObjectSetInteger(0,name,OBJPROP_STYLE,STYLE_SOLID);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,true);
   ObjectSetInteger(0,name,OBJPROP_SELECTED,true);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,false);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   if(tool==TOOL_RECTANGLE) ObjectSetInteger(0,name,OBJPROP_FILL,false);
   ObjectSetString(0,name,OBJPROP_TOOLTIP,MakeLabel(tool)+" | Created on "+TFName((ENUM_TIMEFRAMES)_Period));
}
void AddTextLabel(string base,datetime t,double p,DRAW_TOOL tool)
{
   string n=base+"_TXT";
   string txt=MakeLabel(tool);
   if(ObjectCreate(0,n,OBJ_TEXT,0,t,p))
   {
      ObjectSetString(0,n,OBJPROP_TEXT,txt);
      ObjectSetString(0,n,OBJPROP_FONT,InpLabelFont);
      ObjectSetInteger(0,n,OBJPROP_FONTSIZE,InpLabelFontSize);
      ObjectSetInteger(0,n,OBJPROP_COLOR,TFColor((ENUM_TIMEFRAMES)_Period));
      ObjectSetInteger(0,n,OBJPROP_ANCHOR,ANCHOR_LEFT_LOWER);
      ObjectSetInteger(0,n,OBJPROP_SELECTABLE,true);
      ObjectSetInteger(0,n,OBJPROP_HIDDEN,false);
      ObjectSetString(0,n,OBJPROP_TOOLTIP,"Label: "+txt+" (drag to reposition)");
   }
}
void CreateDrawing(datetime t1,double p1,datetime t2,double p2)
{
   g_seq++;
   string base=PREFIX+IntegerToString((int)ChartID())+"_"+IntegerToString((int)TimeLocal())+"_"+IntegerToString(g_seq);
   string name=base;
   bool ok=false;
   if(g_tool==TOOL_HLINE)
   {
      ok=ObjectCreate(0,name,OBJ_HLINE,0,0,p1);
      t2=t1;p2=p1;
   }
   else if(g_tool==TOOL_HRAY)
   {
      ok=ObjectCreate(0,name,OBJ_TREND,0,t1,p1,t1+PeriodSeconds(_Period),p1);
      if(ok){ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,true);ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,false);}
      t2=t1;p2=p1;
   }
   else if(g_tool==TOOL_TREND)
      ok=ObjectCreate(0,name,OBJ_TREND,0,t1,p1,t2,p2);
   else if(g_tool==TOOL_RAY)
   {
      ok=ObjectCreate(0,name,OBJ_TREND,0,t1,p1,t2,p2);
      if(ok){ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,true);ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,false);}
   }
   else if(g_tool==TOOL_EXTENDED)
   {
      ok=ObjectCreate(0,name,OBJ_TREND,0,t1,p1,t2,p2);
      if(ok){ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,true);ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,true);}
   }
   else if(g_tool==TOOL_VLINE)
   {
      ok=ObjectCreate(0,name,OBJ_VLINE,0,t1,0);
      t2=t1;p2=p1;
   }
   else if(g_tool==TOOL_RECTANGLE)
      ok=ObjectCreate(0,name,OBJ_RECTANGLE,0,t1,p1,t2,p2);

   if(!ok){SetStatus("Could not create object");return;}
   SetObjectStyle(name,g_tool);
   datetime label_time=t1;
   double label_price=p1;
   if(g_tool==TOOL_HLINE || g_tool==TOOL_HRAY)label_price=p1+InpLabelOffsetPoints*_Point;
   else if(g_tool==TOOL_RECTANGLE)
   {
      label_time=(t1<t2?t1:t2);
      label_price=MathMax(p1,p2);
   }
   AddTextLabel(base,label_time,label_price,g_tool);
   ChartRedraw(0);
}
int OnInit()
{
   g_panel_x=InpPanelX;g_panel_y=InpPanelY;
   if(InpShowToolbar)CreateToolbar();
   ChartSetInteger(0,CHART_EVENT_MOUSE_MOVE,true);
   ChartSetInteger(0,CHART_EVENT_OBJECT_CREATE,true);
   ChartSetInteger(0,CHART_EVENT_OBJECT_DELETE,true);
   return INIT_SUCCEEDED;
}
void OnDeinit(const int reason)
{
   // Keep user drawings on chart; remove only the toolbar controls.
   ObjectDelete(0,PANEL);ObjectDelete(0,HEADER);ObjectDelete(0,STATUS);
   for(int i=0;i<8;i++)ObjectDelete(0,BTN_PREFIX+IntegerToString(i));
}
int OnCalculate(const int rates_total,const int prev_calculated,const datetime &time[],
                const double &open[],const double &high[],const double &low[],
                const double &close[],const long &tick_volume[],const long &volume[],
                const int &spread[])
{
   return rates_total;
}
void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(id==CHARTEVENT_OBJECT_CLICK)
   {
      for(int i=0;i<8;i++)
      {
         if(sparam==BTN_PREFIX+IntegerToString(i))
         {
            SelectTool(i);
            ObjectSetInteger(0,sparam,OBJPROP_STATE,false);
            ChartRedraw(0);return;
         }
      }
      return;
   }
   if(id==CHARTEVENT_MOUSE_MOVE && InpShowToolbar)
   {
      int mx=(int)lparam,my=(int)dparam;
      int mouse_state=(int)StringToInteger(sparam);
      bool left_down=((mouse_state & 1)==1);
      bool on_header=(mx>=g_panel_x && mx<=g_panel_x+166 &&
                      my>=g_panel_y && my<=g_panel_y+23);
      if(left_down && (g_panel_drag || on_header))
      {
         if(!g_panel_drag)
         {
            g_panel_drag=true;
            g_drag_dx=mx-g_panel_x;
            g_drag_dy=my-g_panel_y;
         }
         MoveToolbar(mx-g_drag_dx,my-g_drag_dy);
      }
      else g_panel_drag=false;
      return;
   }
   if(id==CHARTEVENT_CLICK)
   {
      int x=(int)lparam,y=(int)dparam;
      if(InpShowToolbar && x>=g_panel_x && x<=g_panel_x+166 && y>=g_panel_y && y<=g_panel_y+224)
         return;
      if(g_tool==TOOL_NONE)return;
      datetime t;double p;int sub=0;
      if(!ChartXYToTimePrice(0,x,y,sub,t,p))return;
      if(g_tool==TOOL_HLINE || g_tool==TOOL_HRAY || g_tool==TOOL_VLINE)
      {
         CreateDrawing(t,p,t,p);return;
      }
      if(!g_wait_second)
      {
         g_t1=t;g_p1=p;g_wait_second=true;
         SetStatus("Click second point...");
      }
      else
      {
         CreateDrawing(g_t1,g_p1,t,p);
         g_wait_second=false;
         SetStatus(g_captions[(int)g_tool-1]+": click chart");
      }
      return;
   }
   if(id==CHARTEVENT_OBJECT_DRAG)
   {
      // Keep the text anchored to the first anchor when its drawing is moved.
      if(StringFind(sparam,PREFIX)==0 && StringFind(sparam,"_TXT")<0)
      {
         string label=sparam+"_TXT";
         if(ObjectFind(0,label)>=0)
         {
            datetime anchor_time=(datetime)ObjectGetInteger(0,sparam,OBJPROP_TIME,0);
            double anchor_price=ObjectGetDouble(0,sparam,OBJPROP_PRICE,0);
            if(anchor_time<=0) anchor_time=iTime(_Symbol,_Period,0);
            ObjectMove(0,label,0,anchor_time,anchor_price);
         }
      }
      ChartRedraw(0);
   }
}
//+------------------------------------------------------------------+
