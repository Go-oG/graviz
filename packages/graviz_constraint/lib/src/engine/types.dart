const String constraintParent = "__parent__";

enum Anchor { left, top, right, bottom, centerX, centerY, baseline, start, end }

enum Visibility { visible, invisible, gone }

enum SizeMode { wrap, matchConstraint, matchParent, fixed, constrainedWrap }

enum ChainStyle { spread, spreadInside, packed }

enum FlowWrapMode { none, chain, aligned }

enum FlowAlign { start, center, end, baseline }

/// 子节点是否直接参与父容器的包裹测量。
enum WrapBehavior { included, horizontalOnly, verticalOnly, skipped }
