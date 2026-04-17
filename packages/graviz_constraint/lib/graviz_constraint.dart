import 'package:flutter/widgets.dart';

import 'graviz_constraint.dart';

export 'src/constraint_layout.dart' show ConstraintLayout, ConstraintLayoutRuntime;
export 'src/engine/measurement.dart' show ConstraintLayoutResult;
export 'src/constraint_data.dart';
export 'src/engine/barrier.dart';
export 'src/engine/chain.dart';
export 'src/engine/constraint_node.dart';
export 'src/engine/engine.dart';
export 'src/engine/guideline.dart';
export 'src/engine/node_constraint.dart';
export 'src/engine/types.dart';
export 'src/graph_constraint_layout.dart';

/// 将约束父容器的测量结果用于 Flutter 外层尺寸
class ConstraintBox<D extends ConstraintData> extends StatelessWidget {
  final List<D> data;
  final ConstraintLayout<D>? _layout;
  ConstraintLayout<D> get layout =>
      _layout ?? ConstraintLayout<D>(parentWidthMode: SizeMode.wrap, parentHeightMode: SizeMode.wrap);
  final Widget child;

  const ConstraintBox({super.key, required this.data, required this.child, ConstraintLayout<D>? layout})
    : _layout = layout;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final result = layout.measure(data, constraints: constraints);
        return SizedBox(width: result.size.width, height: result.size.height, child: child);
      },
    );
  }
}
