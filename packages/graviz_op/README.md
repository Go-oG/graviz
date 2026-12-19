# graviz_op

**简体中文** · [English](README_en.md) · [Graviz](../../README.md) · [公开 API](lib/graviz_op.dart)

`graviz_op` 提供三个可独立使用的求解器。标签必须保持顺序时用保序回归。需要在多种布局中寻找较低代价的方案时，可以从一个候选出发做模拟退火，或通过遗传算法同时改进一组候选。

## 安装

将下列依赖合并到应用的 `pubspec.yaml`，再运行 `flutter pub get`。SDK 要求和本地开发步骤见[工作区说明](../../README.md#依赖配置)。

```yaml
dependencies:
  graviz_op: ^0.0.1
```

只使用求解器时，直接导入 `graviz_op.dart`。核心包的 `graviz.dart` 也导出了这些类型。

## 让标签保持间距

三个标签的理想中心为 20、23、45，高度均为 12。按显示顺序传入目标值，让相邻中心至少相距 12，同时尽量少移动标签。

```dart
import 'package:graviz_op/graviz_op.dart';

void main() {
  const points = [
    PavaPoint(target: 20, lowerBound: 6, upperBound: 54),
    PavaPoint(target: 23, lowerBound: 6, upperBound: 54),
    PavaPoint(target: 45, lowerBound: 6, upperBound: 54),
  ];
  const solver = PavaSolver();
  final centers = solver.solve(points, minGap: 12);
  print(centers);
  assert(solver.trySolve(points, minGap: 25) == null);
}
```

输出为 `[15.5, 27.5, 45.0]`。前两个标签各移动 4.5，第三个留在原位。若间距改为 25，两个间隔至少需要 50，而可用范围只有 48。

- `PavaSolver` 以 O(n) 时间和空间最小化加权平方误差。默认按输入顺序非递减，反向排列用 `PavaOrder.nonincreasing`。结果和输入逐项对应。
- `weight` 必须为有限正数，越大越不容易偏离目标。上下界相同可固定一个点。除首项外，`minGapFromPrevious` 可覆盖该间隔的 `minGap`。
- 约束无解时，`solve` 抛出 `StateError`，`trySolve` 返回 `null`。两者都会拒绝非有限目标、负间距等无效参数并抛出 `ArgumentError`。

## 比较两种搜索方法

假设三个标记只能一起水平移动，希望它们到参考线 x = 24 的距离之和最小。两种方法使用同一评分函数。此例的最优偏移为 4，总代价为 24，可用来核对搜索结果。

```dart
import 'package:graviz_op/graviz_op.dart';

void main() {
  const targets = [32, 8, 20];
  int cost(int shift) => targets.fold<int>(
    0, (sum, x) => sum + (x + shift - 24).abs(),
  );

  final annealed = const SASolver(iterations: 200).solve<int>(
    initial: 0,
    objective: cost,
    neighbor: (x, random, temperature) => x + (random.nextBool() ? 1 : -1),
    seed: 42,
  );

  final evolved = GASolver<int>(
    createCandidate: (random) => random.nextInt(33) - 16,
    objective: cost,
    crossover: (a, b, random) => (a + b) ~/ 2,
    mutate: (x, random) => x + (random.nextBool() ? 1 : -1),
    generations: 20,
  ).solve(initialPopulation: [0], seed: 42);

  for (final result in [annealed, evolved]) {
    print([result.bestCandidate, result.bestScore, result.evaluations]);
  }
}
```

| 求解器 | 搜索方式 | 预算与停止条件 |
| --- | --- | --- |
| `SASolver` | 从 `initial` 出发，每步由 `neighbor` 生成新候选。温度越低，越难接受较差结果 | 最多 `iterations` 步。温度满足 `0 < finalTemperature <= initialTemperature`。初始评分后和每步结束时检查 `targetScore` |
| `GASolver<T>` | 用 `createCandidate` 补齐初始种群，通过锦标赛选择亲本、交叉、可选变异和精英保留产生下一代 | 最多 `generations` 代。初始种群和每代全部评估后检查目标。`populationSize` 至少为 2，`eliteCount` 小于种群大小 |

两者默认最小化，最大化时传入 `goal: OptimizationGoal.maximize`。`OptimizationResult<T>` 保留评估过的最佳候选与分数，`iterations` 统计完成的步数或代数，`evaluations` 包含初始评分。随机搜索不保证找到全局最优解。

回调应将输入视为只读，修改列表时返回副本。相同候选应有相同分数，不能返回 `NaN`。固定 `seed` 并只使用回调传入的随机数生成器可复现搜索过程。

## 仓库中的用法

- [放射状标签避让](../graviz/lib/src/transform/label/radial.dart)用 `trySolve` 检查可行位置。
- [桑基图节点排序](../graviz_graph/lib/src/layout/sankey/sorter/annealing_sorter.dart)用退火交换同层节点。
- [遗传布局](../graviz_graph/lib/src/layout/random_genetic.dart)用种群搜索节点位置。

## 许可证

[BSD-3-Clause](LICENSE)
