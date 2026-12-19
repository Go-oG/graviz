import 'dart:math' as math;

import 'model.dart';
import 'word_cloud.dart';
import 'word_frequency.dart';

class PolarWordCloud extends WordCloud {
  static final math.Random _random = math.Random();

  final PolarBlendMode polarBlendMode;

  PolarWordCloud(
    super.canvasSize, {
    this.polarBlendMode = PolarBlendMode.even,
    super.collisionMode,
  });

  void buildPolar(
    List<WordFrequency> wordFrequencies,
    List<WordFrequency> wordFrequencies2,
  ) {
    wordFrequencies.sort((a, b) => a.compareTo(b));
    wordFrequencies2.sort((a, b) => a.compareTo(b));

    final words = buildWords(wordFrequencies);
    final words2 = buildWords(wordFrequencies2);

    final poles = _getRandomPoles();
    final pole1 = poles[0];
    final pole2 = poles[1];

    background.mask(backgroundCollidable);
    final it1 = words.iterator;
    final it2 = words2.iterator;
    bool has1 = it1.moveNext();
    bool has2 = it2.moveNext();
    while (has1 || has2) {
      if (has1) {
        final start = _getStartPosition(pole1);
        place(it1.current, start);
        has1 = it1.moveNext();
      }
      if (has2) {
        final start = _getStartPosition(pole2);
        place(it2.current, start);
        has2 = it2.moveNext();
      }
    }
  }

  WordPoint _getStartPosition(WordPoint pole) {
    switch (polarBlendMode) {
      case PolarBlendMode.blur:
        final blurX = canvasSize.width ~/ 2;
        final blurY = canvasSize.height ~/ 2;
        return WordPoint(
          pole.x + -blurX + _random.nextInt(blurX * 2),
          pole.y + -blurY + _random.nextInt(blurY * 2),
        );
      case PolarBlendMode.even:
        return WordPoint.copy(pole);
    }
  }

  List<WordPoint> _getRandomPoles() {
    WordPoint? p1;
    WordPoint? p2;
    double maxDistance = 0.0;
    for (int i = 0; i < 100; i++) {
      final x1 = _random.nextInt(canvasSize.width);
      final y1 = _random.nextInt(canvasSize.height);
      final x2 = _random.nextInt(canvasSize.width);
      final y2 = _random.nextInt(canvasSize.height);
      final distance = math.sqrt(math.pow(x1 - x2, 2) + math.pow(y1 - y2, 2));
      if (distance > maxDistance) {
        maxDistance = distance;
        p1 = WordPoint(x1, y1);
        p2 = WordPoint(x2, y2);
      }
    }
    return <WordPoint>[
      p1 ?? WordPoint(0, 0),
      p2 ?? WordPoint(canvasSize.width - 1, canvasSize.height - 1),
    ];
  }
}
