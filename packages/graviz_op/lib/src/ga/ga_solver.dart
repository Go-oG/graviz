import 'dart:math' as math;

import '../optimization.dart';

/// 通过锦标赛选择、交叉、变异和可选的精英保留机制，
/// 优化标签顺序、图表配置等候选方案
class GASolver<T> {
  const GASolver({
    required this.createCandidate,
    required this.objective,
    required this.crossover,
    this.mutate,
    this.populationSize = 40,
    this.generations = 100,
    this.tournamentSize = 3,
    this.eliteCount = 1,
    this.mutationRate = 0.2,
  });

  /// 补齐初始种群时，用传入的随机数生成器创建候选
  final T Function(math.Random random) createCandidate;

  /// 评估候选。相同候选必须得到相同分数，且回调不得修改候选
  /// 可用无穷值惩罚不可行的候选，最小化时用正无穷，最大化时用负无穷
  final num Function(T candidate) objective;

  /// 将两个选出的亲本组合成子代
  /// 同一次交叉的两个亲本可以是同一候选
  final T Function(T first, T second, math.Random random) crossover;

  /// 按 [mutationRate] 对子代进行变异。省略时跳过变异
  final T Function(T child, math.Random random)? mutate;

  /// 每代的候选数量，至少为 2
  final int populationSize;

  /// 最大迭代代数
  /// 为 0 时只评估初始种群
  final int generations;

  /// 每次选择亲本时参与比较的候选数量，采用有放回抽样
  final int tournamentSize;

  /// 原样保留到下一代的最优候选数
  final int eliteCount;

  /// 对每个新子代个体调用变异算子的概率
  final double mutationRate;

  /// 迭代更新种群，并返回初始种群及后续各代已评估候选中最优的一个
  ///
  /// 通过 [initialPopulation] 传入已有候选，例如当前布局
  /// [createCandidate] 补齐初始种群
  /// 请将所有回调的输入视为只读，需要修改时返回新的候选，
  /// 以免已评估的候选及其分数失去对应关系
  ///
  /// 当回调只使用传入的随机数生成器时，固定 [seed] 可以复现搜索过程。
  /// 在初始种群及每一代全部评估完成后，检查是否达到 [targetScore]
  OptimizationResult<T> solve({
    Iterable<T> initialPopulation = const [],
    OptimizationGoal goal = OptimizationGoal.minimize,
    int? seed,
    num? targetScore,
  }) {
    _validateConfiguration();
    final target = validateTargetScore(targetScore);
    final startingCandidates = <T>[];
    for (final candidate in initialPopulation) {
      if (startingCandidates.length == populationSize) {
        throw ArgumentError('initialPopulation cannot exceed populationSize.');
      }
      startingCandidates.add(candidate);
    }

    final random = math.Random(seed);
    var evaluations = 0;
    late _ScoredCandidate<T> best;

    _ScoredCandidate<T> evaluate(T candidate) {
      final scored = _ScoredCandidate(
        candidate,
        evaluateCandidate(candidate, objective),
      );
      if (evaluations == 0 || goal.isBetter(scored.score, best.score)) {
        best = scored;
      }
      evaluations++;
      return scored;
    }

    var population = [
      for (final candidate in startingCandidates) evaluate(candidate),
    ];
    while (population.length < populationSize) {
      population.add(evaluate(createCandidate(random)));
    }

    final mutate = this.mutate;
    var completed = 0;
    while (completed < generations &&
        !reachesTarget(goal, best.score, target)) {
      if (eliteCount > 0) {
        population.sort((first, second) {
          if (first.score == second.score) return 0;
          return goal.isBetter(first.score, second.score) ? -1 : 1;
        });
      }
      final next = population.sublist(0, eliteCount);
      while (next.length < populationSize) {
        final first = _selectParent(population, goal, random);
        final second = _selectParent(population, goal, random);
        var child = crossover(first, second, random);
        if (mutate != null && random.nextDouble() < mutationRate) {
          child = mutate(child, random);
        }
        next.add(evaluate(child));
      }
      population = next;
      completed++;
    }

    return OptimizationResult(
      bestCandidate: best.candidate,
      bestScore: best.score,
      iterations: completed,
      evaluations: evaluations,
    );
  }

  T _selectParent(
    List<_ScoredCandidate<T>> population,
    OptimizationGoal goal,
    math.Random random,
  ) {
    var winner = population[random.nextInt(population.length)];
    for (var i = 1; i < tournamentSize; i++) {
      final entrant = population[random.nextInt(population.length)];
      if (goal.isBetter(entrant.score, winner.score)) winner = entrant;
    }
    return winner.candidate;
  }

  void _validateConfiguration() {
    if (populationSize < 2) {
      throw ArgumentError.value(
        populationSize,
        'populationSize',
        'must be at least two',
      );
    }
    if (generations < 0) {
      throw ArgumentError.value(
        generations,
        'generations',
        'must be nonnegative',
      );
    }
    if (tournamentSize < 1) {
      throw ArgumentError.value(
        tournamentSize,
        'tournamentSize',
        'must be positive',
      );
    }
    if (eliteCount < 0 || eliteCount >= populationSize) {
      throw ArgumentError.value(
        eliteCount,
        'eliteCount',
        'must be in [0, populationSize)',
      );
    }
    if (!mutationRate.isFinite || mutationRate < 0 || mutationRate > 1) {
      throw ArgumentError.value(
        mutationRate,
        'mutationRate',
        'must be in [0, 1]',
      );
    }
  }
}

class _ScoredCandidate<T> {
  const _ScoredCandidate(this.candidate, this.score);

  final T candidate;
  final double score;
}
