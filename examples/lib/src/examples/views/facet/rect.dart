import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final rectExample = ExampleItem.of(
  '矩形分面',
  'assets/previews/views/facet/rect.png',
  sourceCode: exampleSources['views/facet/rect.dart']!,
  builder: (context) => Center(
    child: AspectRatio(
      aspectRatio: 682 / 720,
      child: LayoutBuilder(builder: (context, bounds) => Chart(_options(bounds.maxWidth / 682))),
    ),
  ),
);

const _sexes = ['MALE', 'FEMALE', 'null'];
const _species = ['Adelie', 'Chinstrap', 'Gentoo'];
const _islands = ['Torgersen', 'Biscoe', 'Dream'];
const _colors = [Color(0xff3689ff), Color(0xff45cccc), Color(0xfff08e56)];
ChartOption _options(double unit) {
  final penguins = ConstDataProvider<Map<String, Object?>>(
    const [],
    transform: [
      CustomTransform(
        (_) async => JsonDataProvider(
          await rootBundle.loadString('assets/data/antv/penguins.json'),
        ).onBuildDataTable(),
      ),
      FilterTransform<Map<String, Object?>>(
        (row) => row['culmen_depth_mm'] is num && row['culmen_length_mm'] is num,
      ),
      MapTransform((row) => {...row, 'sex': row['sex']?.toString() ?? 'null'}),
    ],
  );
  final background = TransformDataProvider(
    source: penguins,
    converter: (rows) {
      final occupied = {for (final row in rows) (row['species'], row['sex'])};
      return [
        for (final species in _species)
          for (final sex in _sexes)
            if (occupied.contains((species, sex)))
              for (final row in rows) {...row, 'species': species, 'sex': sex},
      ];
    },
  );
  final panels = ConstDataProvider([
    for (final species in _species)
      for (final sex in _sexes) <String, Object?>{'species': species, 'sex': sex},
  ]);
  final panel = _PenguinPanel(unit);
  const xScale = ScaleSpec(
    domains: [12.6, 21.6],
    start0: false,
    nice: false,
    splitCount: 5,
    interval: 2,
  );
  const yScale = ScaleSpec(
    domains: [32, 59.6],
    start0: false,
    nice: false,
    splitCount: 6,
    interval: 5,
  );
  final positions = <Encoder<Map<String, Object?>>>[
    xField('culmen_depth_mm', scale: xScale),
    yField('culmen_length_mm', scale: yScale),
    Encoder.valueOf(dim: Dim.width, value: 5),
    Encoder.valueOf(dim: Dim.height, value: 5),
  ];
  return ChartOption(
    padding: EdgeInsets.fromLTRB(90 * unit, 93 * unit, 133 * unit, 138 * unit),
    animation: AnimationSpec.none,
    legend: Legend(
      maxWidth: null,
      icon: ShapeSpec.rect,
      offset: Offset(-57 * unit, -47 * unit),
      margin: EdgeInsets.only(bottom: 22 * unit),
      itemBuilder: const DefaultLegendItemBuilder(iconSize: Size.square(7), itemGap: 4),
    ),
    coord: [panel],
    composition: FacetRect(
      fieldX: const CompositionField('sex'),
      fieldY: const CompositionField('species'),
      coord: [panel.id],
      gap: 15 * unit,
    ),
    marks: [
      // 为没有观测值的分面保留网格位置。
      ShapeMark<Map<String, Object?>>(
        id: 'panels',
        coordId: panel.id,
        dataProvider: panels,
        xFun: (_, _) => const Num.percent(.5),
        yFun: (_, _) => const Num.percent(.5),
        encoders: [Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty)],
      ),
      PointMark<Map<String, Object?>>(
        coordId: panel.id,
        dataProvider: background,
        encoders: [
          ...positions,
          Encoder.valueOf(dim: Dim.style, value: const Color(0xffdddddd)),
        ],
      ),
      PointMark<Map<String, Object?>>(
        id: 'island-points',
        coordId: panel.id,
        dataProvider: penguins,
        expectedStyleType: StyleType.side,
        encoders: [
          ...positions,
          styleField(
            'island',
            scale: const ScaleSpec(domains: _islands, ranges: _colors),
          ),
        ],
      ),
    ],
    interactions: [
      LegendFilter(enableHover: false),
      TooltipInteraction(
        shared: false,
        clickLock: true,
        filter: (item) => item.mark.id.startsWith('island-points:'),
      ),
    ],
  );
}

