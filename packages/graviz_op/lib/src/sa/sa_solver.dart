import 'dart:math' as math;

import '../optimization.dart';

/// 从 [initialTemperature] 按等比降温到 [finalTemperature]，
/// 搜索更优的位置、排列或其他候选状态
class SASolver {
  const SASolver({
    this.iterations = 1000,
    this.initialTemperature = 1,
    this.finalTemperature = 0.001,
  });

  /// 最多评估的邻域候选数。为 0 时只评估初始候选
  final int iterations;

  /// 第一步的温度，应根据目标分数的量级设置
  final double initialTemperature;

  /// 迭代步数至少为两步时，最后一步的温度
  final double finalTemperature;

  /// 从 [initial] 开始搜索，返回所有已评估候选中最优的一个
  ///
  /// [neighbor] 接收当前候选、本次运行的随机数生成器和当前温度。
  /// 请将输入视为只读，需要修改时返回新的候选。[objective] 对相同输入
  /// 必须给出相同分数，并且不得修改输入。可用无穷值惩罚不可行的候选，
  /// 最小化时用正无穷，最大化时用负无穷
  ///
  /// 当回调只使用传入的随机数生成器时，固定 [seed] 可以复现搜索过程
  /// 最佳分数等于 [targetScore]，或按 [goal] 判断优于该值时，搜索停止
  OptimizationResult<T> solve<T>({
    required T initial,
    required num Function(T candidate) objective,
    required T Function(T current, math.Random random, double temperature)
    neighbor,
    OptimizationGoal goal = OptimizationGoal.minimize,
    int? seed,
    num? targetScore,
  }) {
    if (iterations < 0) {
      throw ArgumentError.value(
        iterations,
        'iterations',
        'must be nonnegative',
      );
    }
    if (!initialTemperature.isFinite || initialTemperature <= 0) {
      throw ArgumentError.value(
        initialTemperature,
        'initialTemperature',
        'must be finite and positive',
      );
    }
    if (!finalTemperature.isFinite ||
        finalTemperature <= 0 ||
        finalTemperature > initialTemperature) {
      throw ArgumentError.value(
        finalTemperature,
        'finalTemperature',
        'must be finite, positive, and at most initialTemperature',
      );
    }

    final target = validateTargetScore(targetScore);
    final random = math.Random(seed);
    final logStart = math.log(initialTemperature);
    final logRange = math.log(finalTemperature) - logStart;
    var current = initial;
    var currentScore = evaluateCandidate(current, objective);
    var best = current;
    var bestScore = currentScore;
    var completed = 0;

    while (completed < iterations && !reachesTarget(goal, bestScore, target)) {
      final temperature = switch (completed) {
        0 => initialTemperature,
        _ when completed == iterations - 1 => finalTemperature,
        _ =>
          math
              .exp(logStart + logRange * (completed / (iterations - 1)))
              .clamp(finalTemperature, initialTemperature),
      };
      final candidate = neighbor(current, random, temperature);
      final score = evaluateCandidate(candidate, objective);
      if (goal.isBetter(score, bestScore)) {
        best = candidate;
        bestScore = score;
      }
      if (score == currentScore ||
          goal.isBetter(score, currentScore) ||
          random.nextDouble() < _acceptance(score, currentScore, temperature)) {
        current = candidate;
        currentScore = score;
      }
      completed++;
    }

    return OptimizationResult(
      bestCandidate: best,
      bestScore: bestScore,
      iterations: completed,
      evaluations: completed + 1,
    );
  }
}

double _acceptance(double score, double currentScore, double temperature) {
  final difference = (score - currentScore).abs();
  // 两个有限分数相减溢出时，先分别除以温度再计算差值。
  final loss = difference.isInfinite && score.isFinite && currentScore.isFinite
      ? (score / temperature - currentScore / temperature).abs()
      : difference / temperature;
  return math.exp(-loss);
}
