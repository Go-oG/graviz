# graviz_op

[简体中文](README_zh.md) · **English** · [Graviz](../../README_en.md) · [Public API](lib/graviz_op.dart)

`graviz_op` provides three solvers that work independently of a chart. Use isotonic regression to keep labels in order. For a layout with a custom cost function, simulated annealing searches from one candidate and a genetic algorithm evolves a population.

## Installation

Add the packages used below to `pubspec.yaml` and run `flutter pub get`. See the [workspace guide](../../README_en.md#dependencies) for SDK requirements and local development.

```yaml
dependencies:
  graviz_op: ^0.0.1
```

Import `graviz_op.dart` to use the solvers directly. The core `graviz.dart` library also exports these types.

## Space labels without reordering them

Three labels are 12 pixels tall and have ideal centers at 20, 23 and 45. Pass the targets in display order and require a gap of 12 between consecutive centers while minimizing displacement.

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

The result is `[15.5, 27.5, 45.0]`. The first two labels move 4.5 pixels each and the third stays put. With a gap of 25, two gaps would require 50 pixels in a span of 48.

- `PavaSolver` minimizes weighted squared error in O(n) time and space. Output follows input order and is nondecreasing by default. Use `PavaOrder.nonincreasing` for descending positions.
- A larger finite, positive `weight` penalizes displacement more heavily. Equal bounds pin a point. Any point after the first can override `minGap` for the preceding interval with `minGapFromPrevious`.
- For infeasible constraints, `solve` throws `StateError` and `trySolve` returns `null`. Both throw `ArgumentError` for invalid inputs such as nonfinite targets or negative gaps.

## Compare search strategies

Suppose three markers can move only as a group. Minimize the sum of their distances from the line x = 24. Both searches use the same score. The optimum here is a shift of 4 with a cost of 24, which gives you a way to check the results.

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

| Solver | Search | Budget and stopping criteria |
| --- | --- | --- |
| `SASolver` | Start at `initial` and call `neighbor` each step. Lower temperatures make worse candidates less likely to be accepted | Up to `iterations` steps with `0 < finalTemperature <= initialTemperature`. Checks `targetScore` after the initial evaluation and each step |
| `GASolver<T>` | Fill the initial population with `createCandidate`. Use tournament selection, crossover, optional mutation and elitism | Up to `generations` generations. Checks the target after scoring the initial population and each complete generation. `populationSize` must be at least 2 and `eliteCount` smaller than the population |

Both minimize by default. Pass `goal: OptimizationGoal.maximize` to maximize. `OptimizationResult<T>` retains the best candidate and score evaluated. `iterations` counts completed steps or generations and `evaluations` includes initial scores. A stochastic search can miss the global optimum.

Treat callback inputs as read-only and copy lists before changing them. The same candidate must always yield the same score. `NaN` is invalid. To reproduce a run, fix `seed` and use only the random generator passed to each callback.

## Examples in the repository

- [Radial label placement](../graviz/lib/src/transform/label/radial.dart) checks feasibility with `trySolve`.
- [Sankey ordering](../graviz_graph/lib/src/layout/sankey/sorter/annealing_sorter.dart) swaps nodes in a column during annealing.
- [Genetic graph layout](../graviz_graph/lib/src/layout/random_genetic.dart) searches a population of node arrangements.

## License

[BSD-3-Clause](LICENSE)
