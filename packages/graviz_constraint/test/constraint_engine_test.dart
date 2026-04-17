import 'dart:ui';

import 'package:cassowary/cassowary.dart' as cs;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_constraint/graviz_constraint.dart';

import 'constraint_fixtures.dart';

ConstraintNode node(String id, [double width = 40, double height = 20]) =>
    ConstraintNode(
      id: id,
      intrinsicSize: Size(width, height),
      widthMode: SizeMode.fixed,
      heightMode: SizeMode.fixed,
    );

Map<String, ConstraintNode> solve(
  List<ConstraintNode> nodes, {
  TextDirection direction = TextDirection.ltr,
  Size size = const Size(300, 200),
}) => NodeFixtureSolver(textDirection: direction).solve(size, nodes);

void main() {
  test('固定尺寸双侧约束默认居中，bias 相对实际目标和边距', () {
    final a = node('a')
      ..leftToLeftOf(constraintParent, margin: 20)
      ..rightToRightOf(constraintParent, margin: 40);
    expect(solve([a])['a']!.rect.left, 120);
    a.horizontalBias(0.25);
    expect(solve([a])['a']!.rect.left, 70);
    final left = node('left')..leftToLeftOf(constraintParent, margin: 10);
    final right = node('right')..rightToRightOf(constraintParent, margin: 20);
    a.leftToRightOf('left', margin: 10).rightToLeftOf('right', margin: 20);
    expect(solve([a, left, right])['a']!.rect.left, 90);
  });

  test('不足空间的固定节点按 bias 溢出，不导致求解失败', () {
    final a = node('a', 400)
      ..leftToLeftOf(constraintParent)
      ..rightToRightOf(constraintParent);
    expect(solve([a])['a']!.rect.left, -50);
  });

  test('matchConstraint 填满、最大值及最小值', () {
    final a = node('a')
      ..matchConstraintWidth()
      ..leftToLeftOf(constraintParent, margin: 10)
      ..rightToRightOf(constraintParent, margin: 30);
    expect(solve([a])['a']!.rect, const Rect.fromLTWH(10, 0, 260, 20));
    a.maxWidth(100).horizontalBias(0.25);
    expect(solve([a])['a']!.rect, const Rect.fromLTWH(50, 0, 100, 20));
    a.minWidth(120);
    expect(() => solve([a]), throwsArgumentError);
  });

  test('matchParent 同时确定位置和扣除边距', () {
    final a = node('a')
      ..matchParentWidth()
      ..leftToLeftOf(constraintParent, margin: 10)
      ..rightToRightOf(constraintParent, margin: 20);
    expect(solve([a])['a']!.rect, const Rect.fromLTWH(10, 0, 270, 20));
    final fill = node('fill')..matchParentWidth();
    expect(solve([fill])['fill']!.rect.width, 300);
  });

  test('没有双侧约束的 matchConstraint 使用测量尺寸和上下界', () {
    final a = node('a')
      ..matchConstraintWidth()
      ..leftToLeftOf(constraintParent);
    expect(solve([a])['a']!.rect.width, 40);
    a.maxWidth(30);
    expect(solve([a])['a']!.rect.width, 30);
  });

  test('wrap 保留测量尺寸，百分比相对父容器', () {
    final a = node('a')
      ..wrapContent()
      ..center();
    expect(solve([a])['a']!.rect, const Rect.fromLTWH(130, 90, 40, 20));
    a.widthPercent(0.5).heightPercent(0.25);
    expect(solve([a])['a']!.rect, const Rect.fromLTWH(75, 75, 150, 50));
  });

  test('ratio 支持单侧和双侧 matchConstraint', () {
    final a = node('a', 40, 30)
      ..matchConstraintWidth()
      ..widthHeightRatio(2)
      ..center();
    expect(solve([a])['a']!.rect.size, const Size(60, 30));
    a
        .matchConstraintHeight()
        .leftToLeftOf(constraintParent)
        .rightToRightOf(constraintParent)
        .topToTopOf(constraintParent)
        .bottomToBottomOf(constraintParent);
    expect(solve([a])['a']!.rect, const Rect.fromLTWH(0, 25, 300, 150));
  });

  test('可见性和 goneMargin 不受声明顺序影响且能恢复', () {
    final a = node('a')
      ..leftToLeftOf(constraintParent, margin: 30)
      ..gone()
      ..minWidth(100);
    final b = node('b')..leftToRightOf('a', margin: 10, goneMargin: 25);
    expect(solve([b, a])['b']!.rect.left, 25);
    expect(solve([a, b])['a']!.rect.size, Size.zero);
    a.visible();
    expect(solve([b, a])['b']!.rect.left, 80);
    a.invisible();
    expect(solve([b, a])['a']!.rect.width, 40);
  });

  test('baseline 固定偏移并覆盖垂直边约束', () {
    final a = node('a')
      ..topToTopOf(constraintParent, margin: 40)
      ..baselineOffset(12);
    final b = node('b')
      ..baselineOffset(8)
      ..baselineToBaselineOf('a')
      ..topToTopOf(constraintParent);
    expect(solve([b, a])['b']!.rect.top, 44);
  });

  test('start/end 在 RTL 下映射边距并镜像 bias', () {
    final a = node('a')
      ..startToStartOf(constraintParent, margin: 10)
      ..endToEndOf(constraintParent, margin: 30)
      ..horizontalBias(0.25);
    expect(solve([a])['a']!.rect.left, 65);
    expect(solve([a], direction: TextDirection.rtl)['a']!.rect.left, 195);
  });

  test('存在 start/end 时忽略同轴的 left/right 约束但保留垂直约束', () {
    final a = node('a')
      ..leftToLeftOf(constraintParent, margin: 10)
      ..startToStartOf(constraintParent, margin: 20)
      ..topToTopOf(constraintParent, margin: 30);
    expect(solve([a])['a']!.rect, const Rect.fromLTWH(20, 30, 40, 20));
    expect(
      solve([a], direction: TextDirection.rtl)['a']!.rect,
      const Rect.fromLTWH(240, 30, 40, 20),
    );
  });

  test('圆形约束使用 Android 角度方向', () {
    final center = node('center')..center();
    final a = node('a', 10, 10)..circularTo('center', radius: 50, angle: 0);
    expect(solve([a, center])['a']!.rect.center, const Offset(150, 50));
    a.circularTo('center', radius: 50, angle: 90);
    expect(solve([a, center])['a']!.rect.center, const Offset(200, 100));
  });

  test('辅助线支持 begin/end/percent', () {
    final nodes = [
      GuidelineBuilder('a').verticalBegin(20),
      GuidelineBuilder('b').verticalEnd(30),
      GuidelineBuilder('c').horizontalPercent(0.25),
    ];
    final result = solve(nodes);
    expect(result['a']!.rect.left, 20);
    expect(result['b']!.rect.left, 270);
    expect(result['c']!.rect.top, 50);
  });

  test('屏障支持极值、边距、RTL 和排除 gone', () {
    final a = node('a')..leftToLeftOf(constraintParent, margin: 50);
    final b = node('b')
      ..leftToLeftOf(constraintParent, margin: 120)
      ..gone();
    final barrier = BarrierBuilder(
      'barrier',
    ).rightOf(['a', 'b']).margin(10).allowsGone(false).build();
    expect(solve([barrier, a, b])['barrier']!.rect.left, 100);
    final start = BarrierBuilder('start').startOf(['a']).margin(10).build();
    expect(
      solve([a, start], direction: TextDirection.rtl)['start']!.rect.left,
      100,
    );
  });

  for (final axis in AxisDir.values) {
    for (final style in ChainStyle.values) {
      test('$axis 链 $style', () {
        final a = node('a', 20, 20), b = node('b', 20, 20);
        final builder = ChainBuilder(['a', 'b'], id: 'chain', axis: axis);
        switch (style) {
          case ChainStyle.spread:
            builder.spread();
          case ChainStyle.spreadInside:
            builder.spreadInside();
          case ChainStyle.packed:
            builder.packed(bias: 0.25);
        }
        final result = solve([
          a,
          b,
          builder.build(),
        ], size: const Size(200, 200));
        final start = axis == AxisDir.horizontal
            ? result['a']!.rect.left
            : result['a']!.rect.top;
        expect(
          start,
          closeTo(switch (style) {
            ChainStyle.spread => 160 / 3,
            ChainStyle.spreadInside => 0,
            ChainStyle.packed => 40,
          }, 0.001),
        );
      });
    }
  }

  test('单个 spreadInside 节点居中', () {
    final a = node('a');
    final chain = ChainBuilder(['a'], id: 'chain').spreadInside().build();
    expect(solve([a, chain])['a']!.rect.left, 130);
  });

  test('链仅对 matchConstraint 节点分配权重', () {
    final a = node('a', 60),
        b = node('b')..matchConstraintWidth(),
        c = node('c')..matchConstraintWidth();
    final chain = ChainBuilder([
      'a',
      'b',
      'c',
    ], id: 'chain').weighted([9, 1, 3]).build();
    final result = solve([a, b, c, chain]);
    expect(result['a']!.rect.width, 60);
    expect(result['b']!.rect.width, 60);
    expect(result['c']!.rect.width, 180);
  });

  test('双向锚点自动识别链并累加相邻边距', () {
    final a = node('a', 20)
      ..leftToLeftOf(constraintParent, margin: 10)
      ..rightToLeftOf('b', margin: 5);
    final b = node('b', 20)
      ..leftToRightOf('a', margin: 15)
      ..rightToRightOf(constraintParent, margin: 30);
    final result = solve([b, a], size: const Size(220, 200));
    expect(result['a']!.rect.left, 50);
    expect(result['b']!.rect.left, 130);
  });

  test('gone 链成员不分配空隙，零权重成员宽度为零', () {
    final a = node('a', 20), b = node('b', 20)..gone(), c = node('c', 20);
    final chain = ChainBuilder(['a', 'b', 'c'], id: 'chain').build();
    final result = solve([a, b, c, chain], size: const Size(160, 200));
    expect(result['a']!.rect.left, 40);
    expect(result['b']!.rect.width, 0);
    expect(result['c']!.rect.left, 100);
    final x = node('x')..matchConstraintWidth(),
        y = node('y')..matchConstraintWidth();
    final weighted = ChainBuilder([
      'x',
      'y',
    ], id: 'weighted').weighted([0, 1]).build();
    final weights = solve([x, y, weighted]);
    expect(weights['x']!.rect.width, 0);
    expect(weights['y']!.rect.width, 300);
  });

  test('重复 flush 和外部 API 替换旧约束', () {
    final a = node('a')..leftToLeftOf(constraintParent, margin: 10);
    final engine = ConstraintEngine(
      cs.Solver(),
      ConstraintNode.parent(300, 200),
      [a],
    );
    expect(engine.rectOf('a').left, 10);
    a.leftToLeftOf(constraintParent, margin: 30);
    expect(engine.rectOf('a').left, 30);
    engine.setWidth('a', SizeMode.fixed, value: 80);
    expect(engine.rectOf('a').width, 80);
    engine.setWidth('a', SizeMode.wrap);
    expect(engine.rectOf('a').width, 40);
    engine.setWidth('a', SizeMode.fixed, value: 80);
    expect(engine.rectOf('a').width, 80);
    engine.setVisibility('a', Visibility.gone);
    expect(engine.rectOf('a').width, 0);
    engine.setVisibility('a', Visibility.visible);
    expect(engine.rectOf('a').width, 80);
    expect(engine.rectOf('a').width, 80);
  });

  test('基线约束支持 margin、goneMargin 和 priority', () {
    final a = node('a')
      ..topToTopOf(constraintParent, margin: 40)
      ..baselineOffset(12);
    final b = node('b')
      ..baselineOffset(8)
      ..baselineToBaselineOf('a', margin: 4, priority: cs.Priority.required);
    expect(solve([a, b])['b']!.rect.top, 48);
    a.gone();
    expect(solve([a, b])['b']!.rect.top, -4);
  });

  test('左、上、下屏障分别取极值', () {
    final a = node('a')
      ..leftToLeftOf(constraintParent, margin: 50)
      ..topToTopOf(constraintParent, margin: 40);
    final b = node('b')
      ..leftToLeftOf(constraintParent, margin: 120)
      ..topToTopOf(constraintParent, margin: 90);
    final left = BarrierBuilder('left').leftOf(['a', 'b']).build();
    final top = BarrierBuilder('top').topOf(['a', 'b']).build();
    final bottom = BarrierBuilder('bottom').bottomOf(['a', 'b']).build();
    final result = solve([a, b, left, top, bottom]);
    expect(result['left']!.rect.left, 50);
    expect(result['top']!.rect.top, 40);
    expect(result['bottom']!.rect.top, 110);
  });

  test('独立求解不污染原始节点，容器尺寸变化重新计算', () {
    final a = node('a')..center();
    expect(solve([a])['a']!.rect.left, 130);
    expect(solve([a], size: const Size(500, 200))['a']!.rect.left, 230);
    expect(a.rect.left, 0);
  });

  test('非法输入和真实冲突明确报错', () {
    expect(() => solve([node('a'), node('a')]), throwsArgumentError);
    expect(
      () => solve([node('a')..leftToLeftOf('missing')]),
      throwsArgumentError,
    );
    expect(() => solve([node('a')..width(-1)]), throwsArgumentError);
    expect(
      () => solve([node('a')..widthPercent(double.nan)]),
      throwsArgumentError,
    );
    expect(() => solve([node('a')..horizontalBias(2)]), throwsArgumentError);
    final a = node('a')
      ..leftToLeftOf(constraintParent)
      ..centerHorizontally();
    final engine = ConstraintEngine(
      cs.Solver(),
      ConstraintNode.parent(300, 200),
      [a],
    );
    engine.connect('a', Anchor.top, constraintParent, Anchor.left);
    expect(engine.flush, throwsArgumentError);
    expect(() => solve([a]), throwsStateError);
  });
}
