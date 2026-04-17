import 'dart:math';
import 'dart:ui' as ui;

import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart' hide Curve;

final class TextShape extends Shape {
  @override
  bool get supportsPathMorph => false;

  final Text2 textNode;

  TextShape({
    required String text,
    LabelStyle labelStyle = const LabelStyle(textStyle: TextStyle(color: Colors.black, fontSize: 17)),
    double? maxWidth,
    double? maxHeight,
    Offset alignPoint = Offset.zero,
    Alignment align = Alignment.center,
  }) : textNode = Text2(
         text: text,
         labelStyle: labelStyle,
         maxWidth: maxWidth,
         maxHeight: maxHeight,
         alignPoint: alignPoint,
         align: align,
       );

  @override
  Boundary get boundary => RectBoundary.fromRect(textNode.boundary);

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => textNode.contains(point);

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    textNode.draw(canvas, null);
  }

  @override
  void rebuild() {
    textNode.rebuild();
    super.rebuild();
  }

  @override
  List<Curve?> get segments => const [];

  @override
  Path? getPath() => null;

  @override
  Path? lerp(covariant TextShape end, double t) => null;

  @override
  void dispose() {
    textNode.dispose();
    super.dispose();
  }
}

/// 可缓存和绘制文本标签的底层对象
///
/// [Text2] 负责文本排版、对齐、旋转、装饰线和透明度处理，并缓存
/// [ui.Paragraph] 以避免在每次绘制时重复排版。修改排版相关字段后应调用
/// [rebuild] 使缓存失效
class Text2 implements Disposable {
  /// 用于透明度合成的共享画笔
  static final _alphaPaint = Paint();

  /// 是否参与排版和绘制
  bool show = true;

  /// 要绘制的文本内容
  String text;

  /// 文本的字体、颜色、对齐、旋转和装饰配置
  LabelStyle labelStyle;

  /// 当前对象对文本宽度的限制，非正数表示不设置限制
  double? maxWidth;

  /// 当前对象对文本高度的限制，非正数表示不设置限制
  double? maxHeight;

  /// 引导线的绘制样式
  PaintStyle? labelLine;

  /// 引导线的路径
  Path? labelLinePath;

  /// 绘制时使用的透明度，取值范围通常为 0 到 1
  double alpha = 1;

  /// 文本的对齐锚点
  @protected
  Offset mAlignPoint = Offset.zero;

  /// 文本相对于 [mAlignPoint] 的对齐方式
  @protected
  Alignment mAlign = Alignment.center;

  /// 与标签旋转状态同步的角度，供标签变换和复用逻辑使用
  Angle rotate = Angle.zero;

  Text2({
    required this.text,
    this.labelStyle = const LabelStyle(textStyle: TextStyle(color: Colors.black, fontSize: 17)),
    this.maxWidth,
    this.maxHeight,
    this.labelLine,
    this.labelLinePath,
    Offset alignPoint = Offset.zero,
    Alignment align = Alignment.center,
  }) {
    mAlignPoint = alignPoint;
    mAlign = align;
  }

  /// 已构建的文本绘制对象，包含 Paragraph 和装饰背景缓存
  _TextDrawable? _drawable;

  /// 返回可绘制对象，并在需要时惰性构建排版结果
  _TextDrawable? _getDrawable() {
    if (text.isEmpty || !show || !labelStyle.show) {
      return null;
    }
    if (_drawable != null) {
      return _drawable;
    }
    _drawable = _buildDrawable();
    return _drawable;
  }

  /// 释放当前的排版缓存
  ///
  /// 文本内容、样式或尺寸限制发生变化后，下一次绘制会重新排版
  void rebuild() {
    _drawable?.dispose();
    _drawable = null;
  }