class _PenguinPanel extends Cartesian {
  _PenguinPanel(this.unit, {super.id});

  final double unit;

  @override
  Coord copyWith({required String id}) => _PenguinPanel(unit, id: id);

  @override
  GridCoordView asCoordView(Context context) {
    final marks = context.compositionRuntime.markCoordMap.entries
        .where((entry) => entry.value == this)
        .map((entry) => entry.key);
    final row = marks.first.dataProvider.value.first as Map;
    final species = row['species'] as String;
    final sex = row['sex'] as String;
    final frame = marks.last.dataProvider.isNotEmpty;
    final showX = species == 'Gentoo';
    final showY = sex == 'MALE';
    return _PenguinView(
      context,
      Cartesian(
        id: id,

        axisStyles: [
          AxisSpec.ofX(
            tick: null,
            label: showX ? _ticks : null,
            title: showX && sex == 'null'
                ? const AxisTitle('culmen_depth_mm', nameGap: 3, labelStyle: _axisTitle)
                : null,
          ),
          AxisSpec.ofY(
            tick: null,
            label: showY ? _ticks : null,
            title: showY && species == 'Adelie'
                ? const AxisTitle.ofY('culmen_length_mm', nameGap: 3, labelStyle: _axisTitle)
                : null,
          ),
        ],
      ),
      frame: frame,
      header: species == 'Adelie' ? sex : '',
      rowLabel: sex == 'null' ? species : '',
      unit: unit,
    );
  }
}

const _axisTitle = LabelStyle(textStyle: TextStyle(fontSize: 10, color: Color(0xff4e5156)));
const _ticks = AxisLabel(
  padding: 3,
  interval: 0,
  style: LabelStyle(textStyle: TextStyle(fontSize: 9, color: Color(0xff777777))),
);

class _PenguinView extends GridCoordView {
  _PenguinView(
    super.context,
    super.coord, {
    required this.frame,
    required this.header,
    required this.rowLabel,
    required this.unit,
  });

  final bool frame;
  final String header;
  final String rowLabel;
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
    if (frame) {
      canvas.drawRect(
        windowBox,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = const Color(0xff7f7f7f),
      );
    }
    _caption(canvas, header, windowBox.topCenter.translate(0, -5), Alignment.bottomCenter);
    _caption(canvas, rowLabel, windowBox.centerRight.translate(4, 0), Alignment.centerLeft);
    if (header == 'FEMALE') {
      _caption(
        canvas,
        'sex',
        windowBox.topCenter.translate(0, -15 - 17 * unit),
        Alignment.bottomCenter,
      );
    }
    if (rowLabel == 'Chinstrap') {
      _caption(
        canvas,
        'species',
        windowBox.centerRight.translate(78 * unit + 10, 0),
        Alignment.center,
        angle: const Angle.degrees(-90),
      );
    }
  }

  void _caption(
    Canvas2 canvas,
    String text,
    Offset at,
    Alignment align, {
    Angle angle = Angle.zero,
  }) {
    if (text.isEmpty) return;
    final caption = Text2(
      text: text,
      align: align,
      alignPoint: at,
      labelStyle: LabelStyle(
        rotate: angle,
        textStyle: const TextStyle(fontSize: 9, color: Color(0xff777777)),
      ),
    );
    caption.draw(canvas, null);
    caption.dispose();
  }
}
