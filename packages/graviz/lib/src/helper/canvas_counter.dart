final class CanvasDrawSnapshot {
  final int callCount;
  final int drawCallCount;
  final int clipCount;
  final int transformCount;
  final int drawRawPointsCount;
  final int drawPointsCount;
  final int drawPathCount;
  final int drawAtlasCount;
  final int drawRawAtlasCount;
  final int drawPictureCount;
  final int drawCircleCount;
  final int drawRectCount;
  final int drawRRectCount;
  final int drawLineCount;
  final int drawParagraphCount;
  final int drawImageCount;
  final int drawShadowCount;
  final int paintDurationMicros;

  const CanvasDrawSnapshot({
    this.callCount = 0,
    this.drawCallCount = 0,
    this.clipCount = 0,
    this.transformCount = 0,
    this.drawRawPointsCount = 0,
    this.drawPointsCount = 0,
    this.drawPathCount = 0,
    this.drawAtlasCount = 0,
    this.drawRawAtlasCount = 0,
    this.drawPictureCount = 0,
    this.drawCircleCount = 0,
    this.drawRectCount = 0,
    this.drawRRectCount = 0,
    this.drawLineCount = 0,
    this.drawParagraphCount = 0,
    this.drawImageCount = 0,
    this.drawShadowCount = 0,
    this.paintDurationMicros = 0,
  });

  int get batchedCallCount =>
      drawRawPointsCount + drawPathCount + drawAtlasCount + drawRawAtlasCount + drawPictureCount;

  int get individualPrimitiveCount => drawCircleCount + drawRectCount + drawRRectCount + drawLineCount;

  double get paintDurationMs => paintDurationMicros / 1000.0;
}

final class CanvasCounter {
  int saveCount = 0;
  int saveLayerCount = 0;
  int restoreCount = 0;
  int restoreToCountCount = 0;
  int translateCount = 0;
  int scaleCount = 0;
  int rotateCount = 0;
  int skewCount = 0;
  int transformCount = 0;

  int clipRectCount = 0;
  int clipRRectCount = 0;
  int clipRSuperellipseCount = 0;
  int clipPathCount = 0;

  int drawColorCount = 0;
  int drawLineCount = 0;
  int drawPaintCount = 0;
  int drawRectCount = 0;
  int drawRRectCount = 0;
  int drawDRRectCount = 0;
  int drawRSuperellipseCount = 0;
  int drawOvalCount = 0;
  int drawCircleCount = 0;
  int drawArcCount = 0;
  int drawPathCount = 0;
  int drawImageCount = 0;
  int drawImageRectCount = 0;
  int drawImageNineCount = 0;
  int drawPictureCount = 0;
  int drawParagraphCount = 0;
  int drawPointsCount = 0;
  int drawRawPointsCount = 0;
  int drawVerticesCount = 0;
  int drawAtlasCount = 0;
  int drawRawAtlasCount = 0;
  int drawShadowCount = 0;

  void reset() {
    saveCount = 0;
    saveLayerCount = 0;
    restoreCount = 0;
    restoreToCountCount = 0;
    translateCount = 0;
    scaleCount = 0;
    rotateCount = 0;
    skewCount = 0;
    transformCount = 0;
    clipRectCount = 0;
    clipRRectCount = 0;
    clipRSuperellipseCount = 0;
    clipPathCount = 0;
    drawColorCount = 0;
    drawLineCount = 0;
    drawPaintCount = 0;
    drawRectCount = 0;
    drawRRectCount = 0;
    drawDRRectCount = 0;
    drawRSuperellipseCount = 0;
    drawOvalCount = 0;
    drawCircleCount = 0;
    drawArcCount = 0;
    drawPathCount = 0;
    drawImageCount = 0;
    drawImageRectCount = 0;
    drawImageNineCount = 0;
    drawPictureCount = 0;
    drawParagraphCount = 0;
    drawPointsCount = 0;
    drawRawPointsCount = 0;
    drawVerticesCount = 0;
    drawAtlasCount = 0;
    drawRawAtlasCount = 0;
    drawShadowCount = 0;
  }

  int get callCount {
    int c = 0;
    c += saveCount;
    c += saveLayerCount;
    c += restoreCount;
    c += restoreToCountCount;
    c += translateCount;
    c += scaleCount;
    c += rotateCount;
    c += skewCount;
    c += transformCount;
    c += clipRectCount;
    c += clipRRectCount;
    c += clipRSuperellipseCount;
    c += clipPathCount;
    c += drawColorCount;
    c += drawLineCount;
    c += drawPaintCount;
    c += drawRectCount;
    c += drawRRectCount;
    c += drawDRRectCount;
    c += drawRSuperellipseCount;
    c += drawOvalCount;
    c += drawCircleCount;
    c += drawArcCount;
    c += drawPathCount;
    c += drawImageCount;
    c += drawImageRectCount;
    c += drawImageNineCount;
    c += drawPictureCount;
    c += drawParagraphCount;
    c += drawPointsCount;
    c += drawRawPointsCount;
    c += drawVerticesCount;
    c += drawAtlasCount;
    c += drawRawAtlasCount;
    c += drawShadowCount;
    return c;
  }

