class WordPoint {
  int x;
  int y;

  WordPoint(this.x, this.y);

  WordPoint.copy(WordPoint other) : x = other.x, y = other.y;
}

class CanvasSize {
  final int width;
  final int height;

  const CanvasSize(this.width, this.height);
}

/// 碰撞模式
enum CollisionMode {
  // 基于矩形快速碰撞
  rectangle,
  // 基于像素栅格精确碰撞
  pixelPerfect,
}

enum PolarBlendMode { even, blur }

class WeightedWord {
  final String word;
  final double weight;

  const WeightedWord(this.word, this.weight);
}

class WordLayoutItem {
  final int sourceIndex;
  final String word;
  final num weight;
  final double fontSize;
  final double angle;
  final int x;
  final int y;
  final int width;
  final int height;

  const WordLayoutItem({
    this.sourceIndex = -1,
    required this.word,
    required this.weight,
    required this.fontSize,
    required this.angle,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  int get right => width + x;

  int get bottom => y + height;
}

class WordCloudResult {
  final List<WordLayoutItem> success;
  final List<WordLayoutItem> failed;

  const WordCloudResult({required this.success, required this.failed});
}
