import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/rendering.dart';
import 'package:graviz/graviz.dart';

class Canvas2 {
  final CanvasCounter? counter;

  final VoidCallback repaintCall;
  final bool Function(RenderNode)? nodeFilter;

  @internal
  final bool isCapture;

  final PaintingContext? _context;

  final Canvas? _canvas;

  Canvas2(
    this.repaintCall,
    PaintingContext context, {
    this.counter,
    this.nodeFilter,
    bool directCanvas = false,
  }) : isCapture = false,
       _context = context,
       _canvas = directCanvas ? context.canvas : null;

  Canvas2.from(this.repaintCall, Canvas c, {this.counter, this.nodeFilter})
    : isCapture = false,
      _context = null,
      _canvas = c;

  @internal
  Canvas2.capture(Canvas canvas)
    : isCapture = true,
      repaintCall = _ignoreRepaint,
      counter = null,
      nodeFilter = null,
      _context = null,
      _canvas = canvas;

  static void _ignoreRepaint() {}

  Canvas get canvas => _canvas ?? _context!.canvas;

  PaintingContext get context => _context!;

  bool get hasContext => _context != null;

  void save() {
    canvas.save();
    counter?.save();
  }

  void saveLayer(Rect? bounds, Paint paint) {
    canvas.saveLayer(bounds, paint);
    counter?.saveLayer();
  }

  void restore() {
    canvas.restore();
    counter?.restore();
  }

  void restoreToCount(int count) {
    canvas.restoreToCount(count);
    counter?.restoreToCount();
  }

  int getSaveCount() => canvas.getSaveCount();

  void translate(double dx, double dy) {
    canvas.translate(dx, dy);
    counter?.translate();
  }

  void scale(double sx, [double? sy]) {
    canvas.scale(sx, sy);
    counter?.scale();
  }

  void rotate(double radians) {
    canvas.rotate(radians);
    counter?.rotate();
  }

  void skew(double sx, double sy) {
    canvas.skew(sx, sy);
    counter?.skew();
  }

  void transform(Float64List matrix4) {
    canvas.transform(matrix4);
    counter?.transform();
  }

  Float64List getTransform() => canvas.getTransform();

  void clipRect(Rect rect, {ui.ClipOp clipOp = ui.ClipOp.intersect, bool doAntiAlias = true}) {
    canvas.clipRect(rect, clipOp: clipOp, doAntiAlias: doAntiAlias);
    counter?.clipRect();
  }

  void clipRRect(RRect rrect, {bool doAntiAlias = true}) {
    canvas.clipRRect(rrect, doAntiAlias: doAntiAlias);
    counter?.clipRRect();
  }

  void clipRSuperellipse(RSuperellipse rsuperellipse, {bool doAntiAlias = true}) {
    canvas.clipRSuperellipse(rsuperellipse, doAntiAlias: doAntiAlias);
    counter?.clipRSuperellipse();
  }

  void clipPath(Path path, {bool doAntiAlias = true}) {
    canvas.clipPath(path, doAntiAlias: doAntiAlias);
    counter?.clipPath();
  }

  Rect getLocalClipBounds() => canvas.getLocalClipBounds();

  Rect getDestinationClipBounds() => canvas.getDestinationClipBounds();

  void drawColor(Color color, BlendMode blendMode) {
    canvas.drawColor(color, blendMode);
    counter?.drawColor();
  }

  void drawLine(Offset p1, Offset p2, Paint paint) {
    canvas.drawLine(p1, p2, paint);
    counter?.drawLine();
  }

  void drawPaint(Paint paint) {
    canvas.drawPaint(paint);
    counter?.drawPaint();
  }

  void drawRect(Rect rect, Paint paint) {
    canvas.drawRect(rect, paint);
    counter?.drawRect();
  }

  void drawRRect(RRect rrect, Paint paint) {
    canvas.drawRRect(rrect, paint);
    counter?.drawRRect();
  }

  void drawDRRect(RRect outer, RRect inner, Paint paint) {
    canvas.drawDRRect(outer, inner, paint);
    counter?.drawDRRect();
  }

  void drawRSuperellipse(RSuperellipse rsuperellipse, Paint paint) {
    canvas.drawRSuperellipse(rsuperellipse, paint);
    counter?.drawRSuperellipse();
  }

  void drawOval(Rect rect, Paint paint) {
    canvas.drawOval(rect, paint);
    counter?.drawOval();
  }

  void drawCircle(Offset c, double radius, Paint paint) {
    canvas.drawCircle(c, radius, paint);
    counter?.drawCircle();
  }

  void drawArc(Rect rect, double startAngle, double sweepAngle, bool useCenter, Paint paint) {
    canvas.drawArc(rect, startAngle, sweepAngle, useCenter, paint);
    counter?.drawArc();
  }

  void drawArc2(Rect rect, Angle startAngle, Angle sweepAngle, bool useCenter, Paint paint) {
    drawArc(rect, startAngle.radians, sweepAngle.radians, useCenter, paint);
  }

  void drawPath(Path path, Paint paint) {
    canvas.drawPath(path, paint);
    counter?.drawPath();
  }

  void drawImage(ui.Image image, Offset offset, Paint paint) {
    canvas.drawImage(image, offset, paint);
    counter?.drawImage();
  }

  void drawImageRect(ui.Image image, Rect src, Rect dst, Paint paint) {
    canvas.drawImageRect(image, src, dst, paint);
    counter?.drawImageRect();
  }

  void drawImageNine(ui.Image image, Rect center, Rect dst, Paint paint) {
    canvas.drawImageNine(image, center, dst, paint);
    counter?.drawImageNine();
  }

  void drawPicture(ui.Picture picture) {
    canvas.drawPicture(picture);
    counter?.drawPicture();
  }

  void drawParagraph(ui.Paragraph paragraph, Offset offset) {
    canvas.drawParagraph(paragraph, offset);
    counter?.drawParagraph();
  }

  void drawPoints(ui.PointMode pointMode, List<Offset> points, Paint paint) {
    canvas.drawPoints(pointMode, points, paint);
    counter?.drawPoints();
  }

  void drawRawPoints(ui.PointMode pointMode, Float32List points, Paint paint) {
    canvas.drawRawPoints(pointMode, points, paint);
    counter?.drawRawPoints();
  }

  void drawVertices(ui.Vertices vertices, BlendMode blendMode, Paint paint) {
    canvas.drawVertices(vertices, blendMode, paint);
    counter?.drawVertices();
  }

  void drawAtlas(
    ui.Image atlas,
    List<RSTransform> transforms,
    List<Rect> rects,
    List<Color>? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) {
    canvas.drawAtlas(atlas, transforms, rects, colors, blendMode, cullRect, paint);
    counter?.drawAtlas();
  }

  void drawRawAtlas(
    ui.Image atlas,
    Float32List rstTransforms,
    Float32List rects,
    Int32List? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) {
    canvas.drawRawAtlas(atlas, rstTransforms, rects, colors, blendMode, cullRect, paint);
    counter?.drawRawAtlas();
  }

  void drawShadow(Path path, Color color, double elevation, bool transparentOccluder) {
    canvas.drawShadow(path, color, elevation, transparentOccluder);
    counter?.drawShadow();
  }
}