  /// 更新文本样式、尺寸限制、位置或对齐方式
  ///
  /// 只有排版相关属性发生变化时才会调用 [rebuild]。传入 `null` 表示保留
  /// 对应的当前值
  void update({LabelStyle? style, double? maxWidth, double? maxHeight, Offset? position, Alignment? align}) {
    if (align != null && align != mAlign) {
      mAlign = align;
    }
    if (position != null && position != mAlignPoint) {
      mAlignPoint = position;
    }
    if (style != null && labelStyle != style) {
      labelStyle = style;
      rebuild();
    }
    if (maxWidth != null && maxWidth != this.maxWidth) {
      this.maxWidth = maxWidth;
      rebuild();
    }
    if (maxHeight != null && maxHeight != this.maxHeight) {
      this.maxHeight = maxHeight;
      rebuild();
    }
  }

  /// 更新引导线样式和路径
  ///
  /// 引导线会在文本之前绘制。传入 `null` 的样式不会清除已有样式，路径参数
  /// 则会直接替换当前路径
  void updateLabelLine({PaintStyle? style, Path? path}) {
    if (style != null && labelLine != style) {
      labelLine = style;
    }
    labelLinePath = path;
  }

  /// 返回当前文本的对齐锚点
  Offset get offset => mAlignPoint;

  /// 返回文本相对于当前锚点的对齐方式
  Alignment get alignment => mAlign;

  /// 根据当前文本和样式构建绘制对象
  ///
  /// 根据处理后的文本内容选择水平或竖直排版方式
  _TextDrawable _buildDrawable() {
    final drawText = _adjustText(text);
    if (drawText == null || drawText.isEmpty) {
      return _TextDrawable(
        paragraph: null,
        boxPainter: null,
        boxConfig: null,
        textRect: Rect.zero,
        maxWidth: effectiveMaxWidth,
        maxHeight: effectiveMaxHeight,
      );
    }
    if (labelStyle.direction == AxisDir.horizontal) {
      return _toDrawableForH(drawText);
    }
    return _toDrawableForV(drawText);
  }

  /// 按水平方向排版文本，并根据最大高度收缩最大行数。
  _TextDrawable _toDrawableForH(String drawText) {
    final maxWidth = effectiveMaxWidth;
    final maxHeight = effectiveMaxHeight;
    var maxLines = _effectiveMaxLines(labelStyle.maxLines);
    var paragraph = _buildParagraph(drawText, maxLines: maxLines);
    var contentWidth = _layoutParagraph(paragraph, maxWidth);
    if (paragraph.height > maxHeight) {
      final lineHeight = _preferredLineHeight(labelStyle.textStyle);
      if (lineHeight > 0) {
        final heightMaxLines = (maxHeight / lineHeight).floor();
        if (heightMaxLines > 0 && (maxLines == null || heightMaxLines < maxLines)) {
          paragraph.dispose();
          maxLines = heightMaxLines;
          paragraph = _buildParagraph(drawText, maxLines: maxLines);
          contentWidth = _layoutParagraph(paragraph, maxWidth);
        }
      }
    }
    return _toDrawable(paragraph, contentWidth);
  }

  /// 按竖排规则重排字符后创建文本绘制对象
  _TextDrawable _toDrawableForV(String drawText) {
    final maxWidth = effectiveMaxWidth;
    final maxHeight = effectiveMaxHeight;
    final lineHeight = _preferredLineHeight(labelStyle.textStyle);
    final characterSize = drawText.characters.length;
    int maxRow;
    if (lineHeight <= 0 || maxHeight.isNaN || maxHeight.isInfinite) {
      maxRow = characterSize;
    } else {
      maxRow = (maxHeight / lineHeight).ceil();
    }
    maxRow = maxRow.clamp(1, characterSize);
    if (labelStyle.maxLines > 0 && maxRow > labelStyle.maxLines) {
      maxRow = labelStyle.maxLines;
    }

    final charMaxWidth = _maxCharWidth(labelStyle.textStyle);
    int maxCol = (characterSize / maxRow).ceil();
    double layoutMaxWidth = maxCol * charMaxWidth;
    if (charMaxWidth > 0 && layoutMaxWidth > maxWidth) {
      layoutMaxWidth = maxWidth;
      maxCol = (layoutMaxWidth / charMaxWidth).ceil();
    }

    drawText = _toVerticalText(text: drawText, cols: maxCol, rows: maxRow);

    final paragraph = _buildParagraph(drawText, maxLines: maxRow, textScale: labelStyle.textScale);
    final contentWidth = _layoutParagraph(paragraph, layoutMaxWidth);
    return _toDrawable(paragraph, contentWidth);
  }

