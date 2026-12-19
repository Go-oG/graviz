import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:graviz/graviz.dart';

import '../basic_tree.dart';

enum TreeNodeKind { rounded, pill, diamond, underline, card, header }

ui.Color _over(ui.Color? color, ui.Color background) {
  if (color == null || color.a == 0) return background;
  final rgb = color.colorSpace == ui.ColorSpace.sRGB
      ? color
      : color.withValues(colorSpace: ui.ColorSpace.sRGB);
  return rgb.a == 1 ? rgb : ui.Color.alphaBlend(rgb, background);
}

/// Built-in node presets for rectangular layout bounds. Text callbacks are
/// evaluated once per shape, and can be omitted to use the mark's DataLabel.
class TreeNodeShapeSpec<D> extends ShapeSpec {
  final TreeNodeKind kind;
  final String Function(TreeNode<D>)? title;
  final String Function(TreeNode<D>)? subtitle;
  final ui.Color accent;
  final ui.Color? _foreground;

  /// 默认按标题背景选择文字颜色，绘制时再根据各区域的实际底色调整。
  ui.Color get foreground => _textColor(
    _over(
      kind == TreeNodeKind.header ? accent : null,
      const ui.Color(0xffffffff),
    ),
  );

  ui.Color _textColor(ui.Color background) =>
      _foreground ??
      (background.computeLuminance() > 0.179
          ? const ui.Color(0xff000000)
          : const ui.Color(0xffffffff));

  final double radius;
  final double headerHeight;
  final bool collapseBadge;

  const TreeNodeShapeSpec(
    this.kind, {
    this.title,
    this.subtitle,
    this.accent = const ui.Color(0xff315ea8),
    ui.Color? foreground,
    this.radius = 6,
    this.headerHeight = 24,
    this.collapseBadge = false,
  }) : _foreground = foreground,
       assert(radius >= 0 && headerHeight >= 0),
       super('treeNode');

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TreeNodeShapeSpec<D> &&
          runtimeType == other.runtimeType &&
          kind == other.kind &&
          title == other.title &&
          subtitle == other.subtitle &&
          accent == other.accent &&
          _foreground == other._foreground &&
          radius == other.radius &&
          headerHeight == other.headerHeight &&
          collapseBadge == other.collapseBadge;

  @override
  int get hashCode => Object.hash(
    runtimeType,
    kind,
    title,
    subtitle,
    accent,
    _foreground,
    radius,
    headerHeight,
    collapseBadge,
  );

  @override
  Shape build(MarkView view, ShapeDesc desc) {
    final rect = desc.boundary.asRect;
    if (rect.isEmpty) return EmptyShape();
    final raw = desc.datum?.origin;
    final node = raw is TreeNode<D> ? raw : null;
    final runtime = collapseBadge && view is BaseTreeView<D, BaseTreeMark<D>>
        ? view.renderData
        : null;
    final collapsed =
        runtime != null &&
        node != null &&
        node.hasChildren &&
        !runtime.atLayoutDepthLimit(node) &&
        !runtime.isExpanded(node);
    final r = kind == TreeNodeKind.pill
        ? rect.shortestSide / 2
        : math.min(radius, rect.shortestSide / 2);
    final frame = ui.RRect.fromRectAndRadius(rect, ui.Radius.circular(r));
    if (!collapsed &&
        title == null &&
        subtitle == null &&
        (kind == TreeNodeKind.pill || kind == TreeNodeKind.rounded)) {
      return RectShape.fromRRect(frame, dash: desc.dash);
    }
    return TreeNodeShape._(
      frame,
      this,
      node == null ? null : title?.call(node),
      node == null ? null : subtitle?.call(node),
      collapsed ? node.childCount : 0,
      _over(
        desc.element?.mark.backgroundColor,
        _over(view.context.option.theme.background, const ui.Color(0xffffffff)),
      ),
      desc.dash,
    );
  }
}

class TreeNodeShape extends Shape with ShapeMixin {
  final ui.RRect frame;
  final TreeNodeShapeSpec spec;
  final String? title;
  final String? subtitle;
  final int hiddenChildren;
  final ui.Color _background;
  final _text = <int, ({ui.Color background, ui.Paragraph paragraph})>{};
  ui.Path? _dashed;

  TreeNodeShape._(
    this.frame,
    this.spec,
    this.title,
    this.subtitle,
    this.hiddenChildren,
    this._background,
    List<double> dash,
  ) : super(dash: dash);

  ui.Rect get _box => frame.outerRect;
  double get badgeRadius => math.min(10, _box.shortestSide / 2);
  ui.Offset get badgeCenter => _box.centerRight - ui.Offset(badgeRadius, 0);
  bool hitsBadge(ui.Offset point) =>
      hiddenChildren > 0 && (point - badgeCenter).distance <= badgeRadius;

  @override
  bool get supportsPathMorph => false;

