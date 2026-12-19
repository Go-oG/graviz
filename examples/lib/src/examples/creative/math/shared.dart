import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

const double mathTau = math.pi * 2;

typedef MathShapeFactory = Shape Function(MarkView view, Size size);
typedef MathDrawCall = void Function(Canvas2 canvas, Size size);

ChartOption buildSingleShapeOption(MathShapeFactory shapeFactory) {
  return ChartOption(
    marks: [
      ShapeMark<int>(
        dataProvider: ConstDataProvider([0]),
        encoders: [],
        xFun: (_, _) => const Num.percent(0.5),
        yFun: (_, _) => const Num.percent(0.5),
        shapeBuilder: (view, _, _) => shapeFactory(view, view.size),
        animation: AnimationSpec.none,
      ),
    ],
    coord: [CustomCoord()],
    interactions: Interactions.none,
  );
}

CustomShape buildCustomMathShape(Size size, MathDrawCall drawCall) {
  return CustomShape(
    shapeSize: size,
    position: Offset(size.width / 2, size.height / 2),
    drawCall: (canvas, viewport, style, animateT, shapeSize) => drawCall(canvas, shapeSize),
  );
}

ChartOption buildPathOption(
  Float32List points, {
  required List<Color> colors,
  double strokeWidth = 1.8,
  double padding = 24,
  bool close = false,
}) {
  final drawPoints = close ? closePolyline(points) : points;
  final bounds = MathBounds.fromPoints(drawPoints);
  return buildSingleShapeOption(
    (_, size) => buildCustomMathShape(size, (canvas, shapeSize) {
      drawMathBackground(canvas, shapeSize);
      drawPolyline(
        canvas,
        shapeSize,
        drawPoints,
        bounds,
        colors: colors,
        strokeWidth: strokeWidth,
        padding: padding,
        close: close,
      );
    }),
  );
}

ChartOption buildPointOption(
  Float32List points, {
  required Color color,
  double pointSize = 1.2,
  double padding = 20,
  Color? background,
}) {
  final bounds = MathBounds.fromPoints(points);
  return buildSingleShapeOption(
    (_, size) => buildCustomMathShape(size, (canvas, shapeSize) {
      drawMathBackground(canvas, shapeSize, color: background);
      drawPointCloud(
        canvas,
        shapeSize,
        points,
        bounds,
        color: color,
        pointSize: pointSize,
        padding: padding,
      );
    }),
  );
}

ChartOption buildHeatmapOption(HeatmapData data, {double padding = 18}) {
  return buildSingleShapeOption(
    (_, size) => buildCustomMathShape(size, (canvas, shapeSize) {
      drawMathBackground(canvas, shapeSize);
      drawHeatmap(canvas, shapeSize, data, padding: padding);
    }),
  );
}

Float32List sampleParametric(
  int count,
  double start,
  double end,
  Offset Function(double t) sampler,
) {
  final points = Float32List(count * 2);
  final step = count <= 1 ? 0 : (end - start) / (count - 1);
  for (var i = 0; i < count; i++) {
    final p = sampler(start + step * i);
    final j = i * 2;
    points[j] = p.dx;
    points[j + 1] = p.dy;
  }
  return points;
}

Float32List closePolyline(Float32List points) {
  if (points.length < 4) {
    return points;
  }
  final last = points.length - 2;
  if (points[0] == points[last] && points[1] == points[last + 1]) {
    return points;
  }
  final result = Float32List(points.length + 2)..setAll(0, points);
  result[points.length] = points[0];
  result[points.length + 1] = points[1];
  return result;
}

void drawMathBackground(Canvas2 canvas, Size size, {Color? color}) {
  final rect = Offset.zero & size;
  final paint = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.fill
    ..color = color ?? const Color(0xffffffff);
  canvas.drawRect(rect, paint);
}

