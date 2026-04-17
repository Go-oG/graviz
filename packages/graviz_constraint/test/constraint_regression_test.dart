import 'dart:ui';

import 'package:cassowary/cassowary.dart' as cs;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_constraint/graviz_constraint.dart';

import 'constraint_fixtures.dart';

ConstraintNode box(String id, [Size size = const Size(40, 20)]) =>
    ConstraintNode(id: id, intrinsicSize: size);

Map<String, ConstraintNode> solve(
  List<ConstraintNode> nodes, {
  TextDirection direction = TextDirection.ltr,
}) => NodeFixtureSolver(
  textDirection: direction,
).solve(const Size(300, 200), nodes);

void main() {
  test('百分比尺寸在锚点区间不足时保留尺寸并按 bias 溢出', () {
    final a = box('a')
      ..widthPercent(0.8)
      ..leftToLeftOf(constraintParent, margin: 100)
      ..rightToRightOf(constraintParent, margin: 100);
    expect(solve([a])['a']!.rect.width, 240);
    expect(solve([a])['a']!.rect.left, 30);
    a.maxWidth(200);
    expect(solve([a])['a']!.rect.width, 200);
  });

  test('constrainedWrap 链成员在空间不足时收缩而不重叠', () {
    final a = box('a', const Size(400, 20))..wrapWidth(constrained: true);
    final b = box('b', const Size(80, 20));
    final result = solve([
      a,
      b,
      ChainBuilder(['a', 'b'], id: 'chain').build(),
    ]);
    expect(result['a']!.rect.width, 220);
    expect(result['b']!.rect.left, 220);
    expect(result['b']!.rect.right, 300);
  });

  test('上下界只影响约束尺寸且 gone 节点忽略内容尺寸', () {
    final a = box('a')
      ..matchConstraintWidth()
      ..minWidth(60);
    expect(solve([a])['a']!.rect.width, 60);
    a.gone();
    expect(solve([a])['a']!.rect.width, 0);
  });

  test('引擎辅助线和屏障更新会替换旧约束', () {
    final a = box('a')..leftToLeftOf(constraintParent, margin: 30);
    final b = box('b')..leftToLeftOf(constraintParent, margin: 100);
    final g = GuidelineBuilder('g').verticalBegin(10);
    final barrier = BarrierBuilder('barrier').rightOf(['a']).build();
    final engine = ConstraintEngine(
      cs.Solver(),
      ConstraintNode.parent(300, 200),
      [a, b, g, barrier],
    );
    expect(engine.rectOf('g').left, 10);
    expect(engine.rectOf('barrier').left, 70);
    engine.applyGuideline(
      'g',
      axis: AxisDir.vertical,
      mode: GuidelineMode.percent,
      value: 0.5,
    );
    engine.applyBarrier('barrier', nodes: ['b'], direction: Anchor.right);
    expect(engine.rectOf('g').left, 150);
    expect(engine.rectOf('barrier').left, 140);
  });

  for (final direction in TextDirection.values) {
    test('自动链在 $direction 下使用逻辑链头的样式和 bias', () {
      final a = box('a')
        ..startToStartOf(constraintParent)
        ..endToStartOf('b')
        ..horizontalChainStyle(ChainStyle.packed)
        ..horizontalBias(0.25);
      final b = box('b')
        ..startToEndOf('a')
        ..endToEndOf(constraintParent);
      final result = solve([a, b], direction: direction);
      expect(result['a']!.rect.left, direction == TextDirection.ltr ? 55 : 205);
      expect(result['b']!.rect.left, direction == TextDirection.ltr ? 95 : 165);
    });
  }

  test('自动纵向链使用节点权重分配空间', () {
    final a = box('a')
      ..topToTopOf(constraintParent)
      ..bottomToTopOf('b')
      ..matchConstraintHeight()
      ..verticalWeight(1);
    final b = box('b')
      ..topToBottomOf('a')
      ..bottomToBottomOf(constraintParent)
      ..matchConstraintHeight()
      ..verticalWeight(3);
    final result = solve([a, b]);
    expect(result['a']!.rect.height, 50);
    expect(result['b']!.rect.height, 150);
  });

  test('显式逻辑链在 RTL 下反转顺序', () {
    final result = solve([
      box('a'),
      box('b'),
      ChainBuilder(['a', 'b'], id: 'chain')
          .between(constraintParent, Anchor.start, constraintParent, Anchor.end)
          .spreadInside()
          .build(),
    ], direction: TextDirection.rtl);
    expect(result['a']!.rect.left, 260);
    expect(result['b']!.rect.left, 0);
  });

  test('constrainedWrap 缩小到可用空间并在大容器中保留内容尺寸', () {
    final a = box('a', const Size(400, 300))
      ..wrapWidth(constrained: true)
      ..wrapHeight(constrained: true)
      ..leftToLeftOf(constraintParent, margin: 10)
      ..rightToRightOf(constraintParent, margin: 20)
      ..topToTopOf(constraintParent, margin: 10)
      ..bottomToBottomOf(constraintParent, margin: 20);
    expect(solve([a])['a']!.rect, const Rect.fromLTWH(10, 10, 270, 170));
    final large = const NodeFixtureSolver().solve(const Size(600, 500), [a]);
    expect(large['a']!.rect.size, const Size(400, 300));
    a.gone();
    expect(solve([a])['a']!.rect.size, Size.zero);
  });

  test('RTL 辅助线可关闭镜像', () {
    final g = GuidelineBuilder('g', useRtl: false).verticalBegin(20);
    expect(solve([g], direction: TextDirection.rtl)['g']!.rect.left, 20);
  });

  test('权重链在尺寸上限下保持比例并对剩余空间应用链样式', () {
    final a = box('a')
      ..matchConstraintWidth()
      ..maxWidth(50);
    final b = box('b')..matchConstraintWidth();
    final result = solve([
      a,
      b,
      ChainBuilder(['a', 'b'], id: 'chain').weighted([1, 1]).build(),
    ]);
    expect(result['a']!.rect.width, 50);
    expect(result['b']!.rect.width, 50);
    expect(result['a']!.rect.left, closeTo(200 / 3, 0.001));
  });

  test('百分比模式可切回填充模式，重复求解不保留旧尺寸', () {
    final a = box('a')
      ..widthPercent(0.2)
      ..leftToLeftOf(constraintParent)
      ..rightToRightOf(constraintParent);
    final engine = ConstraintEngine(
      cs.Solver(),
      ConstraintNode.parent(300, 200),
      [a],
    );
    expect(engine.rectOf('a').width, 60);
    a.matchConstraintWidth();
    expect(engine.rectOf('a').width, 300);
    a.widthPercent(0.5);
    expect(engine.rectOf('a').width, 150);
  });

  test('RTL 竖向辅助线镜像而横向辅助线保持不变', () {
    final result = solve([
      GuidelineBuilder('begin').verticalBegin(20),
      GuidelineBuilder('end').verticalEnd(30),
      GuidelineBuilder('percent').verticalPercent(0.25),
      GuidelineBuilder('horizontal').horizontalPercent(0.25),
    ], direction: TextDirection.rtl);
    expect(result['begin']!.rect.left, 280);
    expect(result['end']!.rect.left, 30);
    expect(result['percent']!.rect.left, 225);
    expect(result['horizontal']!.rect.top, 50);
  });

  test('双侧连接同一锚点时忽略 bias 和边距并居中', () {
    final a = box('a')
      ..leftToLeftOf('g', margin: 10)
      ..rightToLeftOf('g', margin: 20)
      ..horizontalBias(0.1);
    expect(
      solve([
        a,
        GuidelineBuilder('g').verticalPercent(0.5),
      ])['a']!.rect.center.dx,
      150,
    );
  });

  test('左和上屏障的 margin 沿坐标正方向偏移', () {
    final a = box('a')
      ..leftToLeftOf(constraintParent, margin: 50)
      ..topToTopOf(constraintParent, margin: 40);
    final result = solve([
      a,
      BarrierBuilder('left').leftOf(['a']).margin(10).build(),
      BarrierBuilder('top').topOf(['a']).margin(10).build(),
    ]);
    expect(result['left']!.rect.left, 60);
    expect(result['top']!.rect.top, 50);
  });

  test('baselineToBottom 的 margin 沿坐标正方向偏移且支持 goneMargin', () {
    final a = box('a')..topToTopOf(constraintParent, margin: 40);
    final b = box('b')
      ..baselineOffset(8)
      ..baselineToBottomOf('a', margin: 4, goneMargin: 12);
    expect(solve([a, b])['b']!.rect.top, 56);
    a.gone();
    expect(solve([a, b])['b']!.rect.top, 4);
  });

  test('可自由移动的节点支持重复 beginDrag、flush 和结束后恢复', () {
    final a = box('a');
    final engine = ConstraintEngine(
      cs.Solver(),
      ConstraintNode.parent(300, 200),
      [a],
    );
    expect(() => engine.dragTo('a', 10, 20), throwsStateError);
    engine.beginDrag('a');
    engine.beginDrag('a');
    engine.dragTo('a', 70, 80);
    expect(engine.rectOf('a').topLeft, const Offset(70, 80));
    engine.endDrag('a');
    expect(engine.rectOf('a').topLeft, Offset.zero);
  });
}
