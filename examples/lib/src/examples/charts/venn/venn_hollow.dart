import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_venn/graviz_venn.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

const _hollowKeys = ['A', 'B', 'C', 'A&B', 'A&C', 'B&C', 'A&B&C'];

const _hollowColors = [
  Color(0xFF0083FB),
  Color(0xFF00C9C7),
  Color(0xFFF78755),
  Color(0xFFD97FFB),
  Color(0xFF7563FB),
  Color(0xFF4FC33D),
  Color(0xFFC18F33),
];

const _hollowData = [
  VennData(sets: ['A'], size: 15),
  VennData(sets: ['B'], size: 12),
  VennData(sets: ['C'], size: 10),
  VennData(sets: ['A', 'B'], size: 2),
  VennData(sets: ['A', 'C'], size: 2),
  VennData(sets: ['B', 'C'], size: 1),
  VennData(sets: ['A', 'B', 'C'], size: 1),
];

const _labelStyle = LabelStyle(
  textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 12, color: Color(0xFF1D2129)),
);

const _legendTextStyle = LabelStyle(
  textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 12, color: Color(0xFF333333)),
);

final _hollowStyles = [
  for (final color in _hollowColors) PaintStyle.stroke(strokeColor: color, strokeWidth: 8),
];

final _legendIconStyles = {
  for (var i = 0; i < _hollowKeys.length; i++)
    _hollowKeys[i]: PaintStyle.stroke(strokeColor: _hollowColors[i].withValues(alpha: 0.7), strokeWidth: 1.8),
};

class _HollowLegendIconSpec extends ShapeSpec {
  const _HollowLegendIconSpec() : super('venn_hollow_legend_icon');

  @override
  Shape build(MarkView view, ShapeDesc desc) {
    final rect = desc.boundary.asRect;
    final path = Path()
      ..moveTo(rect.left + 1, rect.bottom - 1)
      ..arcToPoint(
        Offset(rect.right - 1, rect.bottom - 1),
        radius: Radius.circular(rect.width * 0.45),
        clockwise: true,
      );
    return PathShape(path, false);
  }
}

class _HollowVennShapeSpec extends ShapeSpec {
  final Path path;

  const _HollowVennShapeSpec(this.path) : super('venn_hollow');

  @override
  Shape build(MarkView view, ShapeDesc desc) {
    final bounds = path.getBounds();
    if (bounds.isEmpty) return EmptyShape();
    final shape = PathShape(path.shift(desc.boundary.boxCenter - bounds.center), true);
    if (desc.dash.isNotEmpty) {
      shape.dash = desc.dash;
    }
    return shape;
  }

  @override
  bool operator ==(Object other) => identical(this, other) || other is _HollowVennShapeSpec && identical(path, other.path);

  @override
  int get hashCode => Object.hash(name, identityHashCode(path));
}

class _HollowVennAttr extends ShapeLayoutAttr {
  final Path path;

  _HollowVennAttr(this.path);

  @override
  FutureOr<Shape> toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) {
    return super.toShape(view, element, _HollowVennShapeSpec(path), lineStyle, dash);
  }
}

class _HollowVennLayout extends StaticMarkLayout {
  final VennConfig config;
  final double padding;

  const _HollowVennLayout(this.config, {this.padding = 8});

  @override
  void layout(CoreMarkView view, List<MarkElement> elements) {
    final mark = view.mark as ShapeMark<VennData>;
    if (view.width <= padding * 2 || view.height <= padding * 2) {
      for (final element in elements) {
        element.clearAttr();
      }
      return;
    }
    final results = VennLayout(config).layout(mark.dataProvider.value, view.width, view.height, padding);
    final resultByData = {for (final result in results) result.data: result};
    // 沿绘图区垂直中线镜像，使 A/B 位于上方、C 位于下方
    final mirror = Float64List.fromList([
      1, 0, 0, 0,
      0, -1, 0, 0,
      0, 0, 1, 0,
      0, view.height, 0, 1,
    ]);
    for (final element in elements) {
      if (element is! LeafElement) continue;
      final result = resultByData[element.datum.origin];
      if (result == null) {
        element.clearAttr();
        continue;
      }
      final path = result.toPath().transform(mirror);
      final bounds = path.getBounds();
      element.attr = _HollowVennAttr(path)
        ..x = bounds.center.dx
        ..y = bounds.center.dy
        ..width = bounds.width
        ..height = bounds.height;
    }
  }
}

final vennHollowExample = ExampleItem(
  '空心韦恩图',
  'assets/previews/charts/venn/venn_hollow.png',
  sourceCode: exampleSources['charts/venn/venn_hollow.dart']!,
  option: ChartOption.custom(
    padding: const EdgeInsets.fromLTRB(30, 26, 30, 22),
    legend: Legend(
      position: Position.top,
      align: Align.start,
      maxWidth: null,
      hGap: 14,
      margin: const EdgeInsets.only(bottom: 4),
      icon: const _HollowLegendIconSpec(),
      itemBuilder: DefaultLegendItemBuilder(
        iconSize: const Size(8, 7),
        itemGap: 8,
        textStyle: (_, _) => _legendTextStyle,
        iconStyle: (key, _) => _legendIconStyles[key.value] ?? const PaintStyle.stroke(strokeWidth: 1.8),
      ),
    ),
    marks: [
      vennMark(
        data: _hollowData,
        expectedStyleType: StyleType.side,
        layoutTransform: _HollowVennLayout(VennConfig(), padding: 8),
        encoders: [
          styleOf(
            (datum) => datum.sets.join('&'),
            fieldName: '集合',
            scale: ScaleSpec(domains: _hollowKeys, ranges: _hollowStyles),
          ),
          opacityValue(0.6),
          labelOf((datum) => datum.sets.length < 3 ? datum.sets.join('&') : ''),
        ],
        label: DataLabel.fixed<VennData>(
          position: LabelPosition.inside,
          style: _labelStyle,
          formatter: (datum) => datum.sets.length < 3 ? datum.sets.join('&') : null,
        ),
        tooltip: Tooltip(
          item: TooltipItemSpec.format<VennData>(
            title: (datum) => datum.sets.join('&'),
            value: (datum) => datum.size.round(),
          ),
        ),
      ),
    ],
    interactions: [...Interactions.basic(shared: false), LegendFilter()],
  ),
);
