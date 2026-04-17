import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final dotsPatternExample = ExampleItem(
  'Dots Pattern',
  'assets/previews/style/pattern/dots_pattern.png',
  sourceCode: exampleSources['style/pattern/dots_pattern.dart']!,
  option: ChartOption(
    legend: const Legend(show: false),
    theme: ChartTheme.light.copyWith(
      palette: const [
        Color(0xffe8bf9e),
        Color(0xfff57663),
        Color(0xfff5e25c),
        Color(0xffe9a838),
        Color(0xff68cbbb),
      ],
    ),
    coord: [
      Theta(
        startAngle: const Angle.degrees(-90),
        innerRadius: const Num.percent(0.27),
        outerRadius: const Num.percent(0.81),
        padding: const EdgeInsets.symmetric(horizontal: 45, vertical: 18),
      ),
    ],
    marks: [
      _PatternInterval(
        tileCache: false,
        clip: false,
        animation: AnimationSpec.none,
        dataProvider: ConstDataProvider(const [
          {'language': 'c', 'value': 526},
          {'language': 'sass', 'value': 220},
          {'language': 'php', 'value': 325},
          {'language': 'elixir', 'value': 561},
          {'language': 'rust', 'value': 54},
        ]),
        encoders: [
          yField('value', scale: const ScaleSpec(nice: false)),
          styleField('language'),
          Encoder.of(dim: Dim.label, accessor: (row, _) => row['language']),
        ],
        transforms: [const StackMarkTransform()],
        label: DataLabel.of(
          dim: Dim.label,
          ignoreViewportClip: true,
          transform: const SpiderLabelLayout(
            radialLength: 13,
            maxRoutingWidth: 12,
            horizontalLength: 9,
          ),
          labelLine: const PaintStyle.stroke(strokeColor: Color(0xffa7b8c7)),
          style: (element) => LabelStyle(
            textStyle: TextStyle(
              color: Color(0xff575d61),
              fontSize: (element.coord!.height * 0.027).clamp(12.0, 23.0),
              fontWeight: FontWeight.w600,
              fontFamily: 'NotoSansSC',
            ),
          ),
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
    super.clip,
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
    return _DotsArc(boundary);
  }
}

class _DotsArc extends ArcShape {
  _DotsArc(PolarBoundary boundary)
    : super(
        center: boundary.center,
        innerRadius: boundary.ir,
        outRadius: boundary.or,
        startAngle: boundary.startAngle,
        sweepAngle: boundary.endAngle - boundary.startAngle,
        padAngle: const Angle.degrees(1.6),
        cornerRadius: 4,
      );

  @override
  bool get isSimpleShape => true;

  @override
  void onDrawArea(Canvas2 canvas, Paint paint) {
    final path = getPath()!;
    final color = paint.color;
    canvas
      ..save()
      ..clipPath(path)
      ..drawPath(path, Paint()..color = Color.lerp(color, const Color(0xffffffff), 0.49)!)
      ..translate(center.dx, center.dy)
      ..rotate(-math.pi / 12);
    final brush = Paint()..color = color;
    for (double y = -outRadius; y <= outRadius; y += 19) {
      for (double x = -outRadius; x <= outRadius; x += 19) {
        canvas.drawCircle(Offset(x, y), 4.8, brush);
      }
    }
    canvas.restore();
  }
}
