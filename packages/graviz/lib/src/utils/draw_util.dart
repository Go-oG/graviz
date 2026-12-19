import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

extension PaintExtension on Paint {
  void reset() {
    colorFilter = null;
    blendMode = BlendMode.srcOver;
    color = const Color(0x00000000);
    colorFilter = null;
    filterQuality = FilterQuality.none;
    imageFilter = null;
    invertColors = false;
    maskFilter = null;
    shader = null;
    strokeCap = StrokeCap.butt;
    strokeJoin = StrokeJoin.miter;
    strokeMiterLimit = 4.0;
    strokeWidth = 1;
    style = PaintingStyle.stroke;
    isAntiAlias = true;
  }
}

extension TextStyleExt on TextStyle {
  TextPainter toPainter(
    String text, {
    TextAlign textAlign = TextAlign.center,
    TextDirection textDirection = TextDirection.ltr,
    int? maxLines,
    String? ellipsis,
    double textScaleFactor = 1,
    TextWidthBasis textWidthBasis = TextWidthBasis.longestLine,
  }) {
    return TextPainter(
      textScaler: TextScaler.linear(textScaleFactor),
      text: TextSpan(text: text, style: this),
      textAlign: textAlign,
      textDirection: textDirection,
      maxLines: maxLines,
      ellipsis: ellipsis,
      textWidthBasis: textWidthBasis,
    );
  }
}

final class RectsRenderer {
  RectsRenderer._();

  static const int _maxVerticesPerBatch = 65535;
  static const int _verticesPerRect = 4;
  static const int _indicesPerRect = 6;

  static const int maxRectsPerBatch = _maxVerticesPerBatch ~/ _verticesPerRect;

  /// 复用单一可增长索引缓冲区，通过 sublistView 切片避免按 rectCount 无界缓存
  static Uint16List _sharedIndices = Uint16List(0);
  static int _sharedRectCapacity = 0;

  static void drawRectBatch(ui.Canvas canvas, Float32List xywh, ui.Paint paint) {
    final int rectCount = xywh.length >> 2;
    if (rectCount == 0) return;

    int rectStart = 0;
    while (rectStart < rectCount) {
      final int batchRectCount = math.min(maxRectsPerBatch, rectCount - rectStart);
      _drawRectBatchChunk(canvas, xywh, rectStart: rectStart, rectCount: batchRectCount, paint: paint);
      rectStart += batchRectCount;
    }
  }

  static void _drawRectBatchChunk(
    ui.Canvas canvas,
    Float32List xywh, {
    required int rectStart,
    required int rectCount,
    required ui.Paint paint,
  }) {
    final int vertexCount = rectCount * _verticesPerRect;
    final Float32List positions = Float32List(vertexCount * 2);
    int posOffset = 0;
    int dataOffset = rectStart * 4;

    for (int i = 0; i < rectCount; i++) {
      final double x = xywh[dataOffset];
      final double y = xywh[dataOffset + 1];
      final double w = xywh[dataOffset + 2];
      final double h = xywh[dataOffset + 3];
      dataOffset += 4;
      final double x2 = x + w;
      final double y2 = y + h;
      positions[posOffset] = x;
      positions[posOffset + 1] = y;
      positions[posOffset + 2] = x2;
      positions[posOffset + 3] = y;
      positions[posOffset + 4] = x2;
      positions[posOffset + 5] = y2;
      positions[posOffset + 6] = x;
      positions[posOffset + 7] = y2;
      posOffset += 8;
    }

    final Uint16List indices = _getOrCreateIndices(rectCount);

    final ui.Vertices vertices = ui.Vertices.raw(ui.VertexMode.triangles, positions, indices: indices);
    try {
      canvas.drawVertices(vertices, ui.BlendMode.srcOver, paint);
    } finally {
      vertices.dispose();
    }
  }

