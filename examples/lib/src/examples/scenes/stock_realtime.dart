import 'dart:math' as math;

import '../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Align, Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../source_code.g.dart';
import 'scene_support.dart';

const _initialCandles = 5;
const _maxCandles = 50;
const _frameCount = 100;
const _frameDuration = Duration(milliseconds: 200);
const _candleDuration = Duration(milliseconds: 100);
const _trendColors = {'下跌': Color(0xff4daf4a), '不变': Color(0xff999999), '上涨': Color(0xffe41a1c)};

final _legend = SceneLegend(
  items: [
    for (final entry in _trendColors.entries) SceneLegendItem(label: entry.key, color: entry.value),
  ],
);

final stockRealtimeExample = ExampleItem.of(
  '股票实时K线',
  'assets/previews/scenes/stock_realtime.gif',
  sourceCode: exampleSources['scenes/stock_realtime.dart']!,
  builder: (_) => const _StockRealtimeExample(),
);

class _StockRealtimeExample extends StatefulWidget {
  const _StockRealtimeExample();

  @override
  State<_StockRealtimeExample> createState() => _StockRealtimeExampleState();
}

class _StockRealtimeExampleState extends SceneExampleState<_StockRealtimeExample> {
  late final List<Map<String, Object?>> _candles;
  late final DataProvider<Map<String, Object?>> _provider;
  int _candleCount = _initialCandles;

  @override
  int get frameCount => _frameCount;

  @override
  Duration get frameDuration => _frameDuration;

  @override
  ChartOption createChartOption() {
    _candles = _generateStockData();
    _provider = createProvider(_candles.take(_initialCandles).toList(), idGetter: _candleId);
    return _buildStockOption(_provider, _candles);
  }

  @override
  void updateFrame(int frame) {
    if (frame == 0) {
      reset();
      return;
    }

    final nextCount = math.min(_initialCandles + frame ~/ 2, _maxCandles);
    if (nextCount > _candleCount) {
      // 每两个动画帧追加一根 K 线，复用已有数据和图表实例
      _provider.add(_candles[_candleCount]);
      _candleCount = nextCount;
    }
  }

  @override
  void reset() {
    _provider.setData(_candles.take(_initialCandles));
    _candleCount = _initialCandles;
  }

  @override
  Widget build(BuildContext context) {
    return SceneLayout(
      chart: chart,
      legend: _legend,
      controls: buildControls(status: Text('交易日（共 $_candleCount 天）')),
    );
  }
}

ChartOption _buildStockOption(
  DataProvider<Map<String, Object?>> provider,
  List<Map<String, Object?>> candles,
) {
  // 使用完整行情的价格范围并预留边距，避免追加数据时价格轴上下跳动
  final minPrice = candles.map((row) => row['min'] as double).reduce(math.min) * 0.98;
  final maxPrice = candles.map((row) => row['max'] as double).reduce(math.max) * 1.02;

  return ChartOption(
    padding: const EdgeInsets.all(16),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            label: AxisLabel(
              hideOverLap: true,
              formatter: (value) {
                final date = DateTime.tryParse('$value');
                return date == null ? '$value' : '${date.month}/${date.day}';
              },
            ),
          ),
          AxisSpec.ofY(
            align: Align.end,
            title: const AxisTitle.ofY('价格（元）'),
            label: AxisLabel(
              formatter: (value) => value is num ? '¥${value.toStringAsFixed(2)}' : '',
            ),
          ),
        ],
      ),
    ],
    marks: [
      BoxMark<Map<String, Object?>>(
        dataProvider: provider,
        boxType: BoxType.candlestick,
        encoders: [
          Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['time']),
          xField(
            'time',
            fieldName: '交易日',
            scale: const ScaleSpec(type: ScaleType.band, innerPadding: 0.35, outerPadding: 0.1),
          ),
          // K 线标记按最低价、实体下沿、实体上沿、最高价同时绘制实体和影线
          Encoder.of(
            dim: Dim.y,
            fieldName: '价格',
            accessor: (row, _) {
              final open = row['start'] as double;
              final close = row['end'] as double;
              return [row['min'], math.min(open, close), math.max(open, close), row['max']];
            },
            scale: ScaleSpec(
              type: ScaleType.linear,
              start0: false,
              domains: [minPrice, maxPrice],
              nice: false,
            ),
          ),
          styleField(
            'trend',
            scale: ScaleSpec(
              type: ScaleType.ordinal,
              domains: _trendColors.keys.toList(),
              ranges: [
                for (final color in _trendColors.values)
                  PaintStyle(fillColor: color, strokeColor: color, strokeWidth: 1),
              ],
            ),
          ),
        ],
        animation: const AnimationSpec(
          enter: AnimData(animation: FadeInAnimation(), duration: _candleDuration, threshold: -1),
          update: AnimData(animation: MorphAnimation(), duration: _candleDuration, threshold: -1),
          exit: null,
        ),
      ),
    ],
    toolTip: sceneTooltip(
      title: '行情详情',
      describe: (row) {
        return (
          title: '${row['time']} · ${row['trend']}',
          desc: [
            '开盘价：${_formatPrice(row['start'])}',
            '收盘价：${_formatPrice(row['end'])}',
            '最低价：${_formatPrice(row['min'])}',
            '最高价：${_formatPrice(row['max'])}',
            '成交量：${row['volume']}',
          ].join('\n'),
          value: row['end'],
        );
      },
    ),
    interactions: [ElementHighlight(), TooltipInteraction(crosshairs: true)],
  );
}

List<Map<String, Object?>> _generateStockData() {
  final random = math.Random(42);
  var currentPrice = 100.0;

  return List.generate(_maxCandles, (index) {
    final double trendBias;
    if (index < 15 || index >= 40) {
      trendBias = random.nextDouble() < 0.7 ? 0.015 : -0.008;
    } else if (index < 30) {
      trendBias = random.nextDouble() < 0.7 ? -0.015 : 0.008;
    } else {
      trendBias = (random.nextDouble() - 0.5) * 0.02;
    }

    const volatility = 0.015;
    final change = (trendBias + (random.nextDouble() - 0.5) * volatility) * currentPrice;
    final open = currentPrice;
    final close = open + change;
    final high = math.max(open, close) + random.nextDouble() * volatility * open * 0.5;
    final low = math.min(open, close) - random.nextDouble() * volatility * open * 0.5;
    final volume = (change.abs() * 2000 + random.nextDouble() * 8000 + 5000).round();
    final roundedClose = _roundPrice(close);
    currentPrice = roundedClose;

    final month = (index ~/ 20 + 1).toString().padLeft(2, '0');
    final day = (index % 20 + 1).toString().padLeft(2, '0');
    return <String, Object?>{
      'index': index,
      'time': '2024-$month-$day',
      'start': open,
      'end': roundedClose,
      'max': _roundPrice(high),
      'min': _roundPrice(low),
      'volume': volume,
      'trend': roundedClose > open ? '上涨' : (roundedClose < open ? '下跌' : '不变'),
    };
  });
}

double _roundPrice(double value) => double.parse(value.toStringAsFixed(2));

String _formatPrice(Object? value) => '¥${(value as num).toStringAsFixed(2)}';

String _candleId(Map<String, Object?> row) => row['time'] as String;
