# Estatística de Volume MT5

Indicador MetaTrader 5 que calcula e exibe:

- O Z-score do VFL (`CLV x volume`), usando volume de ticks por padrão.
- O Z-score do delta BUY-SELL, calculado a partir dos ticks classificados pelo broker.
- Os níveis críticos da distribuição normal para o `AlfaTeste` informado.

## Instalação

Copie `ESTATISTICA_VOLUME_OTIMIZADO.mq5` para `MQL5/Indicators` na pasta de dados do MetaTrader 5 e compile o arquivo pelo MetaEditor.

## Parâmetros principais

- `JanelaEstatistica`: número máximo de observações usadas para o Z-score.
- `AlfaTeste`: nível de significância usado para calcular os níveis críticos.
- `CalcularDeltaTicks`: habilita o cálculo do delta por ticks.
- `MaxBarrasTicks`: máximo de candles recentes consultados para o delta.
- `BarrasTicksPorVez`: limite de candles de ticks carregados em cada chamada.
- `MaxBarrasHistorico`: limita o histórico calculado do VFL; `0` usa todo o histórico.
- `UsarVolumeRealVFL`: usa volume real em vez de volume de ticks no VFL.
- `MostrarPainel`: exibe os valores atuais no gráfico.

O resultado do delta depende da disponibilidade de ticks e da classificação BUY/SELL fornecida pelo broker.
