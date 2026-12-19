import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'background.dart';
import 'bitmap.dart';
import 'collide.dart';
import 'font_scalar.dart';
import 'image/angle_generator.dart';
import 'image/collision_raster.dart';
import 'model.dart';
import 'padder.dart';
import 'rectangle_word_placer.dart';
import 'word.dart';
import 'word_frequency.dart';
import 'word_start_strategy.dart';

/// 词云布局核心类
/// 1. 将输入的词频列表转换为可放置的 [Word]
/// 2. 依次计算每个词的位置
/// 3. 通过碰撞检测确保词之间及词与背景边界不重叠；
/// 4. 输出已放置词 [successWords] 和未放置词 [failWords]
class WordCloud {
  final CanvasSize canvasSize;
  final CollisionMode collisionMode;

  /// 词频 -> 字号映射器
  final FontScalar fontScalar;

  /// 角度生成器，决定每个词的旋转角度
  final AngleGenerator angleGenerator;

  /// 词间碰撞放置器（用于记录已放置词并做快速冲突判断）
  final WordPlacer wordPlacer;

  /// 起始点策略，决定每个词从哪里开始向外搜索可放置位置
  final WordStartStrategy wordStartStrategy;

  /// 当前碰撞模式对应的碰撞检测器
  final CollisionChecker collisionChecker;

  /// 根据碰撞模式选择的 padding 策略
  final Padder padder;

  /// 背景遮罩定义可放置区域（例如矩形、圆形、图片轮廓）
  final Background background;

  /// 词的额外安全间距
  final int padding;

  WordCloud(
    this.canvasSize, {
    this.collisionMode = CollisionMode.pixelPerfect,
    this.fontScalar = const LinearFontScalar(10, 40),
    AngleGenerator? angleGenerator,
    this.wordStartStrategy = const RandomWordStart(),
    this.padding = 0,
  }) : collisionChecker = _deriveCollisionChecker(collisionMode),
       angleGenerator = angleGenerator ?? AngleGenerator(),
       wordPlacer = RTreeWordPlacer(),
       padder = _derivePadder(collisionMode),
       background = RectangleBackground(canvasSize);

  /// 包含“已占用像素”的可碰撞对象（背景 + 已放置词都会写入这里）
  @protected
  late RectPixelCollidable backgroundCollidable;

  /// 布局过程中的全局占用栅格
  @protected
  late CollisionRaster collisionRaster;

  /// 当前布局的位图缓冲区（当前模块主要用于尺寸/碰撞）
  late BitmapImage bufferedImage = BitmapImage(
    canvasSize.width,
    canvasSize.height,
    0x00000000,
  );

  /// 放置失败的词（通常因为空间不足或碰撞无法避开）
  final Set<Word> failWords = <Word>{};

  /// 放置成功的词
  final List<Word> successWords = <Word>[];

  /// 背景颜色配置（保留字段，纯布局场景可忽略）
  Color? backgroundColor = const Color(0xFF000000);

  ///同步布局使用文字测量矩形，需要实际字形遮罩时使用 layoutAsync
  WordCloudResult layout(List<WeightedWord> input) {
    if (input.isEmpty) {
      return const WordCloudResult(
        success: <WordLayoutItem>[],
        failed: <WordLayoutItem>[],
      );
    }
    final prepared = _prepareWordFrequencies(input);
    if (prepared.isEmpty) {
      return const WordCloudResult(success: [], failed: []);
    }

    layoutWith(prepared);

    final placed = successWords.map((w) => _toLayoutItem(w)).toList();
    final skipped = failWords.map((w) => _toLayoutItem(w)).toList();
    return WordCloudResult(success: placed, failed: skipped);
  }

  ///使用实际字形遮罩布局，样式回调按原始输入索引调用
  Future<WordCloudResult> layoutAsync(
    List<WeightedWord> input, {
    TextStyle Function(int index)? textStyle,
  }) async {
    final frequencies = _prepareWordFrequencies(input)
      ..sort((a, b) => a.compareTo(b));
    _resetLayout();
    if (frequencies.isEmpty) {
      return const WordCloudResult(
        success: <WordLayoutItem>[],
        failed: <WordLayoutItem>[],
      );
    }
    final maxFrequency = _maxFrequency(frequencies);
    for (final frequency in frequencies) {
      final size = fontScalar.scale(frequency.frequency, maxFrequency);
      final Word word;
      try {
        word = await Word.renderGlyph(
          frequency.word,
          frequency.frequency,
          size,
          collisionChecker,
          angleGenerator.randomNext(),
          frequency.sourceIndex,
          textStyle?.call(frequency.sourceIndex) ?? TextStyle(),
          maxWidth: canvasSize.width,
          maxHeight: canvasSize.height,
        );
      } catch (e) {
        debugPrint('WordCloud glyph render failed for "${frequency.word}": $e');
        continue;
      }
      if (padding > 0) padder.pad(word, padding);
      final point = wordStartStrategy.getStartingPoint(canvasSize, word);
      if (!place(word, point)) failWords.add(word);
    }
    return WordCloudResult(
      success: successWords.map(_toLayoutItem).toList(),
      failed: failWords.map(_toLayoutItem).toList(),
    );
  }

  /// 纯布局入口：兼容直接输入 [WordFrequency]。
  WordCloudResult layoutFrequencies(List<WordFrequency> input) {
    final words = input
        .map((e) => WeightedWord(e.word, e.frequency))
        .toList(growable: false);
    return layout(words);
  }