  /// 将 Paragraph 和装饰背景封装为可复用的绘制对象
  _TextDrawable _toDrawable(ui.Paragraph paragraph, double contentWidth) {
    final textRect = _computeTextPosition(contentWidth, paragraph.height);
    final boxPainter = labelStyle.decoration?.createBoxPainter(() {});
    ImageConfiguration? boxConfig;
    if (boxPainter != null) {
      boxConfig = ImageConfiguration(size: textRect.size);
    }
    return _TextDrawable(
      paragraph: paragraph,
      boxPainter: boxPainter,
      boxConfig: boxConfig,
      textRect: textRect,
      maxWidth: effectiveMaxWidth,
      maxHeight: effectiveMaxHeight,
    );
  }

  /// 返回对象和样式共同决定的有效最大宽度
  double get effectiveMaxWidth => _validLimit(maxWidth, labelStyle.maxWidth);

  /// 返回对象和样式共同决定的有效最大高度
  double get effectiveMaxHeight => _validLimit(maxHeight, labelStyle.maxHeight);

  /// 从对象级限制和样式级限制中选择第一个有效的正数限制
  double _validLimit(double? v1, double? v2) {
    if (v1 != null && v1 > 0) {
      return v1;
    }
    if (v2 != null && v2 > 0) {
      return v2;
    }
    return double.infinity;
  }

  /// 创建段落对象，并应用文本对齐、缩放、最大行数和省略号配置
  ui.Paragraph _buildParagraph(String drawText, {required int? maxLines, double textScale = 1}) {
    final scaler = _textScaler(textScale);
    final builder = ui.ParagraphBuilder(
      labelStyle.textStyle.getParagraphStyle(
        textAlign: labelStyle.textAlign,
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: maxLines,
        ellipsis: labelStyle.ellipsis,
      ),
    )..pushStyle(labelStyle.textStyle.getTextStyle(textScaler: scaler));
    builder.addText(drawText);
    return builder.build();
  }

  /// 按最大宽度布局段落，并返回实际内容宽度
  double _layoutParagraph(ui.Paragraph paragraph, double maxWidth) {
    paragraph.layout(ui.ParagraphConstraints(width: maxWidth));
    if (maxWidth.isFinite) {
      return paragraph.maxIntrinsicWidth.clamp(0, maxWidth).toDouble();
    }

    final contentWidth = paragraph.maxIntrinsicWidth;
    if (contentWidth.isFinite) {
      paragraph.layout(ui.ParagraphConstraints(width: contentWidth));
    }
    return contentWidth;
  }

  /// 测量当前文本样式的首选行高
  double _preferredLineHeight(TextStyle style) {
    final paragraph = _buildMeasureParagraph(' ', style);
    paragraph.layout(const ui.ParagraphConstraints(width: double.infinity));
    final height = paragraph.height;
    paragraph.dispose();
    return height;
  }

  /// 使用代表性字符估算当前文本样式的最大字符宽度
  double _maxCharWidth(TextStyle style) {
    final paragraph = _buildMeasureParagraph('的\n款\n宽\nW\n1', style);
    paragraph.layout(const ui.ParagraphConstraints(width: double.infinity));
    double maxWidth = 0;
    for (var i = 0; i < paragraph.numberOfLines; i++) {
      final line = paragraph.getLineMetricsAt(i);
      if (line != null && line.width > maxWidth) {
        maxWidth = line.width;
      }
    }
    paragraph.dispose();
    return maxWidth;
  }