  static Uint16List _getOrCreateIndices(int rectCount) {
    if (rectCount > _sharedRectCapacity) {
      final int targetCapacity = math.min(
        maxRectsPerBatch,
        math.max(rectCount, _sharedRectCapacity == 0 ? rectCount : _sharedRectCapacity * 2),
      );
      final Uint16List indices = Uint16List(targetCapacity * _indicesPerRect);
      if (_sharedRectCapacity > 0) {
        indices.setRange(0, _sharedRectCapacity * _indicesPerRect, _sharedIndices);
      }
      int index = _sharedRectCapacity * _indicesPerRect;
      int vertexBase = _sharedRectCapacity * _verticesPerRect;
      for (int i = _sharedRectCapacity; i < targetCapacity; i++) {
        indices[index] = vertexBase;
        indices[index + 1] = vertexBase + 1;
        indices[index + 2] = vertexBase + 2;

        indices[index + 3] = vertexBase;
        indices[index + 4] = vertexBase + 2;
        indices[index + 5] = vertexBase + 3;
        index += 6;
        vertexBase += 4;
      }
      _sharedIndices = indices;
      _sharedRectCapacity = targetCapacity;
    }
    return Uint16List.sublistView(_sharedIndices, 0, rectCount * _indicesPerRect);
  }
}

void drawShadows(Canvas2 canvas, Path path, List<BoxShadow> shadows) {
  if (shadows.isEmpty) {
    return;
  }
  Rect? cachedZone;
  for (final BoxShadow shadow in shadows) {
    final Paint shadowPainter = shadow.toPaint();
    final offset = shadow.offset;
    if (shadow.spreadRadius == 0) {
      if (offset == Offset.zero) {
        canvas.drawPath(path, shadowPainter);
      } else {
        canvas.save();
        canvas.translate(offset.dx, offset.dy);
        canvas.drawPath(path, shadowPainter);
        canvas.restore();
      }
    } else {
      final zone = cachedZone ??= path.getBounds();
      final double xScale = zone.width > 0 ? (zone.width + shadow.spreadRadius * 2) / zone.width : 1.0;
      final double yScale = zone.height > 0 ? (zone.height + shadow.spreadRadius * 2) / zone.height : 1.0;
      final center = zone.center;
      canvas.save();
      canvas.translate(offset.dx + center.dx, offset.dy + center.dy);
      canvas.scale(xScale, yScale);
      canvas.translate(-center.dx, -center.dy);
      canvas.drawPath(path, shadowPainter);
      canvas.restore();
    }
  }
}

///忽略掉边框属性
Float32List? drawFillRects(Canvas2 canvas, List<Rect> rectList, PaintStyle style, {int limit = 10}) {
  if (!style.canDrawArea) {
    return null;
  }
  final paint = style.asPaint(false);
  if (rectList.length <= limit || style.fillGradient != null) {
    for (var r in rectList) {
      canvas.drawRect(r, paint);
    }
    return null;
  }

  Float32List xywhList = Float32List(rectList.length * 4);
  for (var i = 0; i < rectList.length; i++) {
    final r = rectList[i];
    final base = i * 4;
    xywhList[base] = r.left;
    xywhList[base + 1] = r.top;
    xywhList[base + 2] = r.width;
    xywhList[base + 3] = r.height;
  }
  RectsRenderer.drawRectBatch(canvas.canvas, xywhList, paint);
  return xywhList;
}

void drawCircles(Canvas2 canvas, List<Offset> centerList, List<double> radiusList, PaintStyle style) {
  if (!style.canDraw) {
    return;
  }
  if (centerList.length != radiusList.length) {
    throw ArgumentError();
  }
  if (centerList.isEmpty) {
    return;
  }

  final canDrawArea = style.canDrawArea;
  final canDrawStroke = style.canDrawStroke;
  final areaPaint = style.asPaint(false);
  final stokePaint = style.asPaint(true);
  for (var i = 0; i < centerList.length; i++) {
    final c = centerList[i];
    final r = radiusList[i];
    if (canDrawArea) {
      canvas.drawCircle(c, r, areaPaint);
    }
    if (canDrawStroke) {
      canvas.drawCircle(c, r, stokePaint);
    }
  }
}
