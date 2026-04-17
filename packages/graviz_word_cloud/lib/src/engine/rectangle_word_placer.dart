import 'dart:ui';

import 'package:graviz/graviz.dart';

import 'word.dart';

abstract class WordPlacer {
  void reset();
  bool place(Word word);
}

class RTreeWordPlacer implements WordPlacer {
  final RTree<Rect> _placedWordRects = RTree((e) => e);

  @override
  void reset() {
    _placedWordRects.clear();
  }

  @override
  bool place(Word word) {
    final rect = Rect.fromLTWH(
      word.position.x.toDouble(),
      word.position.y.toDouble(),
      word.getCanvasSize().width.toDouble(),
      word.getCanvasSize().height.toDouble(),
    );
    if (_placedWordRects.hasCollides(rect)) {
      return false;
    }
    _placedWordRects.add(rect);
    return true;
  }
}

class LinearWordPlacer implements WordPlacer {
  final Set<Word> _placedWords = <Word>{};
  final Map<Word, Word> _lastHitCache = <Word, Word>{};

  @override
  void reset() {
    _placedWords.clear();
  }

  @override
  bool place(Word word) {
    if (_lastHitCache.containsKey(word)) {
      if (_lastHitCache[word]!.collide(word)) {
        return false;
      }
    }

    for (final placedWord in _placedWords) {
      if (placedWord.collide(word)) {
        _lastHitCache[word] = placedWord;
        return false;
      }
    }
    _placedWords.add(word);
    _lastHitCache.remove(word);
    return true;
  }
}
