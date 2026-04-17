import 'dart:ui';

import 'package:flutter/rendering.dart' show BoxConstraints;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' as gz;
import 'package:graviz_constraint/graviz_constraint.dart';

void main() {
  test('布局创建新节点并绑定原始数据，再调用配置方法', () {
    final data = _Item('a');
    const layout = ConstraintLayout<_Item>();
    final result = layout.measure([
      data,
    ], constraints: const BoxConstraints(maxWidth: 200, maxHeight: 100));
    final node = result.nodes['a']!;
    expect(data.created, hasLength(1));
    expect(node, same(data.created.single));
    expect(node.rawNode, same(data));
    expect(node.rect, const Rect.fromLTWH(10, 5, 40, 20));
    final next = layout.solve(const Size(200, 100), [data]);
    expect(data.created, hasLength(2));
    expect(next['a'], isNot(same(node)));
    expect(next['a']!.xVar, isNot(same(node.xVar)));
    expect(next['a']!.rect, node.rect);
  });

  test('接受指定数据类型的子类并保留强类型转换结果', () {
    const layout = ConstraintLayout<_Item>();
    final child = _SubItem('child');
    final values = layout.resolveData(_Mark(), <Object?>[child]);
    expect(values, isA<List<_Item>>());
    expect(values.single, same(child));
    expect(
      layout.solve(const Size(200, 100), values)['child']!.rawNode,
      same(child),
    );
  });

  test('普通 Mark 的宽类型入口拒绝原始节点和非指定的数据类型', () {
    const layout = ConstraintLayout<_Item>();
    expect(
      () => layout.resolveData(_Mark(), [ConstraintNode(id: 'a')]),
      throwsA(isA<TypeError>()),
    );
    expect(
      () => layout.resolveData(_Mark(), [Object()]),
      throwsA(isA<TypeError>()),
    );
    expect(
      () => layout.resolveData(_Mark(), [const _Guide()]),
      throwsA(isA<TypeError>()),
    );
    dynamic dynamicLayout = layout;
    expect(
      () => dynamicLayout.measure(<ConstraintNode>[ConstraintNode(id: 'a')]),
      throwsA(isA<TypeError>()),
    );
  });

  test('辅助数据的节点也由布局创建并能参与父容器包裹测量', () {
    final data = _GuidedItem('a');
    const layout = ConstraintLayout<_Item>(
      parentWidthMode: SizeMode.wrap,
      parentHeightMode: SizeMode.wrap,
      helpers: [_Guide()],
    );
    final result = layout.measure([data]);
    expect(result.size, const Size(70, 20));
    expect(result.nodes['guide']!.isVirtual, isTrue);
    expect(result.nodes['guide']!.rawNode, isA<_Guide>());
    expect(result.nodes['a']!.rect.left, 30);
  });

  test('数据和辅助数据之间重复 ID 明确报错', () {
    const layout = ConstraintLayout<_Item>(helpers: [_Guide()]);
    expect(
      () => layout.solve(const Size(100, 100), [_Item('a'), _Item('a')]),
      throwsArgumentError,
    );
    expect(
      () => layout.solve(const Size(100, 100), [_Item('guide')]),
      throwsArgumentError,
    );
  });
}

class _Item extends ConstraintData {
  @override
  final String id;
  final List<ConstraintNode> created = [];

  _Item(this.id);

  @override
  Size get intrinsicSize => const Size(40, 20);

  @override
  void configure(ConstraintNode node) {
    expect(node.id, id);
    expect(node.rawNode, same(this));
    expect(node.intrinsicSize, intrinsicSize);
    created.add(node);
    node
        .leftToLeftOf(constraintParent, margin: 10)
        .topToTopOf(constraintParent, margin: 5);
  }
}

class _SubItem extends _Item {
  _SubItem(super.id);
}

class _GuidedItem extends _Item {
  _GuidedItem(super.id);

  @override
  void configure(ConstraintNode node) => node.leftToLeftOf('guide');
}

class _Guide extends ConstraintData {
  const _Guide();

  @override
  String get id => 'guide';

  @override
  bool get isVirtual => true;

  @override
  void configure(ConstraintNode node) => node.constrain(
    const GuidelineConstraint(
      axis: gz.AxisDir.vertical,
      mode: GuidelineMode.begin,
      value: 30,
    ),
  );
}

class _Mark extends Fake implements gz.Mark<_Item> {}