  /// 创建仅用于测量文本尺寸的段落对象
  ui.Paragraph _buildMeasureParagraph(String text, TextStyle style) {
    final builder = ui.ParagraphBuilder(
      style.getParagraphStyle(textAlign: TextAlign.left, textDirection: TextDirection.ltr),
    )..pushStyle(style.getTextStyle());
    builder.addText(text);
    return builder.build();
  }

  /// 将非正的最大行数转换为无限制
  int? _effectiveMaxLines(int maxLines) {
    return maxLines > 0 ? maxLines : null;
  }

  /// 将文本缩放值转换为 Flutter 的 TextScaler
  TextScaler _textScaler(double scale) {
    return scale == 1 ? TextScaler.noScaling : TextScaler.linear(scale);
  }

  /// 应用最大字符数限制，并将空文本转换为 `null`
  String? _adjustText(String? rawText) {
    var text = rawText?.toString();
    if (text == null || text.isEmpty) {
      return null;
    }
    if (labelStyle.maxLength > 0 && text.characters.length > labelStyle.maxLength) {
      text = text.characters.take(labelStyle.maxLength).toString();
    }
    return text;
  }

  /// 将文本按列优先顺序插入换行符，生成竖排文本
  String _toVerticalText({required String text, required int cols, required int rows}) {
    final charList = text.characters.toList();
    final result = StringBuffer();
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final index = c * rows + r;
        if (index < charList.length) {
          result.write(charList[index]);
        }
      }
      result.write('\n');
    }
    return result.toString();
  }

  /// 返回以原点为中心的文本矩形
  Rect _computeTextPosition(double width, double height) {
    return Rect.fromLTWH(-width / 2, -height / 2, width, height);
  }

  /// 返回当前锚点和对齐方式下的未旋转文本边界
  Rect get boundary => boundaryAt(mAlignPoint, mAlign);

  /// 使用已有文字布局计算指定锚点和对齐方式的未旋转边界
  Rect boundaryAt(Offset position, Alignment align) {
    final drawable = _getDrawable();
    if (drawable == null) {
      return Rect.zero;
    }
    return drawable.alignRect(position, align, labelStyle.textScale);
  }

  /// 返回包含文本旋转和引导线的保守绘制范围
  Rect get paintBounds {
    final rect = boundary;
    final angle = labelStyle.rotate;
    final width = rect.width * angle.cos.abs() + rect.height * angle.sin.abs();
    final height = rect.width * angle.sin.abs() + rect.height * angle.cos.abs();
    var bounds = Rect.fromCenter(center: rect.center, width: width, height: height).inflate(1);
    final line = labelLinePath;
    if (line != null) bounds = bounds.expandToInclude(line.getBounds().inflate((labelLine?.strokeWidth ?? 0) / 2));
    return bounds;
  }

  /// 返回考虑文本旋转后的标签边界，用于碰撞检测和标签布局
  Rect get labelBounds {
    final rect = boundary;
    if (rect.isEmpty) {
      return rect;
    }

    final rotate = labelStyle.rotate;
    if (rotate.isZero) {
      return rect;
    }

    final center = rect.center;
    final sinValue = rotate.sin;
    final cosValue = rotate.cos;

    Offset rotatePoint(Offset point) {
      final dx = point.dx - center.dx;
      final dy = point.dy - center.dy;
      return Offset(center.dx + dx * cosValue - dy * sinValue, center.dy + dx * sinValue + dy * cosValue);
    }

    final lt = rotatePoint(rect.topLeft);
    final rt = rotatePoint(rect.topRight);
    final rb = rotatePoint(rect.bottomRight);
    final lb = rotatePoint(rect.bottomLeft);
    return Rect.fromLTRB(
      min(min(lt.dx, rt.dx), min(rb.dx, lb.dx)),
      min(min(lt.dy, rt.dy), min(rb.dy, lb.dy)),
      max(max(lt.dx, rt.dx), max(rb.dx, lb.dx)),
      max(max(lt.dy, rt.dy), max(rb.dy, lb.dy)),
    );
  }

  /// 返回未旋转文本边界的中心点
  Offset get boxCenter => boundary.center;

  /// 判断给定点是否位于未旋转文本边界内
  bool contains(Offset point) => labelBounds.contains(point);

  /// 在画布上绘制引导线、背景装饰和文本
  ///
  /// 当 [viewport] 不为空时，完全位于视口外的标签会被跳过。透明度小于 1
  /// 时使用图层合成，避免分别改变文本排版和装饰缓存
  void draw(Canvas2 canvas, Boundary? viewport) {
    if (!show || alpha <= 0) {
      return;
    }
    final needsAlphaLayer = alpha < 1;
    Rect? bounds;
    if (viewport != null || needsAlphaLayer) {
      bounds = paintBounds;
      if (viewport != null && !viewport.asRect.overlaps(bounds)) return;
    }
    if (needsAlphaLayer) {
      // 使用标签自身紧凑包围盒限定离屏图层，避免全屏 saveLayer(null)
      _alphaPaint.color = const Color(0xFFFFFFFF).withValues(alpha: alpha);
      final layerBounds = bounds != null && bounds.isFinite && !bounds.isEmpty ? bounds : null;
      canvas.saveLayer(layerBounds, _alphaPaint);
    }
    _drawLabelLine(canvas);
    _getDrawable()?.draw(canvas, labelStyle.rotate, labelStyle.textScale, mAlignPoint, mAlign);
    if (needsAlphaLayer) canvas.restore();
  }

  /// 绘制引导线，样式或路径缺失时跳过
  void _drawLabelLine(Canvas2 canvas) {
    final style = labelLine;
    final path = labelLinePath;
    if (style == null || !style.canDrawStroke || path == null) {
      return;
    }
    canvas.drawPath(path, style.asPaint(true));
  }

  @override
  void dispose() {
    rebuild();
  }
}

