import 'dart:math' as math;

import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart' hide Stack;

import '../../source_code.g.dart';
import '../shared/algorithm_chart.dart';
import '../shared/algorithm_scene.dart';

const _k = 4;
const _pointsPerCluster = 22;
const _clusterCenters = [
  Offset(0.24, 0.30),
  Offset(0.72, 0.26),
  Offset(0.33, 0.76),
  Offset(0.74, 0.72),
];
const _clusterColors = [
  Color(0xff60a5fa),
  Color(0xfff472b6),
  Color(0xff34d399),
  Color(0xfffbbf24),
];
const _clusterStrongColors = [
  Color(0xff2563eb),
  Color(0xffdb2777),
  Color(0xff059669),
  Color(0xffd97706),
];

final _sampledPoints = _generatePoints();
final _steps = _buildKMeansSteps();

final kMeansExample = ExampleItem.of(
  'K-Means 聚类',
  'assets/previews/algorithms/structure/kmeans.png',
  sourceCode: exampleSources['algorithms/structure/kmeans.dart']!,
  builder: (_) => AlgorithmScene(
    stepCount: _steps.length,
    stepDuration: const Duration(milliseconds: 900),
    accentColor: AlgoColors.teal,
    stepBuilder: (context, step) => _KMeansView(step: _steps[step]),
  ),
);

class KMeansStep {
  final List<Offset> points;
  final List<int> assignment;
  final List<Offset> centroids;
  final int iteration;
  final double inertia;
  final bool updating;
  final String note;

  KMeansStep({
    required List<Offset> points,
    required List<int> assignment,
    required List<Offset> centroids,
    required this.iteration,
    required this.inertia,
    required this.updating,
    required this.note,
  }) : points = List.unmodifiable(points),
       assignment = List.unmodifiable(assignment),
       centroids = List.unmodifiable(centroids);
}

class _KMeansView extends StatelessWidget {
  final KMeansStep step;

  const _KMeansView({required this.step});

  @override
  Widget build(BuildContext context) {
    final counts = List<int>.filled(_k, 0);
    for (final cluster in step.assignment) {
      if (cluster >= 0) counts[cluster]++;
    }
    final phase = step.iteration == 0
        ? '初始化质心'
        : step.updating
        ? '更新质心'
        : '分配样本';
    return AlgoStage(
      header: AlgoHeader(
        note: step.note,
        detail:
            'K-Means · K=$_k · 第 ${step.iteration} 轮 · $phase'
            '${step.iteration == 0 ? '' : ' · 惯性 ${step.inertia.toStringAsFixed(2)}'}',
        legend: [
          for (var cluster = 0; cluster < _k; cluster++)
            AlgoLegendChip(
              _clusterColors[cluster],
              '簇 ${cluster + 1} · ${counts[cluster]}',
            ),
        ],
      ),
      child: AlgoCanvasFrame(
        padding: const EdgeInsets.all(10),
        child: LayoutBuilder(
          builder: (context, constraints) =>
              _KMeansCanvas(step: step, size: constraints.biggest),
        ),
      ),
    );
  }
}

class _KMeansCanvas extends StatelessWidget {
  final KMeansStep step;
  final Size size;

  const _KMeansCanvas({required this.step, required this.size});

  @override
  Widget build(BuildContext context) => AlgoChart(
    data: {
      'grid': algoDotGrid(size),
      'points': [
        for (var index = 0; index < step.points.length; index++)
          {
            'id': 'point-$index',
            'x': step.points[index].dx,
            'y': 1 - step.points[index].dy,
            'style': PaintStyle.fill(
              fillColor: step.assignment[index] >= 0
                  ? _clusterColors[step.assignment[index]].withValues(
                      alpha: 0.85,
                    )
                  : const Color(0xffcbd5e1),
            ),
          },
      ],
      'centroids': [
        for (var cluster = 0; cluster < _k; cluster++)
          {
            'id': 'centroid-$cluster',
            'x': step.centroids[cluster].dx,
            'y': 1 - step.centroids[cluster].dy,
            'color': _clusterStrongColors[cluster],
          },
      ],
    },
    optionBuilder: (providers) => algoChartOption([
      algoGridMark(providers['grid']!),
      PointMark<AlgoRow>(
        id: 'points',
        dataProvider: providers['points']!,
        animation: algoUpdateAnimation,
        encoders: [
          ...algoXY(),
          Encoder.valueOf(dim: Dim.width, value: 9),
          Encoder.valueOf(dim: Dim.height, value: 9),
          Encoder.of(dim: Dim.style, accessor: (row, _) => row['style']),
        ],
      ),
      PointMark<AlgoRow>(
        id: 'centroids',
        dataProvider: providers['centroids']!,
        animation: algoUpdateAnimation,
        expectedStyleType: StyleType.both,
        encoders: [
          ...algoXY(),
          Encoder.valueOf(dim: Dim.width, value: 24),
          Encoder.valueOf(dim: Dim.height, value: 24),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) => PaintStyle(
              fillColor: Colors.white,
              strokeColor: row['color'] as Color,
              strokeWidth: 3,
            ),
          ),
        ],
      ),
      PointMark<AlgoRow>(
        id: 'centroid-centers',
        dataProvider: providers['centroids']!,
        animation: algoUpdateAnimation,
        encoders: [
          ...algoXY(),
          Encoder.valueOf(dim: Dim.width, value: 7),
          Encoder.valueOf(dim: Dim.height, value: 7),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) =>
                PaintStyle.fill(fillColor: row['color'] as Color),
          ),
        ],
      ),
    ]),
  );
}

