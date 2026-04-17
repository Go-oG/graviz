import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final customPatternWithGApiExample = ExampleItem.of(
  '使用 G API 自定义 Pattern',
  'assets/previews/style/pattern/custom_pattern_with_g_api.png',
  sourceCode: exampleSources['style/pattern/custom_pattern_with_g_api.dart']!,
  builder: (_) => SizedBox.expand(
    child: FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(width: 563, height: 477, child: Chart(_chart)),
    ),
  ),
);

final _chart = ChartOption(
  animation: AnimationSpec.none,
  padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
  legend: const Legend(show: false),
  coord: [
    Cartesian(
      padding: const EdgeInsets.fromLTRB(10, 4, 15, 4),
      axisStyles: const [
        AxisSpec.ofX(
          title: AxisTitle('name', align: Align.center, labelStyle: _axisTitle),
          label: AxisLabel(style: _axisLabel, rotate: Angle.degrees(45), padding: 6),
          tick: null,
        ),
        AxisSpec.ofY(
          title: AxisTitle.ofY('country', labelStyle: _axisTitle),
          label: AxisLabel(style: _axisLabel, padding: 6),
          tick: null,
        ),
      ],
    ),
  ],
  marks: [
    CellMark<Map<String, Object?>>(
      dataProvider: AssetDataProvider(
        asset: 'assets/data/alipay/68d3f380-089e-4683-ab9e-4493200198f9.json',
      ),
      encoders: [
        xField('name', scale: const ScaleSpec(type: ScaleType.band, innerPadding: 0.04)),
        yField(
          'country',
          scale: const ScaleSpec(type: ScaleType.band, innerPadding: 0.04, sortDomain: true),
        ),
        Encoder.valueOf(dim: Dim.style, value: const Color(0xffedaa53)),
        Encoder.of(dim: Dim.label, accessor: (row, _) => row['value']),
      ],
      tooltip: const Tooltip(
        item: FieldTooltipItemSpec(titleDim: Dim.x, valueDim: Dim.label),
      ),
      shapeBuilder: (_, _, desc) {
        final bounds = desc.boundary.asRect;
        final row = desc.datum!.origin as Map<String, Object?>;
        return _PatternCircle(bounds.center, bounds.shortestSide / 2, row['value'] as num);
      },
    ),
  ],
  interactions: [ElementHighlight(), TooltipInteraction()],
);

const _axisLabel = LabelStyle(
  textStyle: TextStyle(color: Color(0xff929292), fontSize: 11, fontFamily: 'NotoSansSC'),
);
const _axisTitle = LabelStyle(
  textStyle: TextStyle(
    color: Color(0xff202020),
    fontSize: 11,
    fontWeight: FontWeight.w700,
    fontFamily: 'NotoSansSC',
  ),
);

class _PatternCircle extends CircleShape {
  final num value;

  _PatternCircle(Offset center, double radius, this.value) : super(center: center, radius: radius);

  @override
  void onDrawArea(Canvas2 surface, Paint paint) {
    // 数据分为三档纹理，最高一档复用较稀疏的网格。
    final crosshatch = value >= 50;
    final dense = value >= 60 && value < 90;
    final spacing = dense ? 4.0 : 9.0;
    final clip = getPath()!;
    final canvas = surface;
    canvas
      ..save()
      ..clipPath(clip)
      ..drawCircle(center, radius, paint)
      ..translate(center.dx, center.dy);
    final brush = Paint()
      ..color = crosshatch ? const Color(0xff4f301b) : const Color(0xfffce9ce)
      ..strokeWidth = 1.4;
    const diagonal = 0.7071067811865476;
    final texture = Path();
    for (double offset = -radius; offset <= radius; offset += spacing) {
      final a = (offset - radius) * diagonal;
      final b = (offset + radius) * diagonal;
      texture
        ..moveTo(-b, a)
        ..lineTo(-a, b);
      if (crosshatch) {
        texture
          ..moveTo(b, a)
          ..lineTo(a, b);
      }
    }
    PathShape(texture, false).draw(
      canvas,
      null,
      PaintStyle.stroke(strokeColor: brush.color, strokeWidth: brush.strokeWidth),
    );
    canvas.restore();
  }
}
