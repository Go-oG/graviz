import 'dart:math' as math;
import 'dart:typed_data';

import 'dart:ui';

import 'package:flutter/painting.dart';

import 'bitmap.dart';
import 'collide.dart';
import 'image/collision_raster.dart';
import 'image/image_rotation.dart';
import 'model.dart';

class Word implements Collidable {
  final CollisionChecker collisionChecker;
  final String word;
  final double frequency;
  final double fontSize;
  final int sourceIndex;
  final WordPoint position = WordPoint(0, 0);
  final double theta;
  BitmapImage bufferedImage;
  late CollisionRaster collisionRaster;

  ///未旋转的字形位图缓存：TextPainter + Picture 光栅化是词云布局中最贵的部分，
  ///同一文本/字号/样式在多次布局间可复用
  static final Map<Object, BitmapImage> _glyphCache = {};
  static const int _maxGlyphCacheEntries = 128;

  Word(
    this.word,
    this.frequency,
    this.fontSize,
    this.collisionChecker,
    this.theta, [
    this.sourceIndex = -1,
  ]) : bufferedImage = _render(word, fontSize, theta) {
    collisionRaster = CollisionRaster.fromImage(bufferedImage);
  }

  Word._glyph(
    this.word,
    this.frequency,
    this.fontSize,
    this.collisionChecker,
    this.theta,
    this.sourceIndex,
    this.bufferedImage,
  ) {
    collisionRaster = CollisionRaster.fromImage(bufferedImage);
  }

  ///从字体排版结果生成像素遮罩，及时释放引擎图片及录制资源
  static Future<Word> renderGlyph(
    String text,
    double frequency,
    double size,
    CollisionChecker checker,
    double angle,
    int sourceIndex,
    TextStyle style, {
    int maxWidth = 100000,
    int maxHeight = 100000,
  }) async {
    final glyph = await _glyphBitmap(text, size, style, maxWidth, maxHeight);
    return Word._glyph(
      text,
      frequency,
      size,
      checker,
      angle,
      sourceIndex,
      ImageRotation.rotate(glyph, angle),
    );
  }

  static Future<BitmapImage> _glyphBitmap(
    String text,
    double size,
    TextStyle style,
    int maxWidth,
    int maxHeight,
  ) async {
    final key = (text, size, style, maxWidth, maxHeight);
    final cached = _glyphCache[key];
    if (cached != null) {
      return cached;
    }

    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(fontSize: size, color: const Color(0xFFFFFFFF)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = math.min(painter.width.ceil().clamp(1, 100000), maxWidth);
    final height = math.min(painter.height.ceil().clamp(1, 100000), maxHeight);
    final recorder = PictureRecorder();
    painter.paint(Canvas(recorder), Offset.zero);
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(width, height);
      try {
        final bytes = (await image.toByteData(
          format: ImageByteFormat.rawRgba,
        ))!;
        final bitmap = BitmapImage(width, height);
        bitmap.setAlphaMaskFromRgba(
          Uint8List.view(
            bytes.buffer,
            bytes.offsetInBytes,
            bytes.lengthInBytes,
          ),
        );
        if (_glyphCache.length >= _maxGlyphCacheEntries) {
          _glyphCache.remove(_glyphCache.keys.first);
        }
        _glyphCache[key] = bitmap;
        return bitmap;
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
      painter.dispose();
    }
  }

  static BitmapImage _render(String text, double fontHeight, double theta) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: fontHeight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = painter.width.ceil().clamp(1, 100000);
    final height = painter.height.ceil().clamp(1, 100000);
    painter.dispose();
    final rendered = BitmapImage(width, height, 0x00000000);
    rendered.fillRect(0, 0, width, height, Color(0xFF00FF00));
    return ImageRotation.rotate(rendered, theta);
  }

  void setBufferedImage(BitmapImage image) {
    bufferedImage = image;
    collisionRaster = CollisionRaster.fromImage(image);
  }

  @override
  bool collide(Collidable collidable) =>
      collisionChecker.collide(this, collidable);

  @override
  CanvasSize getCanvasSize() => collisionRaster.canvasSize;

  @override
  WordPoint getPosition() => position;

  @override
  CollisionRaster getCollisionRaster() => collisionRaster;
}
