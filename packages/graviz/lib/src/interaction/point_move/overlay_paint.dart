import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

typedef PointMoveFrame = ({PointPreview preview, Shape? shape});

/// 与图表画布共用局部坐标，独立重绘，不拦截指针事件
class PointMoveOverlay extends StatelessWidget {
  final ValueNotifier<PointMoveFrame?> preview;
  final PointDragEditInteraction interaction;

  const PointMoveOverlay(this.preview, this.interaction, {super.key});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ValueListenableBuilder(
        valueListenable: preview,
        builder: (context, value, _) {
          if (value == null) return const SizedBox.shrink();
          final radius = (interaction.pointSize + interaction.shapeStyle.strokeWidth) / 2;
          return CustomPaint(
            painter: _GuidePainter(value, interaction),
            child: CustomSingleChildLayout(
              delegate: _LabelPlacement(value.preview.point, radius),
              child: Text(value.preview.label, style: interaction.labelStyle),
            ),
          );
        },
      ),
    );
  }
}

class _LabelPlacement extends SingleChildLayoutDelegate {
  final Offset point;
  final double radius;
  _LabelPlacement(this.point, this.radius);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) => InteractionUtil.clampOffsetToSize(
    Offset(point.dx + radius + 2, point.dy - radius - childSize.height),
    parentSize: size,
    childSize: childSize,
  );

  @override
  bool shouldRelayout(_LabelPlacement oldDelegate) => point != oldDelegate.point || radius != oldDelegate.radius;
}

class _GuidePainter extends CustomPainter {
  final PointMoveFrame frame;
  final PointDragEditInteraction interaction;
  _GuidePainter(this.frame, this.interaction);

  @override
  void paint(Canvas canvas, Size size) {
    final preview = frame.preview;
    final lineStyle = interaction.lineStyle;

    if (lineStyle.canDrawStroke) {
      final paint = lineStyle.asPaint(true);
      canvas.drawPath(preview.path.dashPath(interaction.dash), paint);
    }

    final shape = frame.shape;
    if (shape == null) return;
    final half = interaction.pointSize / 2;
    canvas.save();
    try {
      canvas.translate(preview.point.dx - half, preview.point.dy - half);
      shape.draw(Canvas2.from(() {}, canvas), null, interaction.shapeStyle);
    } finally {
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_GuidePainter oldDelegate) => oldDelegate.frame != frame || oldDelegate.interaction != interaction;
}
