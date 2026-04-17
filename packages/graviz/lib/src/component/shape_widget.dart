import 'dart:async';

import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart';

class ShapeWidget extends ComponentWidget {
  final Size size;
  final ShapeSpec shape;
  final PaintStyle style;
  final Mark? mark;

  const ShapeWidget({
    super.key,
    required this.shape,
    required this.style,
    this.size = const Size.square(10),
    this.mark,
    required super.option,
    super.controller,
  });

  @override
  State<StatefulWidget> createState() => ShapeWidgetState();
}

final class ShapeWidgetState extends ComponentState<ShapeWidget> {
  final ValueNotifier<Shape?> _notifier = ValueNotifier(null);
  int _buildGeneration = 0;

  @override
  void didUpdateWidget(covariant ShapeWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shape != widget.shape ||
        oldWidget.size != widget.size ||
        !identical(oldWidget.mark, widget.mark)) {
      final context = chartContext;
      if (context != null) {
        _rebuildShape(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return SizedBox(
      width: size.width,
      height: size.height,
      child: ValueListenableBuilder(
        valueListenable: _notifier,
        builder: (c, v, w) {
          if (v == null) {
            return const SizedBox.shrink();
          }
          return CustomPaint(painter: _ShapePainter(v, widget.style));
        },
      ),
    );
  }

  @override
  void onChartContextInit(Context context) {
    super.onChartContextInit(context);
    _rebuildShape(context);
  }

  @override
  void onChartContextDestroy() {
    _buildGeneration++;
    _replaceShape(null);
  }

  void _rebuildShape(Context context) {
    final size = widget.size;
    final spec = widget.shape;
    final token = captureLifecycleToken();
    final generation = ++_buildGeneration;
    final runtimeMarks = context.marks;
    final targetMark = widget.mark ?? (runtimeMarks.isEmpty ? null : runtimeMarks.first);
    unawaited(
      Future(() async {
        if (!isActiveLifecycleToken(token) || generation != _buildGeneration) return;
        final markView = targetMark == null ? null : context.viewManager.markViewMap[targetMark];
        Shape? shape;
        if (markView != null && identical(markView.contextNull, context)) {
          shape = await chartFactory.createShape(
            markView,
            spec,
            ShapeDesc(element: null, boundary: RectBoundary.fromLTWH(0, 0, size.width, size.height)),
          );
        }
        if (!isActiveLifecycleToken(token) || generation != _buildGeneration) {
          shape?.dispose();
          return;
        }
        shape ??= RectShape(left: 0, top: 0, right: size.width, bottom: size.height);
        _replaceShape(shape);
      }),
    );
  }

  void _replaceShape(Shape? next) {
    final previous = _notifier.value;
    if (identical(previous, next)) return;
    _notifier.value = next;
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }
  }

  @override
  void dispose() {
    _buildGeneration++;
    super.dispose();
    _notifier.value?.dispose();
    _notifier.dispose();
  }
}

class _ShapePainter extends CustomPainter {
  final Shape shape;
  final PaintStyle style;

  _ShapePainter(this.shape, this.style);

  @override
  void paint(Canvas canvas, Size size) {
    final cc = Canvas2.from(() {}, canvas);
    shape.draw(cc, null, style);
  }

  @override
  bool shouldRepaint(covariant _ShapePainter oldDelegate) {
    return !identical(shape, oldDelegate.shape) || style != oldDelegate.style;
  }
}
