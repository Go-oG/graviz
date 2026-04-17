import 'dart:math' as math;

import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart' hide Stack;

import '../../source_code.g.dart';
import '../shared/algorithm_chart.dart';
import '../shared/algorithm_scene.dart';

const _initial = 3.0;
const _maxIterations = 6;
final _root = math.sqrt(2);

final _steps = _buildNewtonSteps();

final newtonMethodExample = ExampleItem.of(
  '牛顿迭代法',
  'assets/previews/algorithms/numerical/newton_method.png',
  sourceCode: exampleSources['algorithms/numerical/newton_method.dart']!,
  builder: (_) => AlgorithmScene(
    stepCount: _steps.length,
    stepDuration: const Duration(milliseconds: 760),
    accentColor: AlgoColors.amber,
    stepBuilder: (context, step) => _NewtonView(step: _steps[step]),
  ),
);

class NewtonStep {
  final List<double> iterates;
  final int? tangentAt;
  final bool converged;
  final String note;

  NewtonStep({
    required List<double> iterates,
    this.tangentAt,
    this.converged = false,
    required this.note,
  }) : iterates = List.unmodifiable(iterates);
}

class _NewtonView extends StatelessWidget {
  final NewtonStep step;

  const _NewtonView({required this.step});

  @override
  Widget build(BuildContext context) {
    return AlgoStage(
      header: AlgoHeader(
        note: step.note,
        detail: '牛顿迭代法 · f(x) = x² − 2，f′(x) = 2x · 用切线零点迭代逼近 √2',
        legend: const [
          AlgoLegendChip(AlgoColors.blue, '函数曲线'),
          AlgoLegendChip(AlgoColors.amber, '切线'),
          AlgoLegendChip(AlgoColors.green, '根 √2'),
          AlgoLegendChip(AlgoColors.purple, '迭代点'),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: AlgoCanvasFrame(child: _NewtonChart(step: step)),
          ),
          const SizedBox(height: 8),
          SizedBox(height: 28, child: _IterateBar(step: step)),
        ],
      ),
    );
  }
}

class _IterateBar extends StatelessWidget {
  final NewtonStep step;

  const _IterateBar({required this.step});

