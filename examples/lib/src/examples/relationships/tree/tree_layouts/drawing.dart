part of '../tree_layouts.dart';

// 节点文字与连线都交给 Chart 绘制，缩放时保持同一坐标系
class _LabeledNodeShape extends Shape with ShapeMixin {
  final Offset position;
  final String label;
  final bool leaf;
  final bool right;
  final double labelAngle;
  final double? barHeight;
  late final TextPainter _text = _painter(false);
  late final TextPainter _halo = _painter(true);

  _LabeledNodeShape(
    this.position,
    this.label, {
    this.leaf = true,
    this.right = true,
    this.labelAngle = 0,
    this.barHeight,
  });

  TextPainter _painter(bool outline) => TextPainter(
    text: TextSpan(
      text: label,
      style: TextStyle(
        fontFamily: 'NotoSansSC',
        fontSize: 10,
        foreground: Paint()
          ..color = outline ? Colors.white : Colors.black
          ..style = outline ? PaintingStyle.stroke : PaintingStyle.fill
          ..strokeWidth = barHeight == null ? 3 : 2
          ..strokeJoin = StrokeJoin.round,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  Offset get _textOffset => barHeight == null
      ? Offset(right ? 6 : -6 - _text.width, -_text.height / 2)
      : Offset(4, -barHeight! / 2 - 4 - _text.height);

  @override
  Boundary onBoundary() {
    final rect = _textOffset & _text.size;
    final matrix = Matrix4.identity()
      ..translateByDouble(position.dx, position.dy, 0, 1)
      ..rotateZ(labelAngle);
    return RectBoundary.fromRect(
      MatrixUtils.transformRect(matrix, rect)
          .inflate(4)
          .expandToInclude(
            Rect.fromCenter(center: position, width: 8, height: (barHeight ?? 0) + 8),
          ),
    );
  }

  @override
  Path getPath() => Path()..addRect(boundary.asRect);

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => boundary.contains(point);

  @override
  List<Curve> onBuildSegments() => const [];

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    if (barHeight == null) {
      canvas.drawCircle(
        position,
        2.5,
        Paint()..color = leaf ? const Color(0xFF999999) : const Color(0xFF555555),
      );
    } else {
      final start = position - Offset(0, barHeight! / 2);
      final end = position + Offset(0, barHeight! / 2);
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = Colors.black
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = Colors.white
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.save();
    canvas.translate(position.dx, position.dy);
    canvas.rotate(labelAngle);
    _halo.paint(canvas.canvas, _textOffset);
    _text.paint(canvas.canvas, _textOffset);
    canvas.restore();
  }

  @override
  void dispose() {
    _text.dispose();
    _halo.dispose();
    super.dispose();
  }
}

class _FixedItem {
  final Shape shape;
  _FixedItem(this.shape);
}

class _FixedLayout extends StaticMarkLayout {
  const _FixedLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    for (final element in elementList.whereType<LeafElement>()) {
      element.attr = _FixedAttr((element.datum.origin as _FixedItem).shape);
    }
  }
}

class _FixedAttr extends LayoutAttr {
  final Shape shape;
  _FixedAttr(this.shape);

  @override
  Shape toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec type,
    LineStyle lineStyle,
    List<double> dash,
  ) => shape;
}
