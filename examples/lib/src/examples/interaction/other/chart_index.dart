import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' show StatefulWidget, State, BuildContext, Widget;
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final chartIndexExample = ExampleItem.of(
  '索引图',
  'assets/previews/interaction/other/chart_index.gif',
  sourceCode: exampleSources['interaction/other/chart_index.dart']!,
  builder: (_) => const _Example(),
);

class _Example extends StatefulWidget {
  const _Example();

  @override
  State<_Example> createState() => _ExampleState();
}

class _ExampleState extends State<_Example> {
  late final _option = _build();

  @override
  Widget build(BuildContext context) => Chart(_option);
}

ChartOption _build() {
  final prices = _IndexData();
  final x = Encoder<_Row>.of(
    dim: Dim.x,
    fieldName: 'Date',
    accessor: (row, _) => row.date,
    scale: const ScaleSpec(timeUnit: TimeUnit.day),
  );
  final y = Encoder<_Row>.of(
    dim: Dim.y,
    fieldName: 'Change in price (%)',
    accessor: (row, _) => row.ratio,
    scale: const ScaleSpec(
      type: ScaleType.log,
      domains: [0.18, 6.5],
      nice: false,
      tickMethod: _PriceTicks(),
    ),
  );
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(18, 18, 38, 20),
    legend: const Legend(icon: ShapeSpec.rect, margin: EdgeInsets.only(bottom: 14)),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(tick: null, label: AxisLabel(formatter: _dateTick, interval: 0)),
          AxisSpec.ofY(
            title: AxisTitle.ofY('↑ Change in price (%)'),
            splitLine: SplitLine(dash: [2, 4]),
            label: AxisLabel(formatter: _tickLabel),
          ),
        ],
      ),
    ],
    marks: [
      LineMark<_Row>(
        dataProvider: prices,
        animation: AnimationSpec.none,
        clip: false,
        tileCache: false,
        encoders: [
          x,
          y,
          Encoder.of(
            dim: Dim.style,
            fieldName: 'Symbol',
            accessor: (row, _) => row.symbol,
            scale: const ScaleSpec(
              ranges: [
                Color(0xFF368AFF),
                Color(0xFF44CCCD),
                Color(0xFFF39159),
                Color(0xFFD687FE),
                Color(0xFF7E6CFC),
              ],
            ),
          ),
        ],
      ),
      PointMark<_Row>(
        dataProvider: TransformDataProvider(
          source: prices,
          converter: (rows) => rows.where((row) => row.last).toList(),
          idGetter: (row) => row.symbol,
        ),
        animation: AnimationSpec.none,
        clip: false,
        tileCache: false,
        encoders: [
          x,
          y,
          Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
          Encoder.of(dim: Dim.label, accessor: (row, _) => row.symbol),
        ],
        label: DataLabel.of(
          dim: Dim.label,
          ignoreViewportClip: true,
          style: (_) => const LabelStyle(
            textStyle: TextStyle(fontSize: 10, color: Color(0xFF62676D), fontFamily: 'NotoSansSC'),
          ),
          position: (_) => LabelPosition.centerRight,
        ),
      ),
    ],
    interactions: [_RebaseOnHover(prices)],
  );
}

String? _tickLabel(Object? value) =>
    value is num && const [.2, .4, .6, .8, 1, 2, 3, 5].contains(value) ? value.toString() : '';

class _PriceTicks implements TickMethod {
  const _PriceTicks();

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) => const [
    .2,
    .4,
    .6,
    .8,
    1,
    2,
    3,
    5,
  ];
}

typedef _Row = ({String symbol, DateTime date, double close, double ratio, bool last});

class _IndexData extends DataProvider<_Row> {
  _IndexData() : super(idGetter: (row) => '${row.symbol}:${row.date.millisecondsSinceEpoch}');

  final _series = <String, List<_Row>>{};
  late DateTime start;
  late DateTime end;
  int _index = 0;

