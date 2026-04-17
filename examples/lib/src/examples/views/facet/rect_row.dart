import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final rectRowExample = ExampleItem.of(
  '行矩形分面',
  'assets/previews/views/facet/rect_row.jpg',
  sourceCode: exampleSources['views/facet/rect_row.dart']!,
  builder: (context) => Center(
    child: AspectRatio(
      aspectRatio: 1280 / 362,
      child: LayoutBuilder(builder: (context, bounds) => Chart(_chart(bounds.maxWidth / 1280))),
    ),
  ),
);

ChartOption _chart(double unit) {
  final data = ConstDataProvider<Map<String, Object?>>(
    const [],
    transform: [
      CustomTransform(
        (_) async => JsonDataProvider(
          await rootBundle.loadString('assets/data/antv/anscombe.json'),
        ).onBuildDataTable(),
      ),
    ],
  );
  final panel = _SeriesPanel(unit);
  return ChartOption(
    animation: AnimationSpec.none,
    padding: EdgeInsets.fromLTRB(53 * unit, 20 * unit, 77 * unit, 62 * unit),
    title: ChartTitle(
      show: true,
      text: 'series',
      padding: EdgeInsets.zero,
      margin: EdgeInsets.only(bottom: 33 * unit),
      textStyle: LabelStyle(
        textStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: math.max(10, 14 * unit)),
      ),
    ),
    legend: const Legend(show: false),
    coord: [panel],
    composition: FacetRect(
      fieldX: const CompositionField('series'),
      coord: [panel.id],
      gap: 29 * unit,
    ),
    marks: [
      PointMark<Map<String, Object?>>(
        coordId: panel.id,
        dataProvider: data,
        expectedStyleType: StyleType.side,
        encoders: [
          xField(
            'x',
            scale: const ScaleSpec(
              domains: [3, 20],
              start0: false,
              nice: false,
              splitCount: 8,
              interval: 2,
            ),
          ),
          yField(
            'y',
            scale: const ScaleSpec(
              domains: [2.8, 13.2],
              start0: false,
              nice: false,
              splitCount: 8,
              interval: 1,
            ),
          ),
          Encoder.valueOf(dim: Dim.width, value: math.max(4, 8 * unit)),
          Encoder.valueOf(dim: Dim.height, value: math.max(4, 8 * unit)),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xff333333)),
          ),
        ],
      ),
    ],
    interactions: [TooltipInteraction(shared: false, clickLock: true)],
  );
}

class _SeriesPanel extends Cartesian {
  _SeriesPanel(this.unit, {super.id});

  final double unit;

  @override
  Coord copyWith({required String id}) => _SeriesPanel(unit, id: id);

  @override
  GridCoordView asCoordView(Context context) {
    final mark = context.compositionRuntime.markCoordMap.entries
        .firstWhere((entry) => entry.value == this)
        .key;
    final series = (mark.dataProvider.value.first as Map)['series'] as int;
    final ticks = AxisLabel(
      padding: 4,
      style: LabelStyle(
        textStyle: TextStyle(fontSize: math.max(8, 14 * unit), color: const Color(0xff74777b)),
      ),
    );
    final title = LabelStyle(
      textStyle: TextStyle(fontSize: math.max(9, 13 * unit), color: const Color(0xff3e3e3e)),
    );
    return _SeriesView(
      context,
      Cartesian(
        id: id,

        axisStyles: [
          AxisSpec.ofX(
            title: series == 4
                ? AxisTitle('x', align: Align.end, nameGap: 4, labelStyle: title)
                : null,
            tick: null,
            splitLine: _grid,
            label: ticks.copyWith(showMaxLabel: false),
          ),
          AxisSpec.ofY(
            title: series == 1 ? AxisTitle.ofY('y', nameGap: 4, labelStyle: title) : null,
            tick: null,
            splitLine: _grid,
            label: series == 1 ? ticks.copyWith(showMinLabel: false, showMaxLabel: false) : null,
          ),
        ],
      ),
      series,
      unit,
    );
  }
}

const _gridStyle = PaintStyle.stroke(strokeColor: Color(0x2674777b));
const _grid = SplitLine(dash: [2, 3], s1: _gridStyle, s2: _gridStyle);

class _SeriesView extends GridCoordView {
  _SeriesView(super.context, super.coord, this.series, this.unit);

  final int series;
  final double unit;

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    final xAxis = axisViewList.where((axis) => axis.axisDim.isX).firstOrNull;
    final yAxis = axisViewList.where((axis) => axis.axisDim == AxisDim.y).firstOrNull;
    layoutParams
      ..leftPadding = -(yAxis?.width ?? 0)
      ..bottomPadding = -(xAxis?.height ?? 0);
    super.onLayout(reason, changed, bounds);
  }

  @override
  void drawForeground(Canvas2 canvas) {
    super.drawForeground(canvas);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xff65686a)
      ..strokeWidth = math.max(1, 1.7 * unit);
    canvas.drawRect(windowBox, paint);
    final caption = Text2(
      text: '$series',
      labelStyle: LabelStyle(
        textStyle: TextStyle(fontSize: math.max(8, 14 * unit), color: const Color(0xff777777)),
      ),
      align: Alignment.bottomCenter,
      alignPoint: windowBox.topCenter.translate(0, -5),
    );
    caption.draw(canvas, null);
    caption.dispose();
  }
}
