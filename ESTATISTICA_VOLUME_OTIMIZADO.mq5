//+------------------------------------------------------------------+
//| ESTATISTICA_VOLUME_OTIMIZADO.mq5                                 |
//| Z-score do VFL (CLV x volume) e do delta BUY-SELL                |
//+------------------------------------------------------------------+
#property version   "2.00"
#property indicator_separate_window
#property indicator_buffers 5
#property indicator_plots   2

#property indicator_label1  "Z VFL (CLV x Volume)"
#property indicator_type1   DRAW_HISTOGRAM
#property indicator_color1  clrDodgerBlue
#property indicator_width1  3

#property indicator_label2  "Z Delta BUY-SELL"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrOrange
#property indicator_width2  2

input int    JanelaEstatistica  = 250;
input double AlfaTeste          = 0.01;
input bool   CalcularDeltaTicks = true;
input int    MaxBarrasTicks     = 500;
input int    BarrasTicksPorVez  = 100;    // Candles de ticks carregados por chamada
input int    MaxBarrasHistorico = 3000;   // 0 = todo o historico
input bool   UsarVolumeRealVFL  = false;
input bool   MostrarPainel      = true;

#define AMOSTRA_MINIMA 30

double ZVFL[], ZDelta[], RawVFL[], RawDelta[], DeltaLido[];
double g_zCritico=2.576;
uint   g_ultimoDeltaVivo=0;

//--- Quantil bicaudal da normal (Abramowitz & Stegun 26.2.23)
double ZCritico(double alfa)
{
   double t=MathSqrt(-2.0*MathLog(alfa/2.0));
   return t-(2.515517+0.802853*t+0.010328*t*t)/
            (1.0+1.432788*t+0.189269*t*t+0.001308*t*t*t);
}

//--- Media e desvio em uma unica passada (Welford), sem alocar arrays
bool CalcularZ(const double &src[],int de,int ate,double atual,double &z)
{
   int n=0;
   double media=0.0,m2=0.0;
   for(int k=ate;k>=de && n<JanelaEstatistica;k--)
   {
      double x=src[k];
      if(x==EMPTY_VALUE) continue;
      n++;
      double d=x-media;
      media+=d/n;
      m2+=d*(x-media);
   }
   if(n<AMOSTRA_MINIMA) return false;
   double dp=MathSqrt(m2/n);
   if(dp<=1e-12) return false;
   z=(atual-media)/dp;
   return true;
}

//--- Retorna false se os ticks ainda nao estiverem sincronizados
bool LerDelta(datetime inicioBarra,datetime fimBarra,double &delta)
{
   static MqlTick ticks[];
   ulong de=(ulong)inicioBarra*1000;
   ulong ate=(ulong)fimBarra*1000+999;

   ResetLastError();
   int total=CopyTicksRange(_Symbol,ticks,COPY_TICKS_TRADE,de,ate);
   if(total<0 || GetLastError()==ERR_HISTORY_TIMEOUT) return false;

   double compra=0.0,venda=0.0;
   for(int t=0;t<total;t++)
   {
      double qtd=(ticks[t].volume_real>0.0 ? ticks[t].volume_real : (double)ticks[t].volume);
      if((ticks[t].flags & TICK_FLAG_BUY)==TICK_FLAG_BUY)   compra+=qtd;
      if((ticks[t].flags & TICK_FLAG_SELL)==TICK_FLAG_SELL) venda+=qtd;
   }
   delta=(compra+venda>0.0 ? compra-venda : EMPTY_VALUE);
   return true;
}

int OnInit()
{
   if(JanelaEstatistica<AMOSTRA_MINIMA || AlfaTeste<=0.0 || AlfaTeste>=0.5 ||
      MaxBarrasTicks<1 || BarrasTicksPorVez<1 || MaxBarrasHistorico<0)
      return INIT_PARAMETERS_INCORRECT;

   SetIndexBuffer(0,ZVFL,INDICATOR_DATA);
   SetIndexBuffer(1,ZDelta,INDICATOR_DATA);
   SetIndexBuffer(2,RawVFL,INDICATOR_CALCULATIONS);
   SetIndexBuffer(3,RawDelta,INDICATOR_CALCULATIONS);
   SetIndexBuffer(4,DeltaLido,INDICATOR_CALCULATIONS);

   ArraySetAsSeries(ZVFL,false);
   ArraySetAsSeries(ZDelta,false);
   ArraySetAsSeries(RawVFL,false);
   ArraySetAsSeries(RawDelta,false);
   ArraySetAsSeries(DeltaLido,false);

   PlotIndexSetDouble(0,PLOT_EMPTY_VALUE,EMPTY_VALUE);
   PlotIndexSetDouble(1,PLOT_EMPTY_VALUE,EMPTY_VALUE);

   g_zCritico=ZCritico(AlfaTeste);
   IndicatorSetInteger(INDICATOR_LEVELS,3);
   IndicatorSetDouble(INDICATOR_LEVELVALUE,0,-g_zCritico);
   IndicatorSetDouble(INDICATOR_LEVELVALUE,1,0.0);
   IndicatorSetDouble(INDICATOR_LEVELVALUE,2,g_zCritico);
   IndicatorSetInteger(INDICATOR_LEVELCOLOR,0,clrGray);
   IndicatorSetInteger(INDICATOR_LEVELCOLOR,1,clrDimGray);
   IndicatorSetInteger(INDICATOR_LEVELCOLOR,2,clrGray);
   IndicatorSetString(INDICATOR_SHORTNAME,"Estatistica Volume | Z VFL + Delta");
   return INIT_SUCCEEDED;
}

