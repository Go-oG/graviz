import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final tooltipCrosshairsExample = ExampleItem(
  '十字辅助线',
  'assets/previews/components/tooltip/tooltip_crosshairs.png',
  sourceCode: exampleSources['components/tooltip/tooltip_crosshairs.dart']!,
  option: _chart(),
);

ChartOption _chart() {
  final prices = AssetDataProvider(asset: 'assets/data/antv/indices.json');
  final axes = <Encoder<Map<String, Object?>>>[
    Encoder.of(
      dim: Dim.x,
      fieldName: 'Date',
      accessor: (row, _) => DateTime.parse(row['Date'].toString()),
      scale: const ScaleSpec(timeUnit: TimeUnit.day),
    ),
    yField(
      'Close',
      scale: const ScaleSpec(domains: [.5, 6.15], start0: false, nice: false, interval: 1),
    ),
  ];
  const normalize = NormalizeMarkTransform(
    basis: NormalizeType.first,
    groupBy: [Dim.series],
    clamp: false,
  );
  final line = LineMark<Map<String, Object?>>(
    dataProvider: prices,
    encoders: [
      ...axes,
      seriesField('Symbol'),
      styleField(
        'Symbol',
        scale: const ScaleSpec(domains: _symbols, ranges: _colors),
      ),
    ],
    transforms: const [normalize],
    clip: false,
  );
  // 为每个交易日提供提示锚点，折线路径只负责展示走势。
  final anchors = PointMark<Map<String, Object?>>(
    dataProvider: prices,
    encoders: [
      ...axes,
      seriesField('Symbol'),
      Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
    ],
    transforms: const [normalize],
    label: DataLabel(
      selector: LastLabelSelector(),
      text: (element) => LabelFormatters.ofDim(element, Dim.series),
      position: (_) => LabelPosition.centerRight,
      ignoreViewportClip: true,
      style: (_) => const LabelStyle(textStyle: TextStyle(fontSize: 9, color: Color(0xff777777))),
    ),
    clip: false,
  );
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(12, 10, 32, 12),
    animation: AnimationSpec.none,
    legend: const Legend(
      show: false,
      maxWidth: null,
      itemBuilder: DefaultLegendItemBuilder(iconSize: Size(9, 3)),
    ),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle("Date", align: Align.center),
            tick: null,
            label: AxisLabel(formatter: _year, interval: 0),
            splitLine: SplitLine(dash: [2, 3], styleFun: _dateGrid),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('Close'),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [line, anchors],
    toolTip: Tooltip(
      minWidth: 155,
      transitionDuration: Duration.zero,
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final datum = leaf.datum;
        final row = datum.origin as Map<String, Object?>;
        final value = row["Close"] as num;
        return TooltipItem(
          title: row['Symbol'].toString(),
          desc: value.toStringAsFixed(2),
          value: value,
          shape: ShapeSpec.circle,
          element: leaf,
          markIndex: datum.markIndex,
          style: PaintStyle.fill(fillColor: _colors[_symbols.indexOf(row['Symbol'].toString())]),
          titleStyle: tooltip.getItemTitleStyle(context),
          descStyle: tooltip.getItemDescStyle(context),
        );
      }),
    ),
    interactions: [_PreviewTooltip(anchors)],
  );
}

const _symbols = ['AAPL', 'AMZN', 'GOOG', 'IBM', 'MSFT'];
const _colors = [
  Color(0xff3285f9),
  Color(0xff40c5c8),
  Color(0xfff39159),
  Color(0xffd687fe),
  Color(0xff7e6cfc),
];

String _year(Object? value) =>
    value is DateTime && value.month == 1 && value.day == 1 ? '${value.year}' : '';

class _PreviewTooltip extends TooltipInteraction {
  _PreviewTooltip(this.mark)
    : super(
        shared: true,
        crosshairs: true,
        clickLock: true,
        indicators: const [
          Indicator(
            axisDim: AxisDim.x,
            label: LabelStyle(show: false),
            style: PaintStyle.stroke(strokeColor: Color(0xff778bff)),
          ),
          Indicator(
            axisDim: AxisDim.y,
            label: LabelStyle(show: false),
            style: PaintStyle.stroke(strokeColor: Color(0xffff7272)),
          ),
        ],
      );

  final Mark mark;

  @override
  Iterable<MarkView> markViewsOfCoord(CoordView coord) =>
      super.markViewsOfCoord(coord).where((view) => identical(view.mark, mark));

  @override
  void onInit(Context context) {
    super.onInit(context);
    var shown = false;
    addDispose(
      context.listenerEvent<LifecycleEvent>((event) {
        if (shown || event.type != LifecycleType.afterRender) return;
        final view = context.viewManager.markViewMap[mark];
        final element = view
            ?.getAllElements()
            .whereType<LeafElement>()
            .where(
              (element) =>
                  element.datum.rowDimData(Dim.x) == DateTime.utc(2017, 7, 17) &&
                  element.datum.rowDimData(Dim.series) == 'AMZN',
            )
            .firstOrNull;
        if (view == null || element == null) return;
        shown = true;
        final position = view.localToGlobal(element.boundary.boxCenter, includeScroll: true);
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (isDisposed) return;
          onHoverUpdate(
            context,
            GestureEvent(
              type: GestureType.hoverMove,
              rawEvent: PointerHoverEvent(position: position),
            ),
          );
        });
      }),
    );
  }
}

PaintStyle _dateGrid(ScaleData tick) => _year(tick.value).isEmpty
    ? PaintStyle.empty
    : const PaintStyle.stroke(strokeColor: Color(0xffeeeeee));