  @override
  Future<List<_Row>> onBuildDataTable() async {
    final data = await AssetDataProvider(asset: 'assets/data/antv/indices.json').onBuildDataTable();
    for (final row in data) {
      final symbol = row['Symbol'] as String;
      final date = DateTime.parse(row['Date'] as String);
      final close = (row['Close'] as num).toDouble();
      (_series[symbol] ??= []).add((
        symbol: symbol,
        date: date,
        close: close,
        ratio: 1,
        last: false,
      ));
    }
    for (final series in _series.values) {
      series.sort((a, b) => a.date.compareTo(b.date));
    }
    final primary = _series.values.first;
    start = primary.first.date;
    end = primary.last.date;
    return _indexed(start);
  }

  DateTime rebase(double fraction) {
    final target = start.add(
      Duration(milliseconds: (end.difference(start).inMilliseconds * fraction).round()),
    );
    final primary = _series.values.first;
    final index = _dateIndex(primary, target);
    final date = primary[index].date;
    if (_index != index) {
      _index = index;
      setData(_indexed(date));
    }
    return date;
  }

  // 每个系列分别使用最接近所选交易日的收盘价作为基准。
  List<_Row> _indexed(DateTime date) => [
    for (final series in _series.values) ..._ratios(series, date),
  ];

  Iterable<_Row> _ratios(List<_Row> series, DateTime date) sync* {
    final base = series[_dateIndex(series, date)].close;
    for (final (index, row) in series.indexed) {
      yield (
        symbol: row.symbol,
        date: row.date,
        close: row.close,
        ratio: row.close / base,
        last: index == series.length - 1,
      );
    }
  }

  int _dateIndex(List<_Row> series, DateTime date) {
    var low = 0;
    var high = series.length - 1;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (series[mid].date.isBefore(date)) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    if (low == 0) return 0;
    return date.difference(series[low - 1].date).abs() < date.difference(series[low].date).abs()
        ? low - 1
        : low;
  }
}

class _RebaseOnHover extends Interaction {
  _RebaseOnHover(this.prices) : super(events: const [TriggerEvent.hover, TriggerEvent.tap]);

  final _IndexData prices;
  late final _moves = FrameCoalescer<(Context, Offset)>(
    callback: ((Context, Offset) input) => _update(input.$1, input.$2),
  );
  @override
  void onInit(Context context) {
    super.onInit(context);
    var shown = false;
    addDispose(
      context.listenerEvent<LifecycleEvent>((event) {
        final view = context.viewManager.coordView;
        if (shown || view == null || event.type != LifecycleType.afterLayout) return;
        shown = true;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (identical(contextOrNull, context) && !context.isDisposed) {
            _update(context, view.windowBox.centerLeft + view.globalOffset);
          }
        });
      }),
    );
  }

  @override
  void onHoverStart(Context c, GestureEvent event) => _moves.call((c, event.position));

  @override
  void onHoverUpdate(Context c, GestureEvent event) => _moves.call((c, event.position));

  @override
  void onTap(Context c, GestureEvent event) => _update(c, event.position);

  @override
  void onDetach(Context context) {
    _moves.cancel();
    super.onDetach(context);
  }

  void _update(Context c, Offset position) {
    final view = c.viewManager.coordView;
    if (view == null || prices.isEmpty) return;
    final plot = view.windowBox.shift(view.globalOffset);
    if (!plot.contains(position)) return;
    final fraction = ((position.dx - plot.left) / plot.width).clamp(0.0, 1.0);
    final date = prices.rebase(fraction);
    final time = date.difference(prices.start).inMilliseconds;
    final duration = math.max(1, prices.end.difference(prices.start).inMilliseconds);
    dispatchAction(
      CoordIndicatorAction.show(
        coord: view.coord,
        position: Offset(plot.left + plot.width * time / duration, plot.center.dy),
        config: const [
          Indicator(
            axisDim: AxisDim.x,
            triggerMode: IndicatorTriggerMode.manual,
            style: PaintStyle.stroke(strokeColor: Color(0xFFBDBDBD)),
            label: LabelStyle(textStyle: TextStyle(fontSize: 10, color: Color(0xFF333333))),
          ),
        ],
      ),
    );
  }
}

String? _dateTick(Object? value) =>
    value is DateTime && value.month == 1 && value.day == 1 ? '${value.year}' : '';