  void layoutWith(List<WordFrequency> wordFrequencies) {
    wordFrequencies.sort((a, b) => a.compareTo(b));
    _resetLayout();
    for (final word in buildWords(wordFrequencies)) {
      final point = wordStartStrategy.getStartingPoint(canvasSize, word);
      final placed = place(word, point);
      if (!placed) failWords.add(word);
    }
  }

  void _resetLayout() {
    _resetBuffers();
    wordPlacer.reset();
    failWords.clear();
    successWords.clear();
    background.mask(backgroundCollidable);
  }

  static WordLayoutItem _toLayoutItem(Word word) {
    final d = word.getCanvasSize();
    return WordLayoutItem(
      sourceIndex: word.sourceIndex,
      word: word.word,
      weight: word.frequency,
      fontSize: word.fontSize,
      angle: word.theta,
      x: word.position.x,
      y: word.position.y,
      width: d.width,
      height: d.height,
    );
  }

  static List<WordFrequency> _prepareWordFrequencies(List<WeightedWord> input) {
    final valid = <WordFrequency>[];
    for (int i = 0; i < input.length; i++) {
      final item = input[i];
      if (item.weight <= 0 || !item.weight.isFinite || item.word.isEmpty) {
        continue;
      }
      valid.add(
        WordFrequency(item.word, item.weight.toDouble(), sourceIndex: i),
      );
    }

    return valid;
  }

  /// 计算从 [start] 出发覆盖画布边界所需的最大搜索半径
  static int computeRadius(CanvasSize dimension, WordPoint start) {
    final maxDistanceX = math.max(start.x, dimension.width - start.x) + 1;
    final maxDistanceY = math.max(start.y, dimension.height - start.y) + 1;
    return math
        .sqrt((maxDistanceX * maxDistanceX) + (maxDistanceY * maxDistanceY))
        .ceil();
  }

  /// 放置单个词
  /// 以 [start] 为中心，按半径逐层扩散搜索可用坐标，找到后写入碰撞栅格

  @protected
  bool place(Word word, WordPoint start) {
    final maxRadius = computeRadius(canvasSize, start);
    final position = word.position;
    for (int r = 0; r < maxRadius; r += 2) {
      final minX = math.max(-start.x, -r);
      final maxX = math.min(r, canvasSize.width - start.x - 1);
      for (int x = minX; x <= maxX; x++) {
        position.x = start.x + x;
        final offset = math.sqrt((r * r - x * x).toDouble()).floor();
        position.y = start.y + offset;
        if (position.y >= 0 &&
            position.y < canvasSize.height &&
            _canPlace(word)) {
          collisionRaster.mask(word.getCollisionRaster(), position);
          successWords.add(word);
          return true;
        }
        position.y = start.y - offset;
        if (offset != 0 &&
            position.y >= 0 &&
            position.y < canvasSize.height &&
            _canPlace(word)) {
          collisionRaster.mask(word.getCollisionRaster(), position);
          successWords.add(word);
          return true;
        }
      }
    }
    return false;
  }

  bool _canPlace(Word word) {
    final p = word.position;
    final d = word.getCanvasSize();
    if (p.y < 0 || p.y + d.height > canvasSize.height) return false;
    if (p.x < 0 || p.x + d.width > canvasSize.width) return false;

    switch (collisionMode) {
      case CollisionMode.rectangle:
        return !backgroundCollidable.collide(word) && wordPlacer.place(word);
      case CollisionMode.pixelPerfect:
        return !backgroundCollidable.collide(word);
    }
  }

  @protected
  List<Word> buildWords(List<WordFrequency> wordFrequencies) {
    final maxFrequency = _maxFrequency(wordFrequencies);
    final words = <Word>[];
    for (final wordFrequency in wordFrequencies) {
      if (wordFrequency.word.isNotEmpty) {
        words.add(_buildWord(wordFrequency, maxFrequency));
      }
    }
    return words;
  }

  Word _buildWord(WordFrequency wordFrequency, double maxFrequency) {
    final frequency = wordFrequency.frequency;
    final fontHeight = fontScalar.scale(frequency, maxFrequency);
    final theta = angleGenerator.randomNext();
    final word = Word(
      wordFrequency.word,
      frequency,
      fontHeight,
      collisionChecker,
      theta,
      wordFrequency.sourceIndex,
    );
    if (padding > 0) {
      padder.pad(word, padding);
    }
    return word;
  }

  void _resetBuffers() {
    collisionRaster = CollisionRaster(canvasSize);
    backgroundCollidable = RectPixelCollidable(
      collisionRaster,
      WordPoint(0, 0),
    );
  }

  static double _maxFrequency(List<WordFrequency> wordFrequencies) {
    if (wordFrequencies.isEmpty) return 1;
    return wordFrequencies.first.frequency;
  }

  static Padder _derivePadder(CollisionMode collisionMode) {
    switch (collisionMode) {
      case CollisionMode.pixelPerfect:
        return PixelPadder();
      case CollisionMode.rectangle:
        return RectPadder();
    }
  }

  static CollisionChecker _deriveCollisionChecker(CollisionMode collisionMode) {
    switch (collisionMode) {
      case CollisionMode.pixelPerfect:
        return PixelCollisionChecker();
      case CollisionMode.rectangle:
        return RectCollisionChecker();
    }
  }
}