void drawPolyline(
  Canvas2 canvas,
  Size size,
  Float32List points,
  MathBounds bounds, {
  required List<Color> colors,
  double strokeWidth = 1.8,
  double padding = 24,
  bool close = false,
}) {
  if (points.length < 4 || !bounds.isValid) {
    return;
  }
  final rect = drawingRect(size, padding: padding);
  final mapper = MathMapper.fit(bounds, rect);
  final paint = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1.0, math.min(size.shortestSide / 130, strokeWidth)) / mapper.scale
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  if (colors.length <= 1) {
    paint.color = colors.firstOrNull ?? const Color(0xff111827);
  } else {
    paint.shader = ui.Gradient.linear(
      Offset(bounds.minX, bounds.minY),
      Offset(bounds.maxX, bounds.maxY),
      colors,
      colorStops(colors),
    );
  }
  drawInMathSpace(canvas, mapper, () {
    canvas.drawRawPoints(ui.PointMode.polygon, points, paint);
  });
}

void drawPointCloud(
  Canvas2 canvas,
  Size size,
  Float32List points,
  MathBounds bounds, {
  required Color color,
  double pointSize = 1.2,
  double padding = 20,
}) {
  if (points.length < 2 || !bounds.isValid) {
    return;
  }
  final rect = drawingRect(size, padding: padding);
  final mapper = MathMapper.fit(bounds, rect);
  final paint = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = math.max(0.7, math.min(size.shortestSide / 180, pointSize)) / mapper.scale
    ..color = color;
  drawInMathSpace(canvas, mapper, () {
    canvas.drawRawPoints(ui.PointMode.points, points, paint);
  });
}

void drawHeatmap(Canvas2 canvas, Size size, HeatmapData data, {double padding = 18}) {
  final rect = fittedRect(size, aspect: data.width / data.height, padding: padding);
  final cellW = rect.width / data.width;
  final cellH = rect.height / data.height;
  final paint = Paint()
    ..isAntiAlias = false
    ..style = PaintingStyle.fill
    ..color = const Color(0xffffffff);
  canvas.save();
  canvas.translate(rect.left, rect.top);
  canvas.scale(cellW, cellH);
  canvas.drawVertices(data.vertices, ui.BlendMode.srcOver, paint);
  canvas.restore();
}

void drawInMathSpace(Canvas2 canvas, MathMapper mapper, VoidCallback draw) {
  canvas.save();
  canvas.translate(mapper.centerX, mapper.centerY);
  canvas.scale(mapper.scale, -mapper.scale);
  canvas.translate(-mapper.midX, -mapper.midY);
  draw();
  canvas.restore();
}

Rect drawingRect(Size size, {double padding = 24}) {
  final inset = math.min(math.min(size.width, size.height) * 0.10, padding);
  return Rect.fromLTWH(
    inset,
    inset,
    math.max(1.0, size.width - inset * 2),
    math.max(1.0, size.height - inset * 2),
  );
}

Rect fittedRect(Size size, {required double aspect, double padding = 18}) {
  final outer = drawingRect(size, padding: padding);
  var width = outer.width;
  var height = width / aspect;
  if (height > outer.height) {
    height = outer.height;
    width = height * aspect;
  }
  return Rect.fromCenter(center: outer.center, width: width, height: height);
}

int argb(int a, int r, int g, int b) {
  return ((a & 0xff) << 24) | ((r & 0xff) << 16) | ((g & 0xff) << 8) | (b & 0xff);
}

int lerpArgb(int from, int to, double t) {
  final v = t.clamp(0.0, 1.0).toDouble();
  final a = ((from >> 24) & 0xff) + ((((to >> 24) & 0xff) - ((from >> 24) & 0xff)) * v).round();
  final r = ((from >> 16) & 0xff) + ((((to >> 16) & 0xff) - ((from >> 16) & 0xff)) * v).round();
  final g = ((from >> 8) & 0xff) + ((((to >> 8) & 0xff) - ((from >> 8) & 0xff)) * v).round();
  final b = (from & 0xff) + (((to & 0xff) - (from & 0xff)) * v).round();
  return argb(a, r, g, b);
}

