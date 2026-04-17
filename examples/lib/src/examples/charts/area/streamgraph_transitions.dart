import 'dart:async';
import 'dart:math' as math;

import '../../../model/base.dart';
import 'package:flutter/animation.dart' as animation;
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart' hide Align;

import '../../source_code.g.dart';

const _seriesCount = 20;
const _sampleCount = 200;
const _bumpCount = 10;
const _transitionDuration = Duration(milliseconds: 1500);
const _cycleDuration = Duration(milliseconds: 2500);

// 迁移自 Mike Bostock 的 https://observablehq.com/@d3/streamgraph-transitions
final streamgraphTransitionsExample = ExampleItem.of(
  '河流图过渡动画',
  'assets/previews/charts/area/streamgraph_transitions.png',
  sourceCode: exampleSources['charts/area/streamgraph_transitions.dart']!,
  builder: (_) => const _StreamgraphTransitions(),
);

enum _StackOffset {
  expand('百分比堆叠'),
  none('普通堆叠'),
  silhouette('居中堆叠'),
  wiggle('最小摆动');

  final String label;

  const _StackOffset(this.label);
}

class _StreamPoint {
  final int series;
  final int index;
  final double lower;
  final double upper;

  const _StreamPoint(this.series, this.index, this.lower, this.upper);
}

class _StreamgraphTransitions extends StatefulWidget {
  const _StreamgraphTransitions();

  @override
  State<_StreamgraphTransitions> createState() => _StreamgraphTransitionsState();
}

class _StreamgraphTransitionsState extends State<_StreamgraphTransitions> {
  final _random = math.Random(42);
  late final DataProvider<_StreamPoint> _provider;
  late final Widget _chart;
  Timer? _timer;
  _StackOffset _offset = _StackOffset.wiggle;

  @override
  void initState() {
    super.initState();
    _provider = DataProvider.of(
      _generateFrame(),
      idGetter: (point) => '${point.series}/${point.index}',
    );
    final colors = List.generate(
      _seriesCount,
      (_) => Palette.interpolateCool(_random.nextDouble()),
    );
    _chart = Chart(
      ChartOption(
        marks: [
          AreaMark<_StreamPoint>(
            dataProvider: _provider,
            encoders: [
              Encoder.of(
                dim: Dim.x,
                fieldName: 'index',
                accessor: (point, _) => point.index,
                scale: const ScaleSpec(domains: [0, _sampleCount - 1], nice: false),
              ),
              Encoder.of(
                dim: Dim.y,
                fieldName: 'value',
                accessor: (point, _) => [point.lower, point.upper],
                scale: const ScaleSpec(domains: [0, 1], nice: false),
              ),
              Encoder.of(
                dim: Dim.series,
                fieldName: 'series',
                accessor: (point, _) => point.series,
              ),
              Encoder.of(
                dim: Dim.style,
                fieldName: 'series',
                accessor: (point, _) => 'series-${point.series}',
                scale: ScaleSpec(
                  type: ScaleType.ordinal,
                  domains: List.generate(_seriesCount, (index) => 'series-$index'),
                  ranges: colors.map((color) => PaintStyle.fill(fillColor: color)).toList(),
                ),
              ),
            ],
            animation: const AnimationSpec(
              enter: null,
              update: AnimData(
                animation: MorphAnimation(),
                duration: _transitionDuration,
                curve: _CubicInOut(),
                threshold: -1,
              ),
              exit: null,
            ),
          ),
        ],
        coord: [
          Cartesian(axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)]),
        ],
        legend: const Legend(show: false),
        toolTip: null,
        interactions: const [],
      ),
    );
    _scheduleNext(const Duration(seconds: 1));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _provider.dispose();
    super.dispose();
  }

  void _scheduleNext(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, () {
      _provider.setData(_generateFrame());
      _scheduleNext(_cycleDuration);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: DropdownButton<_StackOffset>(
            value: _offset,
            items: [
              for (final offset in _StackOffset.values)
                DropdownMenuItem(value: offset, child: Text(offset.label)),
            ],
            onChanged: (offset) {
              if (offset == null || offset == _offset) {
                return;
              }
              setState(() => _offset = offset);
              _provider.setData(_generateFrame());
              _scheduleNext(_cycleDuration);
            },
          ),
        ),
        Expanded(child: _chart),
      ],
    );
  }

  List<_StreamPoint> _generateFrame() {
    final layers = List.generate(_seriesCount, (_) => _bumps());
    final totals = List.generate(
      _sampleCount,
      (index) => layers.fold(0.0, (sum, layer) => sum + layer[index]),
    );
    final baselines = List.filled(_sampleCount, 0.0);
    if (_offset == _StackOffset.wiggle) {
      // 按各层斜率与厚度加权调整基线，等价于 d3.stackOffsetWiggle
      double baseline = 0;
      for (var index = 1; index < _sampleCount; index++) {
        double previousSlope = 0;
        double weightedSlope = 0;
        for (final layer in layers) {
          final slope = layer[index] - layer[index - 1];
          weightedSlope += (previousSlope + slope / 2) * layer[index];
          previousSlope += slope;
        }
        if (totals[index] > 0) {
          baseline -= weightedSlope / totals[index];
        }
        baselines[index] = baseline;
      }
    } else if (_offset == _StackOffset.silhouette) {
      for (var index = 0; index < _sampleCount; index++) {
        baselines[index] = -totals[index] / 2;
      }
    } else if (_offset == _StackOffset.expand) {
      for (var index = 0; index < _sampleCount; index++) {
        if (totals[index] == 0) {
          continue;
        }
        for (final layer in layers) {
          layer[index] /= totals[index];
        }
        totals[index] = 1;
      }
    }

    // 每帧先按完整堆叠范围归一化，再由图形动画插值，保持与原示例一致的缩放效果
    final minY = baselines.reduce(math.min);
    final maxY = List.generate(
      _sampleCount,
      (index) => baselines[index] + totals[index],
    ).reduce(math.max);
    final span = maxY - minY;
    final points = <_StreamPoint>[];
    for (var series = 0; series < _seriesCount; series++) {
      for (var index = 0; index < _sampleCount; index++) {
        final lower = baselines[index];
        final upper = lower + layers[series][index];
        points.add(_StreamPoint(series, index, (lower - minY) / span, (upper - minY) / span));
        baselines[index] = upper;
      }
    }
    return points;
  }

  List<double> _bumps() {
    final values = List.filled(_sampleCount, 0.0);
    for (var bump = 0; bump < _bumpCount; bump++) {
      final height = 1 / (0.1 + _random.nextDouble());
      final center = 2 * _random.nextDouble() - 0.5;
      final width = 10 / (0.1 + _random.nextDouble());
      for (var index = 0; index < _sampleCount; index++) {
        final distance = (index / _sampleCount - center) * width;
        values[index] += height * math.exp(-distance * distance);
      }
    }
    return values;
  }
}

class _CubicInOut extends animation.Curve {
  const _CubicInOut();

  @override
  double transformInternal(double t) =>
      t < 0.5 ? 4 * t * t * t : 1 - 4 * (1 - t) * (1 - t) * (1 - t);
}
