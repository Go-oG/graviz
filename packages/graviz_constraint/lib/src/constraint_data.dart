import 'dart:ui';

import 'engine/constraint_node.dart';

/// 业务数据只提供标识和约束，求解节点由布局创建
abstract class ConstraintData {
  const ConstraintData();

  String get id;

  Size get intrinsicSize => Size.zero;

  bool get isVirtual => false;

  void configure(ConstraintNode node);
}
