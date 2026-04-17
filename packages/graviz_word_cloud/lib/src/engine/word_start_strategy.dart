import 'dart:math' as math;

import 'model.dart';
import 'word.dart';

abstract interface class WordStartStrategy {
  WordPoint getStartingPoint(CanvasSize dimension, Word word);
}

class CenterWordStart implements WordStartStrategy {
  @override
  WordPoint getStartingPoint(CanvasSize dimension, Word word) {
    final x = (dimension.width ~/ 2) - (word.getCanvasSize().width ~/ 2);
    final y = (dimension.height ~/ 2) - (word.getCanvasSize().height ~/ 2);
    return WordPoint(x, y);
  }
}

class RandomWordStart implements WordStartStrategy {
  static final math.Random _random = math.Random();

  const RandomWordStart();

  @override
  WordPoint getStartingPoint(CanvasSize dimension, Word word) {
    final startX = _random.nextInt(
      ((dimension.width - word.getCanvasSize().width) > dimension.width)
          ? (dimension.width - word.getCanvasSize().width)
          : dimension.width,
    );
    final startY = _random.nextInt(
      ((dimension.height - word.getCanvasSize().height) > dimension.height)
          ? (dimension.height - word.getCanvasSize().height)
          : dimension.height,
    );
    return WordPoint(startX, startY);
  }
}
