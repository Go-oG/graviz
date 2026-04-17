import 'dart:math' as math;

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

const _paper = Color(0xfffefefe);
const _ink = Color(0xff111111);
const _solid = {'5-9', '40-44', '80-84'};

final radialExample = ExampleItem(
  '手绘饼图',
  'assets/previews/style/rough/radial.png',
  sourceCode: exampleSources['style/rough/radial.dart']!,
  option: ChartOption(
    legend: const Legend(show: false),
    coord: [Theta(outerRadius: const Num.percent(0.96), startAngle: const Angle.degrees(-90))],
    marks: [
      _PatternInterval(
        animation: AnimationSpec.none,
        tileCache: false,
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/79fd9317-d2af-4bc4-90fa-9d07357398fd.csv',
        ),
        encoders: [
          yField('value', scale: const ScaleSpec(nice: false)),
          seriesField('name'),
          Encoder.valueOf(dim: Dim.style, value: _paper),
          Encoder.of(dim: Dim.label, accessor: (row, _) => '${row['name']}\n${row['value']}'),
        ],
        transforms: [const StackMarkTransform()],
        label: DataLabel.of(
          dim: Dim.label,
          position: (_) => LabelPosition.inside,
          offset: (element) {
            final boundary = element.boundary;
            if (boundary is! PolarBoundary) return Offset.zero;
            return CoordUtil.circlePoint(
              boundary.or * 0.12,
              (boundary.startAngle + boundary.endAngle) / 2,
            );
          },
          style: (element) {
            final row = (element as LeafElement).datum.origin as Map<String, Object?>;
            return LabelStyle(
              textStyle: TextStyle(
                color: _solid.contains(row['name']) ? _paper : _ink,
                fontFamily: 'NotoSansSC',
                fontSize: (element.coord!.height * 0.018).clamp(8.0, 15.0),
                height: 1,
                fontWeight: FontWeight.w600,
              ),
            );
          },
        ),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction()],
  ),
);

// 保留区间标记的堆叠和极坐标布局，在布局生成扇区后替换绘制方式。
class _PatternInterval extends IntervalMark<Map<String, Object?>> {
  _PatternInterval({
    required super.encoders,
    required super.dataProvider,
    super.transforms,
    super.label,
    super.tileCache,
    super.animation,
  });

  @override
  MarkLayout get layoutTransform => const _PatternLayout();
}

class _PatternLayout extends IntervalLayout {
  const _PatternLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elements) {
    super.layout(view, elements);
    for (final element in elements) {
      final attr = element.attr;
      if (attr is NormalizedArcAttr && attr is! _PatternArcAttr) {
        element.attr = _PatternArcAttr(attr);
      }
    }
  }
}

class _PatternArcAttr extends NormalizedArcAttr {
  _PatternArcAttr(NormalizedArcAttr attr)
    : super(
        startAngle: attr.startAngle,
        endAngle: attr.endAngle,
        innerRadius: attr.innerRadius,
        outerRadius: attr.outerRadius,
      ) {
    corner = attr.corner;
    padAngle = attr.padAngle;
  }

  @override
  Future<Shape> toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) async {
    final shape = await super.toShape(view, element, shapeType, lineStyle, dash);
    if (shape is! ArcShape) return shape;
    final boundary = shape.boundary as PolarBoundary;
    shape.dispose();
    final datum = (element as LeafElement).datum;
    final row = datum.origin as Map<String, Object?>;
    return _InkSector(boundary, datum.index, _solid.contains(row['name']));
  }
}

class _InkSector extends ArcShape {
  final int index;
  final bool solid;
  late final Path _outline = _sketchedOutline();
  late final Path _texture = _buildTexture();

  _InkSector(PolarBoundary boundary, this.index, this.solid)
    : super(
        center: boundary.center,
        outRadius: boundary.or,
        startAngle: boundary.startAngle,
        sweepAngle: boundary.endAngle - boundary.startAngle,
      );

  @override
  bool get isSimpleShape => true;

  @override
  void onDrawArea(Canvas2 canvas, Paint paint) {
    final ink = Paint()
      ..color = _ink
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas
      ..drawPath(_outline, solid ? (Paint()..color = _ink) : paint)
      ..save()
      ..clipPath(_outline);
    if (!solid) {
      canvas.drawPath(_texture, index % 5 == 3 ? (Paint()..color = _ink) : ink);
    }
    canvas
      ..restore()
      ..drawPath(_outline, ink..strokeWidth = 6.0);
  }

  Path _sketchedOutline() {
    final outline = Path();
    final random = math.Random(index);
    for (final contour in getPath()!.computeMetrics()) {
      final steps = (contour.length / 23).ceil();
      for (var i = 0; i <= steps; i++) {
        final tangent = contour.getTangentForOffset(contour.length * i / steps)!;
        final jitter = i == 0 || i == steps ? 0.0 : (random.nextDouble() - 0.5) * 7;
        final point = tangent.position + Offset(-tangent.vector.dy, tangent.vector.dx) * jitter;
        if (i == 0) {
          outline.moveTo(point.dx, point.dy);
        } else {
          outline.lineTo(point.dx, point.dy);
        }
      }
      outline.close();
    }
    return outline;
  }

  Path _buildTexture() {
    final bounds = boundary.asRect.inflate(4);
    final random = math.Random(index);
    final texture = Path();
    final kind = index % 5;
    if (kind == 3) {
      for (var y = bounds.top; y < bounds.bottom; y += 21) {
        for (var x = bounds.left; x < bounds.right; x += 21) {
          texture.addOval(
            Rect.fromCircle(
              center: Offset(x + random.nextDouble() * 6, y + random.nextDouble() * 6),
              radius: 1.4 + random.nextDouble() * 2.6,
            ),
          );
        }
      }
      return texture;
    }
    if (kind == 4) {
      for (var x = bounds.left; x < bounds.right + 14; x += 22) {
        texture.moveTo(x, bounds.top);
        for (var y = bounds.top; y < bounds.bottom; y += 15) {
          texture
            ..lineTo(x - y.remainder(2), y)
            ..lineTo(x + 11 + random.nextDouble() * 3, y)
            ..lineTo(x + 11, y + 15);
        }
      }
      return texture;
    }
    for (var x = bounds.left - bounds.height; x < bounds.right; x += kind == 0 ? 18 : 24) {
      texture
        ..moveTo(x, bounds.bottom)
        ..lineTo(x + bounds.height * 0.48 + random.nextDouble() * 4, bounds.top);
      if (kind == 2) {
        texture
          ..moveTo(2 * bounds.left + bounds.height - x, bounds.bottom)
          ..lineTo(2 * bounds.left + bounds.height * 0.52 - x, bounds.top);
      }
    }
    return kind == 1 ? texture.dashPath(const [16, 12]) : texture;
  }
}