  @override
  Boundary onBoundary() => RectBoundary.fromRect(_box);

  @override
  List<Curve?> onBuildSegments() => const [];

  @override
  bool contains(ui.Offset point, {double accuracy = 1e-9}) =>
      hitsBadge(point) ||
      (spec.kind == TreeNodeKind.diamond
          ? getPath().contains(point)
          : frame.contains(point));

  late final ui.Path _path = _buildPath();

  ui.Path _buildPath() {
    final r = _box;
    switch (spec.kind) {
      case TreeNodeKind.diamond:
        return ui.Path()..addPolygon([
          r.topCenter,
          r.centerRight,
          r.bottomCenter,
          r.centerLeft,
        ], true);
      case TreeNodeKind.underline:
        return ui.Path()
          ..moveTo(r.left, r.bottom)
          ..lineTo(r.right, r.bottom);
      default:
        return ui.Path()..addRRect(frame);
    }
  }

  @override
  ui.Path getPath() => _path;

  @override
  void onDashChanged() => _dashed = null;

  ui.Path _dash() =>
      dash.any((d) => !d.isFinite || d <= 0) ? _path : _path.dashPath(dash);

  void _drawText(
    Canvas2 canvas,
    int index,
    String value,
    ui.Rect box,
    double size,
    ui.Color background,
  ) {
    if (box.isEmpty) return;
    var cached = _text[index];
    if (cached == null || cached.background != background) {
      cached?.paragraph.dispose();
      final builder =
          ui.ParagraphBuilder(
              ui.ParagraphStyle(
                maxLines: 1,
                ellipsis: '…',
                textAlign: ui.TextAlign.center,
              ),
            )
            ..pushStyle(
              ui.TextStyle(
                color: spec._textColor(background),
                fontSize: math.min(size, box.height * 0.8),
              ),
            )
            ..addText(value);
      final paragraph = builder.build()
        ..layout(ui.ParagraphConstraints(width: box.width));
      cached = _text[index] = (background: background, paragraph: paragraph);
    }
    final paragraph = cached.paragraph;
    canvas.drawParagraph(
      paragraph,
      ui.Offset(box.left, box.center.dy - paragraph.height / 2),
    );
  }

  @override
  void onDraw(
    Canvas2 canvas,
    Boundary? viewport,
    PaintStyle style,
    double animateT,
  ) {
    final underline = spec.kind == TreeNodeKind.underline;
    if (!underline && style.canDrawArea) {
      canvas.drawPath(_path, getFillPaint(style));
    }
    if (style.canDrawStroke || underline) {
      final paint = style.canDrawStroke
          ? getStrokePaint(style)
          : (ui.Paint()
              ..color = style.fillColor ?? spec.accent
              ..style = ui.PaintingStyle.stroke
              ..strokeWidth = 1);
      canvas.drawPath(dash.isEmpty ? _path : (_dashed ??= _dash()), paint);
    }
    final r = _box;
    final header = spec.kind == TreeNodeKind.header;
    final height = header ? math.min(spec.headerHeight, r.height) : r.height;
    final fill = underline
        ? null
        : style.fillGradient?.colors.firstOrNull ?? style.fillColor;
    final body = _over(fill, _background);
    final accent = _over(spec.accent, body);
    canvas.save();
    try {
      canvas.clipRRect(frame);
      if (header || spec.kind == TreeNodeKind.card) {
        canvas.drawRect(
          ui.Rect.fromLTWH(r.left, r.top, header ? r.width : 4, height),
          ui.Paint()..color = spec.accent,
        );
      }
      final width = r.width - 12 - (hiddenChildren > 0 ? badgeRadius * 2 : 0);
      if (width > 0) {
        final titleHeight = switch (spec.kind) {
          TreeNodeKind.header => height,
          _ when title == null => 0.0,
          _ when subtitle == null => r.height,
          _ => r.height / 2,
        };
        if (title != null) {
          _drawText(
            canvas,
            0,
            title!,
            ui.Rect.fromLTWH(r.left + 6, r.top, width, titleHeight),
            14,
            header ? accent : body,
          );
        }
        if (subtitle != null) {
          _drawText(
            canvas,
            1,
            subtitle!,
            ui.Rect.fromLTWH(
              r.left + 6,
              r.top + titleHeight,
              width,
              r.height - titleHeight,
            ),
            11,
            body,
          );
        }
      }
    } finally {
      canvas.restore();
    }
    if (hiddenChildren > 0) {
      canvas.drawCircle(
        badgeCenter,
        badgeRadius,
        ui.Paint()..color = spec.accent,
      );
      _drawText(
        canvas,
        2,
        '+$hiddenChildren',
        ui.Rect.fromCircle(center: badgeCenter, radius: badgeRadius),
        10,
        accent,
      );
    }
  }

  @override
  void dispose() {
    for (final entry in _text.values) {
      entry.paragraph.dispose();
    }
    _text.clear();
    super.dispose();
  }
}
