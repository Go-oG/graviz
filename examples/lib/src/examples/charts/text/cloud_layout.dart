import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_word_cloud/graviz_word_cloud.dart';
// WordCloud 的遮罩和起点策略尚未从包入口导出。
// ignore: implementation_imports
import 'package:graviz_word_cloud/src/engine/background.dart';
// ignore: implementation_imports
import 'package:graviz_word_cloud/src/engine/image/collision_raster.dart';
// ignore: implementation_imports
import 'package:graviz_word_cloud/src/engine/model.dart' show WordPoint;
// ignore: implementation_imports
import 'package:graviz_word_cloud/src/engine/word.dart';
// ignore: implementation_imports
import 'package:graviz_word_cloud/src/engine/word_start_strategy.dart';
import 'package:material_ui/material_ui.dart' show CircularProgressIndicator;

import '../../../data/asset_data_provider.dart';
import 'shared.dart';

const _palette = [
  Color(0xFF0083FA),
  Color(0xFF00C9C8),
  Color(0xFF50C43D),
  Color(0xFFF88855),
  Color(0xFF7664FA),
  Color(0xFFBF7DF8),
  Color(0xFFFF7BF1),
  Color(0xFFA9BA2B),
  Color(0xFFC18F33),
  Color(0xFF0091B1),
];

Future<List<WeightedWord>> assetWords(String asset, {String field = 'text'}) async {
  final rows = await AssetDataProvider(asset: asset).onBuildDataTable();
  return [
    for (final row in rows)
      if (row[field] case final String word) WeightedWord(word, (row['value'] as num).toDouble()),
  ];
}

class WordCloudView extends StatelessWidget {
  final Size size;
  final Future<ChartOption> chart;

  const WordCloudView({super.key, required this.size, required this.chart});

  @override
  Widget build(BuildContext context) => FutureBuilder<ChartOption>(
    future: chart,
    builder: (_, snapshot) {
      if (snapshot.hasError) return const Center(child: Text('词云加载失败'));
      final option = snapshot.data;
      return option == null
          ? const Center(child: CircularProgressIndicator())
          : fittedTextChart(size, option);
    },
  );
}

Future<ChartOption> wordCloudChart(
  Size size,
  List<WeightedWord> words, {
  required FontScalar fontScalar,
  required List<int> angles,
  String fontFamily = textFont,
  FontWeight weight = FontWeight.w400,
  int inset = 12,
  int wordPadding = 2,
  String? maskAsset,
  Map<String, Offset> anchors = const {},
  Map<String, Color> colors = const {},
  List<int> initialAngles = const [],
}) async {
  final canvas = CanvasSize(size.width.round(), size.height.round());
  final cloud = _ExampleCloud(
    canvas,
    background: maskAsset == null
        ? RectangleBackground.withPosition(
            WordPoint(inset, inset),
            CanvasSize(canvas.width - inset * 2, canvas.height - inset * 2),
          )
        : await _imageBackground(maskAsset, canvas),
    fontScalar: fontScalar,
    angleGenerator: _SeededAngles(angles, initialAngles),
    wordStartStrategy: _SeededStarts(anchors),
    padding: wordPadding,
  );
  final textStyle = TextStyle(fontFamily: fontFamily, fontWeight: weight);
  final layout = await cloud.layoutAsync(words, textStyle: (_) => textStyle);
  final wordColors = <String, Color>{...colors};
  for (final word in words) {
    wordColors.putIfAbsent(word.word, () => _palette[wordColors.length % _palette.length]);
  }
  return textChart([
    positionedText(
      ConstDataProvider(layout.success),
      text: (item, _) => item.word,
      position: (item, _) => Offset(item.x + item.width / 2, item.y + item.height / 2),
      style: (item, _) => LabelStyle(
        rotate: Angle.radians(item.angle),
        textStyle: textStyle.copyWith(fontSize: item.fontSize, color: wordColors[item.word]),
      ),
    ),
  ]);
}

class _ExampleCloud extends WordCloud {
  final Background _background;

  @override
  Background get background => _background;

  _ExampleCloud(
    super.canvasSize, {
    required Background background,
    required super.fontScalar,
    required super.angleGenerator,
    required super.wordStartStrategy,
    required super.padding,
  }) : _background = background;
}

class _SeededAngles extends AngleGenerator {
  final List<int> angles;
  final List<int> initialAngles;
  final _random = math.Random(42);
  var _index = 0;

  _SeededAngles(this.angles, this.initialAngles);

  @override
  double randomNext() {
    final degrees = _index < initialAngles.length
        ? initialAngles[_index++]
        : angles[_random.nextInt(angles.length)];
    return degrees * math.pi / 180;
  }
}

class _SeededStarts implements WordStartStrategy {
  final Map<String, Offset> anchors;
  final _random = math.Random(42);
  final _usedAnchors = <String>{};

  _SeededStarts(this.anchors);

  @override
  WordPoint getStartingPoint(CanvasSize size, Word word) {
    final wordSize = word.getCanvasSize();
    final maxX = math.max(0, size.width - wordSize.width);
    final maxY = math.max(0, size.height - wordSize.height);
    final anchor = anchors[word.word];
    if (anchor != null && _usedAnchors.add(word.word)) {
      return WordPoint(
        (anchor.dx - wordSize.width / 2).round().clamp(0, maxX),
        (anchor.dy - wordSize.height / 2).round().clamp(0, maxY),
      );
    }
    return WordPoint(_random.nextInt(maxX + 1), _random.nextInt(maxY + 1));
  }
}

Future<Background> _imageBackground(String asset, CanvasSize size) async {
  final bytes = await rootBundle.load(asset);
  final codec = await ui.instantiateImageCodec(Uint8List.sublistView(bytes));
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
      final scale = math.min((size.width - 28) / image.width, size.height / image.height);
      final width = (image.width * scale).floor();
      final height = (image.height * scale).floor();
      final left = (size.width - width) ~/ 2;
      final top = (size.height - height) ~/ 2;
      final raster = CollisionRaster(size);
      for (var y = 0; y < height; y++) {
        final row = (y / scale).floor() * image.width;
        for (var x = 0; x < width; x++) {
          final offset = (row + (x / scale).floor()) * 4;
          final luminance =
              rgba.getUint8(offset) + rgba.getUint8(offset + 1) + rgba.getUint8(offset + 2);
          if (rgba.getUint8(offset + 3) > 128 && luminance < 384) {
            raster.setPixelIsNotTransparent(left + x, top + y);
          }
        }
      }
      return PixelBoundaryBackground.fromRaster(raster);
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
