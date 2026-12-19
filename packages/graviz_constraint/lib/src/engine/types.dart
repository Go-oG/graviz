/// 在约束中引用父容器时使用的节点标识
const String constraintParent = "__parent__";

/// 节点上可参与约束的边、中心线或文字基线
///
/// [start] 和 [end] 跟随文字方向变化，[left] 和 [right] 始终指向物理边
enum Anchor { left, top, right, bottom, centerX, centerY, baseline, start, end }

enum Visibility { visible, invisible, gone }

enum SizeMode { wrap, matchConstraint, matchParent, fixed, constrainedWrap }

enum ChainStyle { spread, spreadInside, packed }

enum FlowWrapMode { none, chain, aligned }

enum FlowAlign { start, center, end, baseline }

/// 子节点是否直接参与父容器的包裹测量。
enum WrapBehavior { included, horizontalOnly, verticalOnly, skipped }
