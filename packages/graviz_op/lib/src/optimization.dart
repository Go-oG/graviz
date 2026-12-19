/// 目标分数的优化方向
enum OptimizationGoal {
  minimize,
  maximize;

  /// [score] 是否严格优于 [reference]
  bool isBetter(double score, double reference) =>
      this == minimize ? score < reference : score > reference;
}

/// 随机求解器一次运行中评估得到的最佳结果
class OptimizationResult<T> {
  const OptimizationResult({
    required this.bestCandidate,
    required this.bestScore,
    required this.iterations,
    required this.evaluations,
  });

  /// 最佳候选本身，遵循回调返回值的所有权约定。
  final T bestCandidate;

  final double bestScore;

  /// 已完成的退火步数或遗传迭代代数。
  final int iterations;

  /// 目标函数的调用次数，包含对初始候选的评估。
  final int evaluations;
}

double evaluateCandidate<T>(T candidate, num Function(T) objective) {
  final score = objective(candidate).toDouble();
  if (score.isNaN) {
    throw ArgumentError.value(score, 'objective', 'must not return NaN');
  }
  return score;
}

double? validateTargetScore(num? targetScore) {
  final score = targetScore?.toDouble();
  if (score?.isNaN ?? false) {
    throw ArgumentError.value(targetScore, 'targetScore', 'must not be NaN');
  }
  return score;
}

bool reachesTarget(OptimizationGoal goal, double score, double? target) =>
    target != null && (score == target || goal.isBetter(score, target));