  int get drawCallCount {
    int c = 0;
    c += drawColorCount;
    c += drawLineCount;
    c += drawPaintCount;
    c += drawRectCount;
    c += drawRRectCount;
    c += drawDRRectCount;
    c += drawRSuperellipseCount;
    c += drawOvalCount;
    c += drawCircleCount;
    c += drawArcCount;
    c += drawPathCount;
    c += drawImageCount;
    c += drawImageRectCount;
    c += drawImageNineCount;
    c += drawPictureCount;
    c += drawParagraphCount;
    c += drawPointsCount;
    c += drawRawPointsCount;
    c += drawVerticesCount;
    c += drawAtlasCount;
    c += drawRawAtlasCount;
    c += drawShadowCount;
    return c;
  }

  int get clipCount {
    int c = 0;
    c += clipRectCount;
    c += clipRRectCount;
    c += clipRSuperellipseCount;
    c += clipPathCount;
    return c;
  }

  int getTransCount() {
    int c = 0;
    c += saveCount;
    c += saveLayerCount;
    c += restoreCount;
    c += restoreToCountCount;
    c += translateCount;
    c += scaleCount;
    c += rotateCount;
    c += skewCount;
    c += transformCount;
    return c;
  }

  CanvasDrawSnapshot snapshot({int paintDurationMicros = 0}) {
    return CanvasDrawSnapshot(
      callCount: callCount,
      drawCallCount: drawCallCount,
      clipCount: clipCount,
      transformCount: getTransCount(),
      drawRawPointsCount: drawRawPointsCount,
      drawPointsCount: drawPointsCount,
      drawPathCount: drawPathCount,
      drawAtlasCount: drawAtlasCount,
      drawRawAtlasCount: drawRawAtlasCount,
      drawPictureCount: drawPictureCount,
      drawCircleCount: drawCircleCount,
      drawRectCount: drawRectCount,
      drawRRectCount: drawRRectCount,
      drawLineCount: drawLineCount,
      drawParagraphCount: drawParagraphCount,
      drawImageCount: drawImageCount,
      drawShadowCount: drawShadowCount,
      paintDurationMicros: paintDurationMicros,
    );
  }

  @override
  String toString() => toFullString();

  String toFullString() {
    StringBuffer buffer = StringBuffer(
      "all: $callCount drawAll: $drawCallCount  clipAll: $clipCount  transAll: ${getTransCount()}\n",
    );

    buffer.write(
      "save:$saveCount saveLayer:$saveLayerCount restore:$restoreCount restoreToCount:$restoreToCountCount\n\n",
    );

    buffer.write(
      "translate:$translateCount scale:$scaleCount rotate:$rotateCount skew:$skewCount transform:$transformCount\n",
    );

    buffer.write(
      "clipRect:$clipRectCount clipRRect:$clipRRectCount clipRSuperellipse:$clipRSuperellipseCount clipPath:$clipPathCount\n\n",
    );
    buffer.write(" drawPicture: $drawPictureCount\n");
    buffer.write(
      "drawCircle: $drawCircleCount drawRect: $drawRectCount drawRRect: $drawRRectCount drawDRRect: $drawDRRectCount\n",
    );
    buffer.write("drawLine: $drawLineCount drawColor: $drawColorCount  drawPaint: $drawPaintCount \n");
    buffer.write("drawArc: $drawArcCount  drawOval: $drawOvalCount\n");
    buffer.write("drawPath: $drawPathCount drawRSuperellipse: $drawRSuperellipseCount\n");
    buffer.write(
      "drawImage: $drawImageCount  drawImageRect: $drawImageRectCount  drawImageNine: $drawImageNineCount\n",
    );
    buffer.write("drawPoints: $drawPointsCount  drawRawPoints: $drawRawPointsCount \n");
    buffer.write("drawVertices: $drawVerticesCount drawAtlas: $drawAtlasCount  drawRawAtlas: $drawRawAtlasCount\n");
    buffer.write("drawShadow :$drawShadowCount drawParagraph: $drawParagraphCount\n");
    return buffer.toString();
  }

  void save() => saveCount += 1;

  void saveLayer() => saveLayerCount += 1;

  void restore() => restoreCount += 1;

  void restoreToCount() => restoreToCountCount += 1;

  void translate() => translateCount += 1;

  void scale() => scaleCount += 1;

  void rotate() => rotateCount += 1;

  void skew() => skewCount += 1;

  void transform() => transformCount += 1;

  void clipRect() => clipRectCount += 1;

  void clipRRect() => clipRRectCount += 1;

  void clipRSuperellipse() => clipRSuperellipseCount += 1;

  void clipPath() => clipPathCount += 1;

  void drawColor() => drawColorCount += 1;

  void drawLine() => drawLineCount += 1;

  void drawPaint() => drawPaintCount += 1;

  void drawRect() => drawRectCount += 1;

  void drawRRect() => drawRRectCount += 1;

  void drawDRRect() => drawDRRectCount += 1;

  void drawRSuperellipse() => drawRSuperellipseCount += 1;

  void drawOval() => drawOvalCount += 1;

  void drawCircle() => drawCircleCount += 1;

  void drawArc() => drawArcCount += 1;

  void drawArc2() => drawArc();

  void drawPath() => drawPathCount += 1;

  void drawImage() => drawImageCount += 1;

  void drawImageRect() => drawImageRectCount += 1;

  void drawImageNine() => drawImageNineCount += 1;

  void drawPicture() => drawPictureCount += 1;

  void drawParagraph() => drawParagraphCount += 1;

  void drawPoints() => drawPointsCount += 1;

  void drawRawPoints() => drawRawPointsCount += 1;

  void drawVertices() => drawVerticesCount += 1;

  void drawAtlas() => drawAtlasCount += 1;

  void drawRawAtlas() => drawRawAtlasCount += 1;

  void drawShadow() => drawShadowCount += 1;
}
