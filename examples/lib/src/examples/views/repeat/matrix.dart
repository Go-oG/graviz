import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final matrixExample = ExampleItem.of(
  '重复矩阵',
  'assets/previews/views/repeat/matrix.png',
  sourceCode: exampleSources['views/repeat/matrix.dart']!,
  builder: (context) => Center(
    child: AspectRatio(
      aspectRatio: 822 / 795,
      child: LayoutBuilder(builder: (context, bounds) => Chart(_options(bounds.maxWidth / 822))),
    ),
  ),
);

const _fields = ['culmen_length_mm', 'culmen_depth_mm', 'flipper_length_mm', 'body_mass_g'];
const _species = ['Adelie', 'Chinstrap', 'Gentoo'];
const _colors = [Color(0xff3689ff), Color(0xff45cccc), Color(0xfff08e56)];
ChartOption _options(double unit) {
  final data = ConstDataProvider<Map<String, Object?>>(
    const [],
    transform: [
      CustomTransform(
        (_) async => JsonDataProvider(
          await rootBundle.loadString('assets/data/antv/penguins.json'),
        ).onBuildDataTable(),
      ),
      FilterTransform<Map<String, Object?>>((row) => _fields.every((field) => row[field] is num)),
    ],
  );
  final panel = _MeasurePanel(unit);
  final scatter = PointMark<Map<String, Object?>>(
    coordId: panel.id,
    dataProvider: data,
    expectedStyleType: StyleType.side,
    encoders: [
      xField(_fields.first, scale: const ScaleSpec(start0: false, nice: false, outerPadding: .04)),
      yField(_fields.first, scale: const ScaleSpec(start0: false, nice: false, outerPadding: .04)),
      styleField(
        'species',
        scale: const ScaleSpec(domains: _species, ranges: _colors),
      ),
      Encoder.valueOf(dim: Dim.width, value: math.max(3, 7 * unit)),
      Encoder.valueOf(dim: Dim.height, value: math.max(3, 7 * unit)),
    ],
  );
  return ChartOption(
    padding: EdgeInsets.fromLTRB(82 * unit, 38 * unit, 41 * unit, 72 * unit),
    animation: AnimationSpec.none,
    legend: Legend(
      maxWidth: null,
      icon: ShapeSpec.rect,
      offset: Offset(-60 * unit, 0),
      margin: EdgeInsets.only(bottom: 7 * unit),
      itemBuilder: const DefaultLegendItemBuilder(iconSize: Size.square(7), itemGap: 4),
    ),
    coord: [panel],
    marks: [scatter],
    composition: RepeatMatrix(
      xFields: [for (final field in _fields) CompositionField(field)],
      yFields: [for (final field in _fields.reversed) CompositionField(field)],
      marks: [scatter],
      coord: [panel],
      gap: 18 * unit,
    ),
    interactions: [
      LegendFilter(enableHover: false),
      TooltipInteraction(shared: false, clickLock: true),
    ],
  );
}

class _MeasurePanel extends Cartesian {
  _MeasurePanel(this.unit, {super.id});

  final double unit;

  @override
  Coord copyWith({required String id}) => _MeasurePanel(unit, id: id);

  @override
  GridCoordView asCoordView(Context context) {
    final mark = context.compositionRuntime.markCoordMap.entries
        .firstWhere((entry) => entry.value == this)
        .key;
    final x = mark.encoders.firstWhere((encoder) => encoder.dim == Dim.x).fieldName!;
    final y = mark.encoders.firstWhere((encoder) => encoder.dim == Dim.y).fieldName!;
    final firstCol = x == _fields.first;
    final lastRow = y == _fields.first;
    final narrow = unit < .55;
    final label = AxisLabel(
      padding: 3,
      style: LabelStyle(
        textStyle: TextStyle(fontSize: math.max(8, 13 * unit), color: const Color(0xff75787c)),
      ),
      formatter: (value) => (value as num).round().toString(),
    );
    final titleStyle = LabelStyle(
      textStyle: TextStyle(fontSize: math.max(8, 12 * unit), color: const Color(0xff4c5055)),
    );
    return _MeasureView(
      context,
      Cartesian(
        id: id,

        axisStyles: [
          AxisSpec.ofX(
            label: lastRow ? label : null,
            title: lastRow
                ? AxisTitle(
                    narrow ? _shortTitle(x, showUnits: true) : x,
                    align: Align.center,
                    nameGap: 3,
                    labelStyle: titleStyle,
                  )
                : null,
            tick: null,
            splitLine: _grid,
          ),
          AxisSpec.ofY(
            label: firstCol ? label : null,
            title: firstCol
                ? AxisTitle.ofY(
                    narrow ? _shortTitle(y, showUnits: unit >= .42) : y,
                    nameGap: 3,
                    labelStyle: titleStyle,
                  )
                : null,
            tick: null,
            splitLine: _grid,
          ),
        ],
      ),
      unit,
    );
  }
}

String _shortTitle(String field, {required bool showUnits}) {
  final name = switch (field) {
    'culmen_length_mm' => 'Bill L',
    'culmen_depth_mm' => 'Bill D',
    'flipper_length_mm' => 'Flipper',
    _ => 'Mass',
  };
  return showUnits ? '$name (${field == 'body_mass_g' ? 'g' : 'mm'})' : name;
}

const _grid = SplitLine(dash: [2, 3]);

class _MeasureView extends GridCoordView {
  _MeasureView(super.context, super.coord, this.unit);

  final double unit;

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    // 外侧坐标轴使用整张图的留白，矩阵中的绘图区保持等宽等高。
    final yAxis = axisViewList.where((axis) => axis.axisDim == AxisDim.y).firstOrNull;
    final xAxis = axisViewList.where((axis) => axis.axisDim.isX).firstOrNull;
    layoutParams
      ..leftPadding = -(yAxis?.width ?? 0)
      ..topPadding = 3.5 * unit
      ..bottomPadding = 3.5 * unit - (xAxis?.height ?? 0);
    super.onLayout(reason, changed, bounds);
  }

  @override
  void drawForeground(Canvas2 canvas) {
    super.drawForeground(canvas);
    canvas.drawRect(
      windowBox,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, 1.5 * unit)
        ..color = const Color(0xff7f7f7f),
    );
  }
}