int OnCalculate(const int rates_total,const int prev_calculated,
                const datetime &time[],const double &open[],const double &high[],
                const double &low[],const double &close[],const long &tick_volume[],
                const long &volume[],const int &spread[])
{
   if(rates_total<AMOSTRA_MINIMA+1)
   {
      Comment("ESTATISTICA DE VOLUME: aguardando pelo menos 31 candles.");
      return 0;
   }

   ArraySetAsSeries(time,false);
   ArraySetAsSeries(high,false);
   ArraySetAsSeries(low,false);
   ArraySetAsSeries(close,false);
   ArraySetAsSeries(tick_volume,false);
   ArraySetAsSeries(volume,false);

   bool completo=(prev_calculated<=0 || prev_calculated>rates_total);
   int ult=rates_total-1;

   //--- Inicializa somente os candles novos
   for(int i=(completo ? 0 : prev_calculated);i<rates_total;i++)
   {
      ZVFL[i]=EMPTY_VALUE;
      ZDelta[i]=EMPTY_VALUE;
      RawDelta[i]=EMPTY_VALUE;
      DeltaLido[i]=0.0;
   }

   //--- VFL
   for(int i=(completo ? 0 : prev_calculated-1);i<rates_total;i++)
   {
      double faixa=high[i]-low[i];
      double clv=(faixa>0.0 ? ((close[i]-low[i])-(high[i]-close[i]))/faixa : 0.0);
      double vol=(UsarVolumeRealVFL ? (double)volume[i] : (double)tick_volume[i]);
      RawVFL[i]=clv*vol;
   }

   //--- Z-score do VFL
   int primeiroZ=AMOSTRA_MINIMA;
   if(!completo)
      primeiroZ=MathMax(primeiroZ,prev_calculated-1);
   else if(MaxBarrasHistorico>0)
      primeiroZ=MathMax(primeiroZ,rates_total-MaxBarrasHistorico);

   for(int i=primeiroZ;i<rates_total;i++)
   {
      double z=0.0;
      ZVFL[i]=(CalcularZ(RawVFL,0,i-1,RawVFL[i],z) ? z : EMPTY_VALUE);
   }

   //--- Delta por ticks
   if(CalcularDeltaTicks)
   {
      int inicio=MathMax(0,rates_total-MaxBarrasTicks);
      bool mudou=false;
      bool mudouVivo=false;
      int lidas=0;

      // Candles fechados: do mais recente para o mais antigo, em lotes
      for(int i=ult-1;i>=inicio && lidas<BarrasTicksPorVez;i--)
      {
         if(DeltaLido[i]>0.0) continue;
         double d=EMPTY_VALUE;
         if(!LerDelta(time[i],time[i+1]-1,d)) break;
         RawDelta[i]=d;
         DeltaLido[i]=1.0;
         lidas++;
         mudou=true;
      }

      // Candle em formacao: no maximo uma leitura por segundo
      if(completo || rates_total!=prev_calculated || GetTickCount()-g_ultimoDeltaVivo>=1000)
      {
         double d=EMPTY_VALUE;
         if(LerDelta(time[ult],time[ult]+PeriodSeconds(_Period)-1,d))
         {
            RawDelta[ult]=d;
            mudouVivo=true;
         }
         g_ultimoDeltaVivo=GetTickCount();
      }

      if(mudou || mudouVivo)
      {
         for(int i=(mudou ? inicio : ult);i<rates_total;i++)
         {
            double z=0.0;
            if(RawDelta[i]!=EMPTY_VALUE && CalcularZ(RawDelta,inicio,i-1,RawDelta[i],z))
               ZDelta[i]=z;
            else
               ZDelta[i]=EMPTY_VALUE;
         }
      }
   }

   if(MostrarPainel)
   {
      string zAtual=(ZVFL[ult]==EMPTY_VALUE ? "aguardando amostra" : DoubleToString(ZVFL[ult],2));
      string dAtual=(ZDelta[ult]==EMPTY_VALUE ? "indisponivel" : DoubleToString(ZDelta[ult],2));
      Comment("ESTATISTICA DE VOLUME | ",_Symbol," | ",EnumToString(_Period),
              "\nJanela: ",JanelaEstatistica," candles",
              "\nVFL: ",DoubleToString(RawVFL[ult],2)," | Z-score: ",zAtual,
              "\nZ Delta BUY-SELL: ",dAtual,
              "\nNivel critico (normal teorica): +/- ",DoubleToString(g_zCritico,3));
   }
   return rates_total;
}

void OnDeinit(const int reason)
{
   Comment("");
}
//+------------------------------------------------------------------+
