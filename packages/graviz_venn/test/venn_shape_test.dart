import 'dart:math';

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;
import 'package:graviz_venn/graviz_venn.dart';
import 'package:graviz_venn/src/model.dart' show VennStats;
import 'package:graviz_venn/src/venn_util.dart';

void main() {
  final cases = <String, List<VennCircle>>{
    '单圆': [VennCircle(0, 0, 10)],
    '完全包含': [VennCircle(0, 0, 20), VennCircle(3, 2, 5)],
    '两圆交集': [VennCircle(0, 0, 10), VennCircle(10, 0, 10)],
    '包含大弧的交集': [VennCircle(0, 0, 10), VennCircle(7, 0, 5)],
    '三圆交集': [VennCircle(0, 0, 10), VennCircle(10, 0, 10), VennCircle(5, 5 * sqrt(3), 10)],
    '分离的圆': [VennCircle(0, 0, 5), VennCircle(20, 0, 5)],
    '外切的圆': [VennCircle(0, 0, 5), VennCircle(10, 0, 5)],
    '零半径': [VennCircle(0, 0, 0)],
  };

  for (final entry in cases.entries) {
    test('${entry.key}的路径命中与圆交集一致', () {
      final result = _result(entry.value);
      final shape = VennShape(result);
      final path = result.toPath();
      for (double x = -21.13; x < 27; x += 0.7) {
        for (double y = -21.27; y < 22; y += 0.7) {
          final point = fw.Offset(x, y);
          final distances = entry.value.map((c) => (point - fw.Offset(c.x, c.y)).distance - c.radius);
          // 跳过浮点路径近似可能影响的边界采样点
          if (distances.any((d) => d.abs() < 0.01)) {
            continue;
          }
          final inside = distances.every((d) => d < 0);
          expect(path.contains(point), inside, reason: '$point');
          expect(shape.contains(point), inside, reason: '$point');
        }
      }
      expect(path.computeMetrics().every((m) => m.isClosed), isTrue);
      expect(shape.boundary.asRect, result.bounds);
    });
  }

  test('移动图形时同步路径、边界和标签位置', () {
    final result = _result([VennCircle(20, 30, 10)], textCenter: VennPoint(17, 30));
    final shape = VennShape(result, center: const fw.Offset(120, 130));
    expect(shape.boundary.asRect, const fw.Rect.fromLTRB(110, 120, 130, 140));
    expect(shape.contains(const fw.Offset(120, 130)), isTrue);
    expect(shape.contains(const fw.Offset(20, 30)), isFalse);
    expect(shape.labelPosition(LabelPosition.center).position, const fw.Offset(117, 130));
    expect(shape.labelPosition(LabelPosition.inside).position, const fw.Offset(117, 130));
    expect(shape.labelPosition(LabelPosition.top).position, const fw.Offset(120, 120));
    shape.scaleX = 2;
    expect(shape.labelPosition(LabelPosition.center).position, const fw.Offset(114, 130));
  });

  test('不同区域的 ShapeSpec 不会被合并', () {
    final a = _result([VennCircle(0, 0, 10)]);
    final b = _result([VennCircle(20, 0, 5)]);
    expect({VennShapeSpec(a), VennShapeSpec(a), VennShapeSpec(b)}, hasLength(2));
  });

  testWidgets('快捷入口按实际绘图区尺寸布局并响应容器缩放', (tester) async {
    final builtResults = <VennData, VennResult>{};
    final mark = vennMark(
      data: const [
        VennData(sets: ['A'], size: 100),
        VennData(sets: ['B'], size: 80),
        VennData(sets: ['A', 'B'], size: 30),
      ],
      encoders: [
        Encoder.of(
          dim: Dim.style,
          accessor: (data, _) =>
              PaintStyle(fillColor: data.sets.length == 1 ? const fw.Color(0x663366cc) : const fw.Color(0x66cc6633)),
        ),
      ],
      label: DataLabel(position: (_) => LabelPosition.center),
      dash: const [4, 2],
      shapeBuilder: (view, type, desc) {
        final result = (type as VennShapeSpec).result;
        builtResults[result.data] = result;
        return type.build(view, desc);
      },
    );
    final controller = ChartController();
    final chart = Chart(
      ChartOption(marks: [mark], interactions: const []),
      controller: controller,
    );

    Future<void> resize(double width, double height) async {
      await tester.pumpWidget(
        fw.Directionality(
          textDirection: fw.TextDirection.ltr,
          child: fw.Center(
            child: fw.SizedBox(width: width, height: height, child: chart),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    double checkRegions() {
      final view = controller.context!.viewManager.markViewMap[mark]!;
      final elements = view.getAllElements().cast<LeafElement>().toList();
      expect(elements, hasLength(3));
      double maxRadius = 0;
      for (final element in elements) {
        final data = element.datum.origin as VennData;
        final result = builtResults[data]!;
        final bounds = element.shape.boundary.asRect;
        expect(element.shape, isA<VennShape>());
        expect(bounds.left, greaterThanOrEqualTo(16 - 1e-4));
        expect(bounds.top, greaterThanOrEqualTo(16 - 1e-4));
        expect(bounds.right, lessThanOrEqualTo(view.width - 16 + 1e-4));
        expect(bounds.bottom, lessThanOrEqualTo(view.height - 16 + 1e-4));
        expect(element.shape.dash, [4, 2]);
        expect(
          element.style.fillColor,
          data.sets.length == 1 ? const fw.Color(0x663366cc) : const fw.Color(0x66cc6633),
        );
        expect(element.labels.single.text, data.sets.join(' ∩ '));
        expect(
          element.shape.labelPosition(LabelPosition.center).position,
          fw.Offset(result.textCenter.x, result.textCenter.y),
        );
        maxRadius = max(maxRadius, result.circles.first.radius);
      }
      return maxRadius;
    }

    await resize(400, 300);
    final initialRadius = checkRegions();
    await resize(600, 450);
    expect(checkRegions(), greaterThan(initialRadius));
    await resize(240, 400);
    expect(checkRegions(), lessThan(initialRadius));
    await resize(20, 20);
    final view = controller.context!.viewManager.markViewMap[mark]!;
    expect(view.getAllElements().cast<MarkElement>().every((e) => e.shape is EmptyShape && e.labels.isEmpty), isTrue);
    await resize(400, 300);
    expect(checkRegions(), closeTo(initialRadius, 1e-4));

    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('ShapeMark 使用布局结果生成独立区域和中心标签', (tester) async {
    final results = VennLayout(VennConfig()).layout(
      const [
        VennData(sets: ['A'], size: 100),
        VennData(sets: ['B'], size: 80),
        VennData(sets: ['A', 'B'], size: 30),
      ],
      400,
      300,
      16,
    );
    results.add(_result([VennCircle(0, 0, 5), VennCircle(20, 0, 5)]));
    final mark = ShapeMark<VennResult>(
      dataProvider: ConstDataProvider(results),
      xFun: (r, _) => Num.fixed(r.bounds.center.dx),
      yFun: (r, _) => Num.fixed(r.bounds.center.dy),
      encoders: [
        Encoder.of(dim: Dim.shape, accessor: (r, _) => VennShapeSpec(r)),
        Encoder.of(dim: Dim.label, accessor: (r, _) => r.data.sets.join(' ∩ ')),
        Encoder.valueOf(
          dim: Dim.style,
          value: const PaintStyle(fillColor: fw.Color(0x663366cc), strokeColor: fw.Color(0xff3366cc)),
        ),
      ],
      dash: const [4, 2],
      label: DataLabel(position: (_) => LabelPosition.center),
      animation: null,
    );
    final controller = ChartController();
    await tester.pumpWidget(
      fw.Directionality(
        textDirection: fw.TextDirection.ltr,
        child: Chart(
          ChartOption(marks: [mark], interactions: const []),
          controller: controller,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final view = controller.context!.viewManager.markViewMap[mark]!;
    final elements = view.getAllElements().cast<LeafElement>().toList();
    expect(elements, hasLength(results.length));
    for (final element in elements) {
      final result = element.datum.origin as VennResult;
      if (result.arcs.isEmpty) {
        expect(element.shape, isA<EmptyShape>());
        expect(element.labels, isEmpty);
        continue;
      }
      expect(element.shape, isA<VennShape>());
      expect(element.shape.dash, [4, 2]);
      expect(element.style.fillColor, const fw.Color(0x663366cc));
      expect(element.shape.boundary.asRect, result.bounds);
      expect(element.labels, hasLength(1));
      expect(element.labels.single.text, result.data.sets.join(' ∩ '));
      expect(
        element.shape.labelPosition(LabelPosition.center).position,
        fw.Offset(result.textCenter.x, result.textCenter.y),
      );
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });
}

VennResult _result(List<VennCircle> circles, {VennPoint? textCenter}) {
  final stats = VennStats();
  VennUtil.intersectionArea(circles, stats);
  return VennResult(
    data: VennData(sets: List.generate(circles.length, (i) => '$i'), size: stats.area),
    circles: circles,
    arcs: stats.arcs,
    textCenter: textCenter ?? VennPoint(circles.first.x, circles.first.y),
  );
}
