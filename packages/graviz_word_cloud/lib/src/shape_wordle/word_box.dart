import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../engine/model.dart';

/// 字号、角度及样式只为每个原始输入选一次，重试时只改变统一缩放系数
final class WordSpec {
  final WeightedWord source;
  final int index;
  final double baseSize;
  final double angle;
  final TextStyle style;

  WordSpec(this.source, this.index, this.baseSize, this.angle, this.style);

  TextPainter _painter(double size) => TextPainter(
    text: TextSpan(
      text: source.word,
      style: style.copyWith(fontSize: size),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  WordBox measure(double scale) {
    final size = baseSize * scale;
    final painter = _painter(size);
    try {
      final cos = math.cos(angle).abs(), sin = math.sin(angle).abs();
      // 消除直角旋转的浮点误差，不截断超出画布的单词。
      final width = (painter.width * cos + painter.height * sin - 1e-7).ceil();
      final height = (painter.height * cos + painter.width * sin - 1e-7).ceil();
      return WordBox(this, size, width, height);
    } finally {
      painter.dispose();
    }
  }
}

typedef InkRun = ({int x, int y, int length});

final class WordBox {
  final WordSpec spec;
  final double fontSize;
  final int width;
  final int height;

  WordBox(this.spec, this.fontSize, this.width, this.height);

  WordLayoutItem item({int x = 0, int y = 0}) => WordLayoutItem(
    sourceIndex: spec.index,
    word: spec.source.word,
    weight: spec.source.weight,
    fontSize: fontSize,
    angle: spec.angle,
    x: x,
    y: y,
    width: width,
    height: height,
  );

  /// 直接旋转文字再光栅化，和按布局框中心绘制时使用相同的坐标。
  Future<List<InkRun>> glyph() async {
    final painter = spec._painter(fontSize);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..translate(width / 2, height / 2)
      ..rotate(spec.angle);
    try {
      painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    } finally {
      painter.dispose();
    }
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(width, height);
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (data == null) return [];
        final runs = <InkRun>[];
        for (var y = 0; y < height; y++) {
          final row = y * width;
          var start = -1;
          for (var x = 0; x <= width; x++) {
            if (x < width && data.getUint8((row + x) * 4 + 3) != 0) {
              if (start < 0) start = x;
            } else if (start >= 0) {
              runs.add((x: start, y: y, length: x - start));
              start = -1;
            }
          }
        }
        return runs;
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }
}
