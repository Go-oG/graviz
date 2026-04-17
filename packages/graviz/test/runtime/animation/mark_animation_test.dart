import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  final cases = <(String, AnimationTransform, double Function(Shape))>[
    ('淡入', const FadeInAnimation(), (shape) => shape.alpha),
    ('横向缩放', const ScaleInXAnimation(), (shape) => shape.scaleX),
    ('纵向缩放', const ScaleInYAnimation(), (shape) => shape.scaleY),
    ('整体缩放', const ZoomInAnimation(), (shape) => shape.scaleX),
    (
      '波纹展开',
      const WaveInAnimation(),
      (shape) => (shape.clipBox ?? shape.boundary).asRect.width / shape.boundary.asRect.width,
    ),
    ('路径增长', const PathGrowAnimation(), (shape) => shape.animationT ?? 1),
  ];
  for (final (name, animation, progress) in cases) {
    testWidgets('视口初始化不打断$name动画', (tester) async {
      final provider = _provider();
      final mark = _mark(provider, animation);
      final controller = ChartController();
      await _pumpChart(tester, controller, mark);
      final view = controller.context!.viewManager.markViewMap[mark]! as CoreMarkView;
      final elements = view.getAllElements().whereType<MarkElement>().toList();
      expect(elements, hasLength(3));
      final layoutVersion = view.layoutVersion;

      await tester.pump(const Duration(milliseconds: 250));
      final firstProgress = elements.map((element) => progress(element.shape)).toList();
      expect(firstProgress, everyElement(allOf(greaterThan(0), lessThan(1))));
      expect(view.isInAnimation, true);
      expect(view.isKeyframeReady, false);
      await tester.pump(const Duration(milliseconds: 250));
      for (var i = 0; i < elements.length; i++) {
        expect(progress(elements[i].shape), allOf(greaterThan(firstProgress[i]), lessThan(1)));
      }
      expect(view.layoutVersion, layoutVersion);

      await tester.pumpAndSettle();
      expect(elements.map((element) => progress(element.shape)), everyElement(1));
      expect(view.isKeyframeReady, true);
      await tester.pumpWidget(const fw.SizedBox.shrink());
      controller.dispose();
    });
  }

  testWidgets('数据变化保留更新和退场动画，完成后释放退出元素', (tester) async {
    final provider = _provider();
    final mark = _mark(provider, const FadeInAnimation());
    final controller = ChartController();
    await _pumpChart(tester, controller, mark);
    await tester.pumpAndSettle();
    final view = controller.context!.viewManager.markViewMap[mark]! as CoreMarkView;
    final removed = view.getAllElements().whereType<LeafElement>().firstWhere(
      (e) => (e.datum.origin as Map)['x'] == 'c',
    );
    provider.setData([
      {'x': 'a', 'y': 2},
      {'x': 'b', 'y': 5},
    ]);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(view.isInAnimation, true);
    expect(view.getAllElements(), contains(removed));
    expect(removed.shape.alpha, allOf(greaterThan(0), lessThan(1)));
    final updated = view.getAllElements().whereType<LeafElement>().firstWhere(
      (e) => (e.datum.origin as Map)['x'] == 'a',
    );
    expect(updated.shape.morphState, isNotNull);
    await tester.pumpAndSettle();
    expect(view.getAllElements(), isNot(contains(removed)));
    expect(updated.shape.morphState, isNull);
    expect(view.isKeyframeReady, true);
    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });
}

ConstDataProvider<Map<String, Object>> _provider() => ConstDataProvider(
  [
    {'x': 'a', 'y': 1},
    {'x': 'b', 'y': 5},
    {'x': 'c', 'y': 3},
  ],
  idGetter: (row) => row['x']! as String,
);

IntervalMark<Map<String, Object>> _mark(DataProvider<Map<String, Object>> provider, AnimationTransform animation) =>
    IntervalMark(
      dataProvider: provider,
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (row, _) => row['x']),
        Encoder.of(dim: Dim.y, accessor: (row, _) => row['y']),
      ],
      animation: AnimationSpec(
        enter: AnimData(animation: animation, duration: const Duration(seconds: 1)),
        exit: const AnimData(animation: FadeOutAnimation(), duration: Duration(seconds: 1)),
      ),
    );

Future<void> _pumpChart(WidgetTester tester, ChartController controller, Mark mark) async {
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: Chart(
        ChartOption(marks: [mark], interactions: const []),
        controller: controller,
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}
