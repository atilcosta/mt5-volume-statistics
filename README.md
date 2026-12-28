# MT5 Volume Statistics

MetaTrader 5 indicator that calculates and displays:

- The VFL Z-score (`CLV x volume`), using tick volume by default.
- The BUY-SELL delta Z-score, calculated from ticks classified by the broker.
- Critical values from the normal distribution for the configured `AlfaTeste`.

## Installation

Copy `ESTATISTICA_VOLUME_OTIMIZADO.mq5` to `MQL5/Indicators` in your MetaTrader 5 data folder, then compile it in MetaEditor.

## Main parameters

- `JanelaEstatistica`: maximum number of observations used for the Z-score.
- `AlfaTeste`: significance level used to calculate the critical values.
- `CalcularDeltaTicks`: enables tick-based delta calculation.
- `MaxBarrasTicks`: maximum number of recent candles queried for the delta.
- `BarrasTicksPorVez`: maximum number of candles whose ticks are loaded per call.
- `MaxBarrasHistorico`: limits the VFL calculation history; `0` uses all available history.
- `UsarVolumeRealVFL`: uses real volume instead of tick volume for the VFL.
- `MostrarPainel`: displays the current values on the chart.

Delta results depend on tick availability and the BUY/SELL classification provided by the broker.