class _TextDrawable {
  final ui.Paragraph? paragraph;
  final BoxPainter? boxPainter;
  final ImageConfiguration? boxConfig;
  final Rect textRect;
  final double maxWidth;
  final double maxHeight;

  _TextDrawable({
    required this.paragraph,
    required this.boxPainter,
    required this.boxConfig,
    required this.textRect,
    required double? maxWidth,
    required double? maxHeight,
  }) : maxWidth = maxWidth ?? double.infinity,
       maxHeight = maxHeight ?? double.infinity;

  void draw(Canvas2 canvas, Angle rotate, double scale, Offset point, Alignment align) {
    final paragraph = this.paragraph;
    if (paragraph == null) {
      return;
    }

    final rect = alignRect(point, align, scale);
    // 无缩放、无旋转且无背景装饰时直接按左上角绘制，省去 save/translate/scale/rotate/restore 开销
    if (scale == 1 && rotate.isZero && boxPainter == null) {
      canvas.drawParagraph(paragraph, rect.topLeft);
      return;
    }
    final width = textRect.width;
    final height = textRect.height;
    canvas.save();
    canvas.translate(rect.center.dx, rect.center.dy);
    if (scale != 1) {
      canvas.scale(scale, scale);
    }
    if (!rotate.isZero) {
      canvas.rotate(rotate.radians);
    }
    canvas.translate(-width / 2, -height / 2);
    if (boxPainter != null && boxConfig != null) {
      boxPainter?.paint(canvas.canvas, Offset.zero, boxConfig!);
    }
    canvas.drawParagraph(paragraph, Offset.zero);
    canvas.restore();
  }

  Rect alignRect(Offset point, Alignment align, double scale) {
    return alignToRect(point, align, textRect.width * scale, textRect.height * scale);
  }

  void dispose() {
    try {
      paragraph?.dispose();
    } catch (_) {}

    boxPainter?.dispose();
  }
}
