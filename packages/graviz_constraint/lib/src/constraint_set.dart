import 'constraint_data.dart';
import 'engine/constraint_node.dart';
import 'engine/node_constraint.dart';

typedef ConfigureConstraint = void Function(ConstraintNode node);

/// 按 ID 覆盖本次布局的约束。业务数据先配置，随后依次应用基础集和当前集。
/// 缺席的节点会被跳过，便于同一套约束用于筛选后的数据。
class ConstraintSet {
  final Map<String, ConfigureConstraint> overrides;
  final List<ConstraintData> helpers;
  final ConstraintSet? base;

  const ConstraintSet(this.overrides, {this.helpers = const [], this.base});

  void applyTo(ConstraintNode node) {
    base?.applyTo(node);
    overrides[node.id]?.call(node);
  }

  Iterable<ConstraintData> get allHelpers sync* {
    if (base != null) yield* base!.allHelpers;
    yield* helpers;
  }
}

/// 无需为每个辅助节点单独定义数据类。可用 configure 设置位置和尺寸。
class ConstraintHelper extends ConstraintData {
  @override
  final String id;
  final NodeConstraint constraint;
  final ConfigureConstraint? _configure;

  const ConstraintHelper(
    this.id,
    this.constraint, {
    ConfigureConstraint? configure,
  }) : _configure = configure;

  @override
  bool get isVirtual => true;

  @override
  void configure(ConstraintNode node) {
    node.constrain(constraint);
    _configure?.call(node);
  }
}

ConstraintNode createConstraintNode(ConstraintData data, ConstraintSet? set) {
  final node = ConstraintNode(
    id: data.id,
    rawNode: data,
    intrinsicSize: data.intrinsicSize,
    isVirtual: data.isVirtual,
  );
  data.configure(node);
  set?.applyTo(node);
  return node;
}