  @override
  Widget build(BuildContext context) {
    final last = step.iterates.last;
    final error = (last - _root).abs();
    final errorText = error < 1e-4
        ? error.toStringAsExponential(1)
        : error.toStringAsFixed(5);
    return Row(
      children: [
        Expanded(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: step.iterates.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, index) {
              final isLast = index == step.iterates.length - 1;
              final activeColor = step.converged
                  ? AlgoColors.green
                  : AlgoColors.purple;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 9),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isLast
                      ? activeColor.withValues(alpha: 0.1)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isLast ? activeColor : AlgoColors.line,
                  ),
                ),
                child: Text(
                  'x$index = ${step.iterates[index].toStringAsFixed(6)}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: isLast ? FontWeight.w800 : FontWeight.w600,
                    color: isLast ? activeColor : AlgoColors.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '误差 $errorText',
          style: const TextStyle(
            fontSize: 11.5,
            color: AlgoColors.muted,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _NewtonChart extends StatelessWidget {
  final NewtonStep step;

  const _NewtonChart({required this.step});

  static const _xMin = 0.55;
  static const _xMax = 3.2;
  static const _yMin = -4.0;
  static const _yMax = 9.0;

  static double _f(double x) => x * x - 2;

  @override
  Widget build(BuildContext context) {
    final last = step.iterates.last;
    final color = step.converged ? AlgoColors.green : AlgoColors.purple;
    final tangentAt = step.tangentAt;
    final tangent = <AlgoRow>[];
    final tangentPoints = <AlgoRow>[];
    if (tangentAt != null && tangentAt < step.iterates.length) {
      final x = step.iterates[tangentAt];
      final slope = 2 * x;
      final intercept = _f(x) - slope * x;
      // 先求切线与值域的交点，避免端点越界被图元布局丢弃
      final from = math.max(_xMin, (_yMin - intercept) / slope);
      final to = math.min(_xMax, (_yMax - intercept) / slope);
      tangent.add({
        'id': 'tangent',
        'x': [from, to],
        'y': [slope * from + intercept, slope * to + intercept],
      });
      tangentPoints.add({
        'id': 'tangent-point',
        'x': x,
        'y': _f(x),
        'color': AlgoColors.amber,
        'size': 9.0,
      });
    }
    return AlgoChart(
      data: {
        'curve': [
          for (var i = 0; i <= 160; i++)
            {
              'id': 'curve-$i',
              'x': _xMin + (_xMax - _xMin) * i / 160,
              'y': _f(_xMin + (_xMax - _xMin) * i / 160),
            },
        ],
        'grid': [
          for (var x = 1.0; x <= 3; x++)
            {
              'id': 'grid-x-$x',
              'x': [x, x],
              'y': [_yMin, _yMax],
            },
          for (var y = -2.0; y <= 8; y += 2)
            {
              'id': 'grid-y-$y',
              'x': [_xMin, _xMax],
              'y': [y, y],
            },
        ],
        'axis': [
          {
            'id': 'axis',
            'x': [_xMin, _xMax],
            'y': [0.0, 0.0],
          },
        ],
        'root': [
          {
            'id': 'root',
            'x': [_root, _root],
            'y': [0.0, 2.6],
          },
        ],
        'drops': [
          for (var i = 0; i < step.iterates.length; i++)
            {
              'id': 'drop-$i',
              'x': [step.iterates[i], step.iterates[i]],
              'y': [0.0, _f(step.iterates[i])],
              'style': PaintStyle.stroke(
                strokeColor: i == step.iterates.length - 1
                    ? AlgoColors.purple.withValues(alpha: 0.45)
                    : const Color(0xffcbd5e1),
                strokeWidth: 1.4,
              ),
            },
        ],
        'tangent': tangent,
        'points': [
          {
            'id': 'root',
            'x': _root,
            'y': 0.0,
            'color': AlgoColors.green,
            'size': 9.0,
          },
          for (var i = 0; i < step.iterates.length; i++)
            {
              'id': 'iterate-$i',
              'x': step.iterates[i],
              'y': 0.0,
              'color': i == step.iterates.length - 1 ? color : AlgoColors.faint,
              'size': i == step.iterates.length - 1 ? 9.0 : 6.0,
            },
          ...tangentPoints,
        ],
        'labels': [
          for (var x = 1.0; x <= 3; x++)
            _label(
              'tick-$x',
              x,
              0,
              x.toStringAsFixed(0),
              AlgoColors.faint,
              9,
              const Offset(0, 10),
            ),
          _label(
            'last',
            last,
            0,
            last.toStringAsFixed(5),
            color,
            10,
            const Offset(20, 24),
          ),
          _label(
            'root',
            _root,
            2.6,
            '√2',
            AlgoColors.green,
            11,
            const Offset(10, -10),
          ),
          _label(
            'function',
            0.92,
            8.5,
            'f(x) = x² − 2',
            AlgoColors.blue,
            10.5,
            Offset.zero,
          ),
        ],
      },
      optionBuilder: (providers) {
        List<Encoder<AlgoRow>> xy() =>
            algoXY(xDomain: [_xMin, _xMax], yDomain: [_yMin, _yMax]);
        LinkMark<AlgoRow> line(
          String id,
          Color color,
          double width, {
          List<double> dash = const [],
        }) => LinkMark<AlgoRow>(
          id: id,
          dataProvider: providers[id]!,
          animation: AnimationSpec.none,
          dash: dash,
          encoders: [
            ...xy(),
            Encoder.valueOf(
              dim: Dim.style,
              value: PaintStyle.stroke(strokeColor: color, strokeWidth: width),
            ),
          ],
        );
        return algoChartOption([
          line('grid', const Color(0xffeef3f9), 1),
          line('axis', AlgoColors.faint, 1.2),
          LineMark<AlgoRow>(
            id: 'curve',
            dataProvider: providers['curve']!,
            animation: AnimationSpec.none,
            encoders: [
              ...xy(),
              Encoder.valueOf(
                dim: Dim.style,
                value: const PaintStyle.stroke(
                  strokeColor: AlgoColors.blue,
                  strokeWidth: 2.4,
                ),
              ),
            ],
          ),
          line('root', AlgoColors.green, 1.3, dash: const [4, 3]),
          LinkMark<AlgoRow>(
            id: 'drops',
            dataProvider: providers['drops']!,
            animation: AnimationSpec.none,
            dash: const [3.5, 2.5],
            encoders: [
              ...xy(),
              Encoder.of(dim: Dim.style, accessor: (row, _) => row['style']),
            ],
          ),
          line('tangent', AlgoColors.amber, 2.2),
          PointMark<AlgoRow>(
            id: 'points',
            dataProvider: providers['points']!,
            animation: AnimationSpec.none,
            encoders: [
              ...xy(),
              Encoder.of(
                dim: Dim.width,
                accessor: (row, _) => row['size'],
                scale: algoPixelScale,
              ),
              Encoder.of(
                dim: Dim.height,
                accessor: (row, _) => row['size'],
                scale: algoPixelScale,
              ),
              Encoder.of(
                dim: Dim.style,
                accessor: (row, _) =>
                    PaintStyle.fill(fillColor: row['color'] as Color),
              ),
            ],
          ),
          TextMark<AlgoRow>(
            id: 'labels',
            dataProvider: providers['labels']!,
            animation: AnimationSpec.none,
            encoders: [
              ...xy(),
              Encoder.of(dim: Dim.label, accessor: (row, _) => row['text']),
            ],
            align: (_, _) => Alignment.center,
            offset: (row, _) => row['offset'] as Offset,
            style: (row, _) => row['style'] as LabelStyle,
          ),
        ], padding: const EdgeInsets.all(14));
      },
    );
  }

  AlgoRow _label(
    String id,
    double x,
    double y,
    String text,
    Color color,
    double size,
    Offset offset,
  ) => {
    'id': id,
    'x': x,
    'y': y,
    'text': text,
    'offset': offset,
    'style': LabelStyle(
      textStyle: TextStyle(
        fontFamily: 'NotoSansSC',
        color: color,
        fontSize: size,
        fontWeight: FontWeight.w700,
      ),
    ),
  };
}

String _format(double value) => value.toStringAsFixed(6);

List<NewtonStep> _buildNewtonSteps() {
  final iterates = <double>[_initial];
  final steps = <NewtonStep>[
    NewtonStep(
      iterates: List.of(iterates),
      note: '从初值 x₀ = ${_format(_initial)} 出发，寻找 f(x) = x² − 2 的根',
    ),
  ];

  var current = _initial;
  for (var index = 0; index < _maxIterations; index++) {
    final slope = 2 * current;
    final next = current - (current * current - 2) / slope;
    steps.add(
      NewtonStep(
        iterates: List.of(iterates),
        tangentAt: iterates.length - 1,
        note:
            '在 x$index = ${_format(current)} 处作切线'
            '（斜率 ${_format(slope)}），与 x 轴的交点即为下一次近似',
      ),
    );

    iterates.add(next);
    steps.add(
      NewtonStep(
        iterates: List.of(iterates),
        tangentAt: iterates.length - 2,
        note:
            '交点给出 x${index + 1} = ${_format(next)}，'
            '比上一次更接近 √2',
      ),
    );

    final delta = (next - current).abs();
    current = next;
    if (delta < 1e-12) {
      break;
    }
  }

  steps.add(
    NewtonStep(
      iterates: List.of(iterates),
      converged: true,
      note:
          '迭代收敛：x ≈ ${_format(current)}，与 √2 的误差为 '
          '${(current - _root).abs().toStringAsExponential(1)}',
    ),
  );
  return steps;
}
