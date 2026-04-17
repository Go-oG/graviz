import 'dart:ui';

import 'package:cassowary/cassowary.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_constraint/graviz_constraint.dart';

void main() {
  test('guideline node stores GuidelineConstraint', () {
    final node = GuidelineBuilder('g1').verticalPercent(0.3);
    expect(node.constraintList.whereType<GuidelineConstraint>().length, 1);
    final c = node.constraintList.whereType<GuidelineConstraint>().first;
    expect(c.axis, AxisDir.vertical);
    expect(c.mode, GuidelineMode.percent);
    expect(c.value, 0.3);
  });

  test('barrier node stores BarrierConstraint', () {
    final node = BarrierBuilder('b1').rightOf(['a', 'b']).build();
    expect(node.constraintList.whereType<BarrierConstraint>().length, 1);
    final c = node.constraintList.whereType<BarrierConstraint>().first;
    expect(c.direction, Anchor.right);
    expect(c.nodes, ['a', 'b']);
  });

  test('chain node stores ChainConstraint', () {
    final node = ChainBuilder(['a', 'b', 'c'], id: 'chain1')
        .between(constraintParent, Anchor.left, constraintParent, Anchor.right)
        .packed(bias: 0.2)
        .build();
    expect(node.constraintList.whereType<ChainConstraint>().length, 1);
    final c = node.constraintList.whereType<ChainConstraint>().first;
    expect(c.axis, AxisDir.horizontal);
    expect(c.style, ChainStyle.packed);
    expect(c.bias, 0.2);
    expect(c.nodes, ['a', 'b', 'c']);
  });

  test('engine can resolve guideline + barrier constraints', () {
    final parent = ConstraintNode.parent(400, 200);
    final a = ConstraintNode(
      id: 'a',
      intrinsicSize: const Size(50, 20),
      widthMode: SizeMode.fixed,
      heightMode: SizeMode.fixed,
    )
      ..leftToLeftOf(constraintParent, margin: 20)
      ..topToTopOf(constraintParent)
      ..size(50, 20);
    final b = ConstraintNode(
      id: 'b',
      intrinsicSize: const Size(40, 20),
      widthMode: SizeMode.fixed,
      heightMode: SizeMode.fixed,
    )
      ..leftToLeftOf(constraintParent, margin: 120)
      ..topToTopOf(constraintParent)
      ..size(40, 20);
    final guideline = GuidelineBuilder('g').horizontalPercent(0.5);
    final barrier = BarrierBuilder('br').rightOf(['a', 'b']).build();
    final c = ConstraintNode(
      id: 'c',
      intrinsicSize: const Size(30, 20),
      widthMode: SizeMode.fixed,
      heightMode: SizeMode.fixed,
    )
      ..leftToRightOf('br', margin: 10)
      ..topToTopOf('g')
      ..size(30, 20);

    final engine = ConstraintEngine(Solver(), parent, [a, b, guideline, barrier, c]);
    final rectC = engine.rectOf('c');
    expect(rectC.left, closeTo(170, 0.001)); // max(a.right=70,b.right=160)+10
    expect(rectC.top, closeTo(100, 0.001)); // guideline y = 200*0.5
  });
}
