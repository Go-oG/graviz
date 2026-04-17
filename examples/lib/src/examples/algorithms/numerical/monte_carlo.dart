import 'dart:math' as math;

import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart' hide Stack;

import '../../source_code.g.dart';
import '../shared/algorithm_chart.dart';
import '../shared/algorithm_scene.dart';

const _batchCount = 60;
const _pointsPerBatch = 50;

final _frames = _buildFrames();

final monteCarloExample = ExampleItem.of(
  '蒙特卡洛估算 π',
  'assets/previews/algorithms/numerical/monte_carlo.png',
  sourceCode: exampleSources['algorithms/numerical/monte_carlo.dart']!,
  builder: (_) => AlgorithmScene(
    stepCount: _frames.length,
    stepDuration: const Duration(milliseconds: 280),
    accentColor: AlgoColors.blue,
    stepBuilder: (context, step) => _MonteCarloView(step: _frames[step]),
  ),
);

class MonteCarloStep {
  final List<Offset> points;
  final int inside;
  final List<double> estimates;
  final String note;

  MonteCarloStep({
    required List<Offset> points,
    required this.inside,
    required List<double> estimates,
    required this.note,
  }) : points = List.unmodifiable(points),
       estimates = List.unmodifiable(estimates);

  int get total => points.length;

  double? get estimate => estimates.isEmpty ? null : estimates.last;
}

class _MonteCarloView extends StatelessWidget {
  final MonteCarloStep step;

  const _MonteCarloView({required this.step});

  @override
  Widget build(BuildContext context) {
    return AlgoStage(
      header: AlgoHeader(
        note: step.note,
        detail: '蒙特卡洛方法 · 圆内点数占正方形内总点数的比例乘以 4，即为 π 的估计',
        legend: const [
          AlgoLegendChip(AlgoColors.blue, '落在圆内'),
          AlgoLegendChip(AlgoColors.amber, '落在圆外'),
          AlgoLegendChip(AlgoColors.green, 'π 真值'),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: AlgoCanvasFrame(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: _ScatterChart(step: step),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(height: 64, child: _StatsRow(step: step)),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final MonteCarloStep step;

  const _StatsRow({required this.step});

  @override
  Widget build(BuildContext context) {
    final estimate = step.estimate;
    final value = estimate == null ? '—' : estimate.toStringAsFixed(4);
    final error = estimate == null
        ? '等待第一批样本'
        : '误差 ${(estimate - math.pi).abs().toStringAsFixed(4)}'
              ' · 样本 ${step.total} · 圆内 ${step.inside}';
    return Row(
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'π ≈ $value',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AlgoColors.ink,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              error,
              style: const TextStyle(fontSize: 11.5, color: AlgoColors.muted),
            ),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(
          child: SizedBox(
            height: 46,
            child: _EstimateChart(estimates: step.estimates),
          ),
        ),
      ],
    );
  }
}

class _ScatterChart extends StatelessWidget {
  final MonteCarloStep step;

  const _ScatterChart({required this.step});

  @override
  Widget build(BuildContext context) {
    final arc = [
      for (var i = 0; i <= 100; i++)
        Offset(math.cos(i * math.pi / 200), math.sin(i * math.pi / 200)),
    ];
    return AlgoChart(
      data: {
        'quarter': [
          for (final (i, point) in arc.indexed)
            {'id': 'arc-$i', 'x': point.dx, 'y': point.dy},
        ],
        'grid': [
          for (var i = 1; i < 4; i++) ...[
            {
              'id': 'vertical-$i',
              'x': [i / 4, i / 4],
              'y': [0.0, 1.0],
            },
            {
              'id': 'horizontal-$i',
              'x': [0.0, 1.0],
              'y': [i / 4, i / 4],
            },
          ],
        ],
        'border': [
          {
            'id': 'border',
            'x': [0.0, 1.0, 1.0, 0.0],
            'y': [0.0, 0.0, 1.0, 1.0],
          },
        ],
        'points': [
          for (var i = 0; i < step.points.length; i++)
            {
              'id': 'sample-$i',
              'x': step.points[i].dx,
              'y': step.points[i].dy,
              'color': step.points[i].distanceSquared <= 1
                  ? const Color(0xbf2f80ed)
                  : const Color(0x8cf2994a),
            },
        ],
      },
      optionBuilder: (providers) => algoChartOption([
        AreaMark<AlgoRow>(
          id: 'quarter',
          dataProvider: providers['quarter']!,
          animation: AnimationSpec.none,
          expectedStyleType: StyleType.both,
          encoders: [
            ...algoXY(),
            Encoder.valueOf(dim: Dim.y0, value: 0.0),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle(
                fillColor: Color(0x142f80ed),
                strokeColor: AlgoColors.blue,
                strokeWidth: 2,
              ),
            ),
          ],
        ),
        LinkMark<AlgoRow>(
          id: 'grid',
          dataProvider: providers['grid']!,
          animation: AnimationSpec.none,
          encoders: [
            ...algoXY(),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.stroke(strokeColor: Color(0xffeeeef4)),
            ),
          ],
        ),
        LineMark<AlgoRow>(
          id: 'arc',
          dataProvider: providers['quarter']!,
          animation: AnimationSpec.none,
          encoders: [
            ...algoXY(),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.stroke(
                strokeColor: AlgoColors.blue,
                strokeWidth: 2,
              ),
            ),
          ],
        ),
        PolygonMark<AlgoRow>(
          id: 'border',
          dataProvider: providers['border']!,
          animation: AnimationSpec.none,
          expectedStyleType: StyleType.side,
          encoders: [
            ...algoXY(),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.stroke(strokeColor: Color(0xffdbe3ee)),
            ),
          ],
        ),
        PointMark<AlgoRow>(
          id: 'points',
          dataProvider: providers['points']!,
          animation: AnimationSpec.none,
          encoders: [
            ...algoXY(),
            Encoder.valueOf(dim: Dim.width, value: 4.2),
            Encoder.valueOf(dim: Dim.height, value: 4.2),
            Encoder.of(
              dim: Dim.style,
              accessor: (row, _) =>
                  PaintStyle.fill(fillColor: row['color'] as Color),
            ),
          ],
        ),
      ], padding: const EdgeInsets.all(8)),
    );
  }
}

