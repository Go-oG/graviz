import 'package:flutter/widgets.dart';

import 'constraint_data.dart';
import 'constraint_panel.dart';
import 'constraint_set.dart';
import 'engine/types.dart';
import 'motion.dart';

/// 切换 constraintSet 自动过渡。需要拖动、反向或多视图联动时使用 MotionLayout.controlled。
class MotionLayout extends StatefulWidget {
  final ConstraintSet? constraintSet;
  final MotionController? controller;
  final Duration duration;
  final Curve curve;
  final List<MotionKeyframe> keyframes;
  final SizeMode parentWidthMode;
  final SizeMode parentHeightMode;
  final TextDirection? textDirection;
  final List<ConstraintData> helpers;
  final List<ConstraintChild> children;
  final VoidCallback? onEnd;

  const MotionLayout({
    super.key,
    required ConstraintSet this.constraintSet,
    this.duration = const Duration(milliseconds: 300),
    this.curve = Curves.linear,
    this.keyframes = const [],
    this.onEnd,
    this.parentWidthMode = SizeMode.wrap,
    this.parentHeightMode = SizeMode.wrap,
    this.textDirection,
    this.helpers = const [],
    required this.children,
  }) : controller = null;

  const MotionLayout.controlled({
    super.key,
    required MotionController this.controller,
    this.parentWidthMode = SizeMode.wrap,
    this.parentHeightMode = SizeMode.wrap,
    this.textDirection,
    this.helpers = const [],
    required this.children,
  }) : constraintSet = null,
       duration = Duration.zero,
       curve = Curves.linear,
       keyframes = const [],
       onEnd = null;

  @override
  State<MotionLayout> createState() => _MotionLayoutState();
}

class _MotionLayoutState extends State<MotionLayout>
    with TickerProviderStateMixin {
  MotionController? _owned;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) _createController();
  }

  void _createController() {
    _owned = MotionController.at(
      vsync: this,
      constraintSet: widget.constraintSet!,
    );
  }

  @override
  void didUpdateWidget(MotionLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != null) {
      _owned?.dispose();
      _owned = null;
    } else if (_owned == null) {
      _createController();
    } else if (widget.constraintSet != oldWidget.constraintSet) {
      _owned!
          .transitionTo(
            widget.constraintSet!,
            duration: widget.duration,
            curve: widget.curve,
            keyframes: widget.keyframes,
          )
          .then((_) {
            if (mounted) widget.onEnd?.call();
          });
    }
  }

  @override
  Widget build(BuildContext context) => ConstraintPanel(
    motion: widget.controller ?? _owned!,
    parentWidthMode: widget.parentWidthMode,
    parentHeightMode: widget.parentHeightMode,
    textDirection: widget.textDirection,
    helpers: widget.helpers,
    children: widget.children,
  );

  @override
  void dispose() {
    _owned?.dispose();
    super.dispose();
  }
}
