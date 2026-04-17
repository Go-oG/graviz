import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final chartViewStyleExample = ExampleItem.of(
  '图表视图样式',
  'assets/previews/views/single/chart_view_style.png',
  sourceCode: exampleSources['views/single/chart_view_style.dart']!,
  builder: (context) => FittedBox(
    fit: BoxFit.contain,
    child: SizedBox(
      width: 700,
      height: 600,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Color(0xffdceefe),
          borderRadius: BorderRadius.all(Radius.circular(55)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(38),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xffecf6fe),
              border: Border.all(color: const Color(0xffffff00), width: 4),
            ),
            child: Chart(_option),
          ),
        ),
      ),
    ),
  ),
);

const _blueGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xe61890ff), Color(0xe67ec2f3), Color(0xe6ffffff)],
);
const _mainGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xbf1890ff), Color(0xbf7ec2f3), Color(0xbfffffff)],
);
const _warmGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xffffadad), Color(0xffffd6a5), Color(0xfffdffb6)],
);
const _gridStroke = PaintStyle.stroke(strokeColor: Color(0x22768796));
const _grid = SplitLine(dash: [3, 4], s1: _gridStroke, s2: _gridStroke);
const _labels = AxisLabel(
  padding: 6,
  style: LabelStyle(textStyle: TextStyle(fontSize: 12, color: Color(0xff8f969e))),
);
final _option = _chart();

ChartOption _chart() {
  final coord = _StyleCoord();
  final data = _StockDataProvider();
  final position = <Encoder<Map<String, Object?>>>[
    Encoder.of(
      dim: Dim.x,
      fieldName: 'date',
      accessor: (row, _) => _calendarYear(DateTime.parse(row['date'] as String)),
      scale: const ScaleSpec(start0: false, nice: false, interval: 1),
    ),
    yField('close', scale: const ScaleSpec(domains: [0, 636.23], nice: false, interval: 100)),
  ];
  // 面积图由一整块图形绘制，透明散点提供按交易日定位的交互锚点。
  final anchors = PointMark<Map<String, Object?>>(
    coordId: coord.id,
    dataProvider: data,
    encoders: [
      ...position,
      Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
    ],
  );
  return ChartOption(
    animation: AnimationSpec.none,
    theme: ChartTheme.light.copyWith(background: const Color(0x00000000)),
    legend: const Legend(show: false),
    toolTip: const Tooltip(title: 'AAPL', item: CallbackTooltipItemSpec(_stockTooltip)),
    composition: CoordComposition(coord.id),
    coord: [coord],
    marks: [
      AreaMark<Map<String, Object?>>(
        coordId: coord.id,
        animation: AnimationSpec.none,
        dataProvider: data,
        encoders: [
          ...position,
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillGradient: _blueGradient),
          ),
        ],
      ),
      anchors,
    ],
    interactions: [_TradingDayTooltip(anchors)],
  );
}

double _calendarYear(DateTime date) {
  final start = DateTime.utc(date.year);
  final end = DateTime.utc(date.year + 1);
  return date.year + date.difference(start).inDays / end.difference(start).inDays;
}

class _TradingDayTooltip extends TooltipInteraction {
  _TradingDayTooltip(this.anchors) : super(shared: true, clickLock: true);

  final Mark anchors;

  @override
  Iterable<MarkView> markViewsOfCoord(CoordView coord) =>
      super.markViewsOfCoord(coord).where((view) => identical(view.mark, anchors));
}

TooltipItem? _stockTooltip(Context context, MarkView view, MarkElement element, Tooltip tooltip) {
  if (element is! LeafElement) return null;
  final row = element.datum.origin as Map<String, Object?>;
  final date = (row['date'] as String).substring(0, 10);
  final close = row['close'] as num;
  return TooltipItem(
    title: date,
    desc: close.toStringAsFixed(2),
    value: close,
    titleStyle: tooltip.getItemTitleStyle(context),
    descStyle: tooltip.getItemDescStyle(context),
    element: element,
    markIndex: element.datum.markIndex,
    shape: ShapeSpec.rect,
    style: const PaintStyle.fill(fillColor: Color(0xff7ec2f3)),
  );
}

class _StyleCoord extends Cartesian {
  _StyleCoord()
    : super(
        padding: const EdgeInsets.fromLTRB(5, 87, 87, 52),
        axisStyles: [
          AxisSpec.ofX(
            offset: 15,
            label: _labels.copyWith(formatter: (value) => (value as num).toInt().toString()),
            splitLine: _grid,
          ),
          const AxisSpec.ofY(
            offset: 15,
            title: AxisTitle.ofY(
              'close',
              nameGap: 6.5,
              labelStyle: LabelStyle(textStyle: TextStyle(fontSize: 12, color: Color(0xff303842))),
            ),
            label: _labels,
            splitLine: _grid,
          ),
        ],
      );

  @override
  GridCoordView asCoordView(Context context) => _StyleView(context, this);
}

class _StyleView extends GridCoordView {
  _StyleView(super.context, super.coord);

  @override
  void onDrawBackground(Canvas2 canvas) {
    super.onDrawBackground(canvas);
    final main = windowBox.inflate(15);
    canvas.drawRect(main, Paint()..shader = _mainGradient.createShader(main));
    canvas.drawRect(
      windowBox.shift(const Offset(4, 5)),
      Paint()
        ..color = const Color(0xc55d5d5d)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawRect(windowBox, Paint()..shader = _warmGradient.createShader(windowBox));
  }
}

class _StockDataProvider extends DataProvider<Map<String, Object?>> {
  @override
  Future<List<Map<String, Object?>>> onBuildDataTable() async {
    final json = await rootBundle.loadString('assets/data/antv/aapl.json');
    return JsonDataProvider(json).onBuildDataTable();
  }
}