class _EstimateChart extends StatelessWidget {
  final List<double> estimates;

  const _EstimateChart({required this.estimates});

  @override
  Widget build(BuildContext context) {
    final values = [...estimates, math.pi];
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final span = math.max(high - low, 0.02);
    final domain = [low - span * 0.25, high + span * 0.25];
    final rows = <AlgoRow>[
      for (var i = 0; i < estimates.length; i++)
        {'id': 'estimate-$i', 'x': i.toDouble(), 'y': estimates[i]},
    ];
    return AlgoChart(
      layoutKey: (domain.first, domain.last),
      data: {
        'estimates': rows,
        'last': rows.isEmpty ? [] : [rows.last],
        'reference': [
          {
            'id': 'pi',
            'x': [0.0, _batchCount - 1.0],
            'y': [math.pi, math.pi],
          },
        ],
      },
      optionBuilder: (providers) {
        List<Encoder<AlgoRow>> xy() =>
            algoXY(xDomain: [0, _batchCount - 1.0], yDomain: domain);
        return algoChartOption([
          LinkMark<AlgoRow>(
            id: 'reference',
            dataProvider: providers['reference']!,
            animation: AnimationSpec.none,
            dash: const [4, 3],
            encoders: [
              ...xy(),
              Encoder.valueOf(
                dim: Dim.style,
                value: const PaintStyle.stroke(
                  strokeColor: AlgoColors.green,
                  strokeWidth: 1.2,
                ),
              ),
            ],
          ),
          AreaMark<AlgoRow>(
            id: 'area',
            dataProvider: providers['estimates']!,
            animation: AnimationSpec.none,
            encoders: [
              ...xy(),
              Encoder.valueOf(dim: Dim.y0, value: domain.first),
              Encoder.valueOf(
                dim: Dim.style,
                value: const PaintStyle.fill(fillColor: Color(0x202f80ed)),
              ),
            ],
          ),
          LineMark<AlgoRow>(
            id: 'estimates',
            dataProvider: providers['estimates']!,
            animation: AnimationSpec.none,
            encoders: [
              ...xy(),
              Encoder.valueOf(
                dim: Dim.style,
                value: const PaintStyle.stroke(
                  strokeColor: AlgoColors.blue,
                  strokeWidth: 1.6,
                ),
              ),
            ],
          ),
          PointMark<AlgoRow>(
            id: 'last',
            dataProvider: providers['last']!,
            animation: AnimationSpec.none,
            encoders: [
              ...xy(),
              Encoder.valueOf(dim: Dim.width, value: 5.2),
              Encoder.valueOf(dim: Dim.height, value: 5.2),
              Encoder.valueOf(
                dim: Dim.style,
                value: const PaintStyle.fill(fillColor: AlgoColors.blue),
              ),
            ],
          ),
        ], padding: const EdgeInsets.all(4));
      },
    );
  }
}

List<MonteCarloStep> _buildFrames() {
  final random = math.Random(6);
  final points = <Offset>[];
  final estimates = <double>[];
  var inside = 0;
  final frames = <MonteCarloStep>[
    MonteCarloStep(
      points: points,
      inside: 0,
      estimates: estimates,
      note: '准备在单位正方形内随机撒点',
    ),
  ];

  for (var batch = 1; batch <= _batchCount; batch++) {
    for (var index = 0; index < _pointsPerBatch; index++) {
      final point = Offset(random.nextDouble(), random.nextDouble());
      points.add(point);
      if (point.dx * point.dx + point.dy * point.dy <= 1) {
        inside++;
      }
    }
    estimates.add(4 * inside / points.length);
    frames.add(
      MonteCarloStep(
        points: List.of(points),
        inside: inside,
        estimates: List.of(estimates),
        note:
            '第 $batch 批：撒下 $_pointsPerBatch 个随机点，累计 ${points.length} 个样本，'
            '估计 π ≈ ${estimates.last.toStringAsFixed(4)}',
      ),
    );
  }
  return frames;
}
