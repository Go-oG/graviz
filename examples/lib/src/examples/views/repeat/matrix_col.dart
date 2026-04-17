import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final matrixColExample = ExampleItem.of(
  '列重复矩阵',
  'assets/previews/views/repeat/matrix_col.png',
  sourceCode: exampleSources['views/repeat/matrix_col.dart']!,
  builder: (context) => Center(
    child: AspectRatio(
      aspectRatio: 317 / 728,
      child: LayoutBuilder(builder: (context, bounds) => Chart(_options(bounds.maxWidth / 317))),
    ),
  ),
);

const _months = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11'];
const _locations = ['Seattle', 'New York'];
const _colors = [Color(0xff3689ff), Color(0xff45cccc)];
const _measures = ['temp_max', 'precipitation', 'wind'];
ChartOption _options(double unit) {
  final weather = ConstDataProvider<Map<String, Object?>>(
    const [],
    transform: [
      CustomTransform(
        (_) async => JsonDataProvider(
          await rootBundle.loadString('assets/data/antv/weather.json'),
        ).onBuildDataTable(),
      ),
      MapTransform((row) {
        final date = DateTime.parse(row['date'].toString()).toUtc();
        return {...row, 'month': '${date.month - 1}'};
      }),
      const AggregateTransform(
        fields: _measures,
        operations: [AggregateOp.mean, AggregateOp.mean, AggregateOp.mean],
        asFields: _measures,
        groupBy: ['month', 'location'],
      ),
    ],
  );
  final panel = _WeatherPanel();
  final trend = _WeatherLine(
    coordId: panel.id,
    dataProvider: weather,
    encoders: [
      xField('month', scale: const ScaleSpec(domains: _months)),
      yField('temp_max'),
      styleField(
        'location',
        scale: const ScaleSpec(domains: _locations, ranges: _colors),
      ),
    ],
  );
  return ChartOption(
    padding: EdgeInsets.fromLTRB(72 * unit, 42 * unit, 36 * unit, 79 * unit),
    animation: AnimationSpec.none,
    legend: Legend(
      icon: ShapeSpec.rect,
      maxWidth: null,
      offset: Offset(-58 * unit, -5 * unit),
      margin: EdgeInsets.only(bottom: 9 * unit),
      itemBuilder: DefaultLegendItemBuilder(
        iconSize: const Size.square(8),
        itemGap: 4,
        iconStyle: (key, _) =>
            PaintStyle.fill(fillColor: _colors[_locations.indexOf(key.value.toString())]),
      ),
    ),
    coord: [panel],
    marks: [trend],
    composition: RepeatMatrix(
      xFields: const [CompositionField('month')],
      yFields: [for (final measure in _measures) CompositionField(measure)],
      marks: [trend],
      coord: [panel],
      gap: 20 * unit,
    ),
    interactions: [LegendFilter(enableHover: false)],
  );
}

class _WeatherLine extends LineMark<Map<String, Object?>> {
  _WeatherLine({required super.coordId, required super.dataProvider, required super.encoders});

  @override
  List<Encoder<Map<String, Object?>>> copyEncoders(Map<Dim, CompositionField> fields) {
    final encoders = super.copyEncoders(fields);
    final measure = fields[Dim.y];
    if (measure == null) return encoders;

    // 三个度量使用各自的单位和上界，纵轴统一从 0 起算。
    final scale = switch (measure.name) {
      'temp_max' => const ScaleSpec(domains: [0, 29.5], interval: 5, nice: false),
      'precipitation' => const ScaleSpec(domains: [0, 5.36], interval: 1, nice: false),
      _ => const ScaleSpec(domains: [0, 5.8], interval: 1, nice: false),
    };
    return [
      for (final encoder in encoders)
        if (encoder.dim == Dim.y) yField(measure.name, scale: scale) else encoder,
    ];
  }
}

class _WeatherPanel extends Cartesian {
  _WeatherPanel({super.id});

  @override
  Coord copyWith({required String id}) => _WeatherPanel(id: id);

  @override
  GridCoordView asCoordView(Context context) {
    final mark = context.compositionRuntime.markCoordMap.entries
        .firstWhere((entry) => entry.value == this)
        .key;
    final field = mark.encoders.firstWhere((encoder) => encoder.dim == Dim.y).fieldName;
    final last = field == 'wind';
    return _WeatherView(
      context,
      Cartesian(
        id: id,

        axisStyles: [
          AxisSpec.ofX(
            tick: null,
            label: last ? _ticks : null,
            title: last
                ? const AxisTitle('date', align: Align.center, nameGap: 5, labelStyle: _names)
                : null,
          ),
          AxisSpec.ofY(
            tick: null,
            label: _ticks,
            splitLine: const SplitLine(dash: [2, 3]),
            title: AxisTitle.ofY('mean of $field', nameGap: 4, labelStyle: _names),
          ),
        ],
      ),
    );
  }
}

const _ticks = AxisLabel(
  padding: 3,
  interval: 0,
  labelExtendSize: 13,
  style: LabelStyle(textStyle: TextStyle(fontSize: 9, color: Color(0xff777777))),
);
const _names = LabelStyle(textStyle: TextStyle(fontSize: 10, color: Color(0xff575a5e)));

class _WeatherView extends GridCoordView {
  _WeatherView(super.context, super.coord);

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
    canvas.drawRect(
      windowBox,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xff696b6e),
    );
  }
}