List<Offset> _generatePoints() {
  final random = math.Random(11);
  final points = <Offset>[];
  for (final center in _clusterCenters) {
    for (var index = 0; index < _pointsPerCluster; index++) {
      final dx = (random.nextDouble() - 0.5) * 0.18;
      final dy = (random.nextDouble() - 0.5) * 0.18;
      points.add(
        Offset(
          (center.dx + dx).clamp(0.04, 0.96),
          (center.dy + dy).clamp(0.06, 0.94),
        ),
      );
    }
  }
  return points;
}

List<int> _assignAll(List<Offset> points, List<Offset> centroids) {
  return [for (final point in points) _nearestCluster(point, centroids)];
}

int _nearestCluster(Offset point, List<Offset> centroids) {
  var best = 0;
  var bestDistance = double.infinity;
  for (var cluster = 0; cluster < centroids.length; cluster++) {
    final distance = (point - centroids[cluster]).distanceSquared;
    if (distance < bestDistance) {
      bestDistance = distance;
      best = cluster;
    }
  }
  return best;
}

double _inertiaOf(
  List<Offset> points,
  List<int> assignment,
  List<Offset> centroids,
) {
  var sum = 0.0;
  for (var index = 0; index < points.length; index++) {
    final cluster = assignment[index];
    if (cluster < 0) continue;
    sum += (points[index] - centroids[cluster]).distanceSquared;
  }
  return sum;
}

List<Offset> _updateCentroids(
  List<Offset> points,
  List<int> assignment,
  List<Offset> previous,
) {
  final sumX = List<double>.filled(_k, 0);
  final sumY = List<double>.filled(_k, 0);
  final counts = List<int>.filled(_k, 0);
  for (var index = 0; index < points.length; index++) {
    final cluster = assignment[index];
    sumX[cluster] += points[index].dx;
    sumY[cluster] += points[index].dy;
    counts[cluster]++;
  }
  return [
    for (var cluster = 0; cluster < _k; cluster++)
      counts[cluster] == 0
          ? previous[cluster]
          : Offset(
              sumX[cluster] / counts[cluster],
              sumY[cluster] / counts[cluster],
            ),
  ];
}

List<KMeansStep> _buildKMeansSteps() {
  final points = _sampledPoints;
  var centroids = [points[0], points[3], points[6], points[9]];
  final steps = <KMeansStep>[
    KMeansStep(
      points: points,
      assignment: List<int>.filled(points.length, -1),
      centroids: centroids,
      iteration: 0,
      inertia: 0,
      updating: false,
      note: '随机选择 4 个样本点作为初始质心',
    ),
  ];
  var assignment = List<int>.filled(points.length, -1);

  for (var iteration = 1; iteration <= 12; iteration++) {
    assignment = _assignAll(points, centroids);
    var inertia = _inertiaOf(points, assignment, centroids);
    steps.add(
      KMeansStep(
        points: points,
        assignment: assignment,
        centroids: centroids,
        iteration: iteration,
        inertia: inertia,
        updating: false,
        note: '第 $iteration 轮：把每个样本分配给距离最近的质心',
      ),
    );

    final nextCentroids = _updateCentroids(points, assignment, centroids);
    var moved = 0.0;
    for (var cluster = 0; cluster < _k; cluster++) {
      moved += (nextCentroids[cluster] - centroids[cluster]).distance;
    }
    centroids = nextCentroids;
    steps.add(
      KMeansStep(
        points: points,
        assignment: assignment,
        centroids: centroids,
        iteration: iteration,
        inertia: inertia,
        updating: true,
        note: '第 $iteration 轮：质心移动到各自簇内样本的均值位置',
      ),
    );

    if (moved < 0.002) {
      assignment = _assignAll(points, centroids);
      inertia = _inertiaOf(points, assignment, centroids);
      steps.add(
        KMeansStep(
          points: points,
          assignment: assignment,
          centroids: centroids,
          iteration: iteration,
          inertia: inertia,
          updating: false,
          note: '质心不再移动，K-Means 聚类收敛',
        ),
      );
      break;
    }
  }
  return steps;
}