int paletteColor(double value, List<int> colors) {
  if (colors.isEmpty) {
    return 0xff111827;
  }
  if (colors.length == 1) {
    return colors.first;
  }
  final v = value.clamp(0.0, 1.0).toDouble();
  final scaled = v * (colors.length - 1);
  var index = scaled.floor();
  if (index < 0) {
    index = 0;
  } else if (index > colors.length - 2) {
    index = colors.length - 2;
  }
  return lerpArgb(colors[index], colors[index + 1], scaled - index);
}

List<double>? colorStops(List<Color>? colors) {
  if (colors == null || colors.length <= 1) {
    return null;
  }
  if (colors.length == 2) {
    return [0, 1];
  }
  final interval = 1 / (colors.length - 1);

  return List.generate(colors.length, (i) => i * interval);
}

final class MathBounds {
  final double minX;
  final double maxX;
  final double minY;
  final double maxY;

  const MathBounds({
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
  });

  factory MathBounds.fromPoints(Float32List points) {
    var minX = double.infinity;
    var maxX = -double.infinity;
    var minY = double.infinity;
    var maxY = -double.infinity;
    for (var i = 0; i < points.length; i += 2) {
      final x = points[i];
      final y = points[i + 1];
      if (!x.isFinite || !y.isFinite) {
        continue;
      }
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
    return MathBounds(minX: minX, maxX: maxX, minY: minY, maxY: maxY);
  }

  bool get isValid => minX.isFinite && maxX.isFinite && minY.isFinite && maxY.isFinite;
}

final class MathMapper {
  final double centerX;
  final double centerY;
  final double midX;
  final double midY;
  final double scale;

  const MathMapper({
    required this.centerX,
    required this.centerY,
    required this.midX,
    required this.midY,
    required this.scale,
  });

  factory MathMapper.fit(MathBounds bounds, Rect rect) {
    final modelW = math.max(1e-9, bounds.maxX - bounds.minX);
    final modelH = math.max(1e-9, bounds.maxY - bounds.minY);
    return MathMapper(
      centerX: rect.center.dx,
      centerY: rect.center.dy,
      midX: (bounds.minX + bounds.maxX) / 2,
      midY: (bounds.minY + bounds.maxY) / 2,
      scale: math.min(rect.width / modelW, rect.height / modelH) * 0.94,
    );
  }

  Offset map(double x, double y) {
    return Offset(centerX + (x - midX) * scale, centerY - (y - midY) * scale);
  }
}

final class HeatmapData {
  final int width;
  final int height;
  final Uint32List argb;
  ui.Vertices? _vertices;

  HeatmapData({required this.width, required this.height, required this.argb});

  ui.Vertices get vertices => _vertices ??= _buildVertices();

  ui.Vertices _buildVertices() {
    final cellCount = width * height;
    final positions = Float32List(cellCount * 8);
    final colors = Int32List(cellCount * 4);
    final indices = Uint16List(cellCount * 6);
    var positionOffset = 0;
    var colorOffset = 0;
    var indexOffset = 0;
    var colorIndex = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final vertexBase = colorOffset;
        final x2 = x + 1.01;
        final y2 = y + 1.01;
        positions[positionOffset] = x.toDouble();
        positions[positionOffset + 1] = y.toDouble();
        positions[positionOffset + 2] = x2;
        positions[positionOffset + 3] = y.toDouble();
        positions[positionOffset + 4] = x2;
        positions[positionOffset + 5] = y2;
        positions[positionOffset + 6] = x.toDouble();
        positions[positionOffset + 7] = y2;
        positionOffset += 8;

        final color = argb[colorIndex].toSigned(32);
        colors[colorOffset] = color;
        colors[colorOffset + 1] = color;
        colors[colorOffset + 2] = color;
        colors[colorOffset + 3] = color;
        colorOffset += 4;
        colorIndex++;

        indices[indexOffset] = vertexBase;
        indices[indexOffset + 1] = vertexBase + 1;
        indices[indexOffset + 2] = vertexBase + 2;
        indices[indexOffset + 3] = vertexBase;
        indices[indexOffset + 4] = vertexBase + 2;
        indices[indexOffset + 5] = vertexBase + 3;
        indexOffset += 6;
      }
    }
    return ui.Vertices.raw(ui.VertexMode.triangles, positions, colors: colors, indices: indices);
  }
}
