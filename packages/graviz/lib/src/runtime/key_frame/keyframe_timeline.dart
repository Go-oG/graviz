/// 关键帧播放方向
enum KeyframeDirection { normal, reverse, alternate, reverseAlternate }

/// 相邻两个关键帧之间的一次过渡
class KeyframeStep {
  final int from;
  final int to;
  final int iteration;

  const KeyframeStep({required this.from, required this.to, required this.iteration});
}

/// 生成与 G2 TimingKeyframe 一致的帧播放顺序
class KeyframeTimeline {
  final int frameCount;
  final KeyframeDirection direction;

  /// 空值表示无限循环
  final int? iterationCount;

  const KeyframeTimeline({required this.frameCount, this.direction = KeyframeDirection.normal, this.iterationCount = 1})
    : assert(frameCount > 0),
      assert(iterationCount == null || iterationCount >= 0);

  int get initialFrame => _isReverse(0) ? frameCount - 1 : 0;

  /// 空值表示无限时间轴，普通循环包含末帧回到首帧的连接段
  int? get stepCount {
    if (frameCount < 2 || iterationCount == 0) {
      return 0;
    }
    final iterations = iterationCount;
    if (iterations == null) return null;
    return switch (direction) {
      KeyframeDirection.normal || KeyframeDirection.reverse => frameCount * iterations - 1,
      KeyframeDirection.alternate || KeyframeDirection.reverseAlternate => (frameCount - 1) * iterations,
    };
  }

  /// 根据全局段序号直接定位，循环次数不会增加查找成本或存储量
  KeyframeStep stepAt(int index) {
    final count = stepCount;
    if (index < 0 || count != null && index >= count) {
      throw RangeError.value(index, 'index', 'No keyframe step exists at this index');
    }
    if (direction == KeyframeDirection.normal || direction == KeyframeDirection.reverse) {
      final from = index % frameCount;
      final to = (index + 1) % frameCount;
      final reverse = direction == KeyframeDirection.reverse;
      return KeyframeStep(
        from: reverse ? frameCount - 1 - from : from,
        to: reverse ? frameCount - 1 - to : to,
        iteration: (index + 1) ~/ frameCount,
      );
    }
    final iteration = index ~/ (frameCount - 1);
    final offset = index % (frameCount - 1);
    final reverse = _isReverse(iteration);
    return KeyframeStep(
      from: reverse ? frameCount - 1 - offset : offset,
      to: reverse ? frameCount - 2 - offset : offset + 1,
      iteration: iteration,
    );
  }

  Iterable<KeyframeStep> steps() sync* {
    final count = stepCount;
    for (var index = 0; count == null || index < count; index++) {
      yield stepAt(index);
    }
  }

  bool _isReverse(int iteration) {
    return switch (direction) {
      KeyframeDirection.normal => false,
      KeyframeDirection.reverse => true,
      KeyframeDirection.alternate => iteration.isOdd,
      KeyframeDirection.reverseAlternate => iteration.isEven,
    };
  }
}
