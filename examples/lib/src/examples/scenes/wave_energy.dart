import 'dart:math' as math;

import '../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Align, Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../source_code.g.dart';
import 'scene_support.dart';

const _pointCount = 80;
const _waveCount = 5;
const _frameCount = 200;
const _frameDuration = Duration(milliseconds: 50);
const _animationDuration = Duration(milliseconds: 45);
const _energyThreshold = 0.7;

const _backgroundColor = Color(0xff0a0e1a);
const _controlColor = Color(0xffdbeafe);
const _pointMarkId = 'wave-energy-points';
const _xScale = ScaleSpec(type: ScaleType.linear, domains: [0, 100], start0: false, nice: false);
// 波谷最低可到 -33，固定 [-20, 100] 会把深谷截断成贴着底边的水平直线
final _yBounds = _measureWaveBounds();
final _yScale = ScaleSpec(
  type: ScaleType.linear,
  domains: [_yBounds.min - 2, _yBounds.max + 2],
  start0: false,
  nice: false,
);
const _sizeScale = ScaleSpec(
  type: ScaleType.linear,
  domains: [_energyThreshold, 1.1],
  ranges: [3, 12],
  start0: false,
  nice: false,
);

// 每条波浪使用独立样式：面积为半透明填充，折线为同色描边，能量点为实心圆点
const _areaStyleScale = ScaleSpec(
  type: ScaleType.ordinal,
  domains: ['wave-0', 'wave-1', 'wave-2', 'wave-3', 'wave-4'],
  ranges: [
    PaintStyle.fill(fillColor: Color(0x4d1890ff)),
    PaintStyle.fill(fillColor: Color(0x4d52c41a)),
    PaintStyle.fill(fillColor: Color(0x4dfaad14)),
    PaintStyle.fill(fillColor: Color(0x4dff7a45)),
    PaintStyle.fill(fillColor: Color(0x4df5222d)),
  ],
);
const _lineStyleScale = ScaleSpec(
  type: ScaleType.ordinal,
  domains: ['wave-0', 'wave-1', 'wave-2', 'wave-3', 'wave-4'],
  ranges: [
    PaintStyle.stroke(
      strokeColor: Color(0xff1890ff),
      strokeWidth: 2,
      strokeCap: StrokeCap.round,
      strokeJoin: StrokeJoin.round,
    ),
    PaintStyle.stroke(
      strokeColor: Color(0xff52c41a),
      strokeWidth: 2,
      strokeCap: StrokeCap.round,
      strokeJoin: StrokeJoin.round,
    ),
    PaintStyle.stroke(
      strokeColor: Color(0xfffaad14),
      strokeWidth: 2,
      strokeCap: StrokeCap.round,
      strokeJoin: StrokeJoin.round,
    ),
    PaintStyle.stroke(
      strokeColor: Color(0xffff7a45),
      strokeWidth: 2,
      strokeCap: StrokeCap.round,
      strokeJoin: StrokeJoin.round,
    ),
    PaintStyle.stroke(
      strokeColor: Color(0xfff5222d),
      strokeWidth: 2,
      strokeCap: StrokeCap.round,
      strokeJoin: StrokeJoin.round,
    ),
  ],
);
const _pointStyleScale = ScaleSpec(
  type: ScaleType.ordinal,
  domains: ['wave-0', 'wave-1', 'wave-2', 'wave-3', 'wave-4'],
  ranges: [
    PaintStyle(fillColor: Color(0xcc1890ff), strokeColor: Color(0x99ffffff), strokeWidth: 1),
    PaintStyle(fillColor: Color(0xcc52c41a), strokeColor: Color(0x99ffffff), strokeWidth: 1),
    PaintStyle(fillColor: Color(0xccfaad14), strokeColor: Color(0x99ffffff), strokeWidth: 1),
    PaintStyle(fillColor: Color(0xccff7a45), strokeColor: Color(0x99ffffff), strokeWidth: 1),
    PaintStyle(fillColor: Color(0xccf5222d), strokeColor: Color(0x99ffffff), strokeWidth: 1),
  ],
);
const _pathAnimation = AnimationSpec(
  enter: null,
  update: AnimData(animation: MorphAnimation(), duration: _animationDuration, threshold: -1),
  exit: null,
);
const _pointAnimation = AnimationSpec(
  enter: AnimData(animation: FadeInAnimation(), duration: _animationDuration, threshold: -1),
  update: AnimData(animation: MorphAnimation(), duration: _animationDuration, threshold: -1),
  exit: AnimData(animation: FadeOutAnimation(), duration: _animationDuration, threshold: -1),
);

final waveEnergyExample = ExampleItem.of(
  '波浪能量图',
  'assets/previews/scenes/wave_energy.gif',
  sourceCode: exampleSources['scenes/wave_energy.dart']!,
  builder: (_) => const _WaveEnergyExample(),
);

class _WaveEnergyExample extends StatefulWidget {
  const _WaveEnergyExample();

  @override
  State<_WaveEnergyExample> createState() => _WaveEnergyExampleState();
}

class _WaveEnergyExampleState extends SceneExampleState<_WaveEnergyExample> {
  late final DataProvider<Map<String, Object?>> _waveProvider;
  late final DataProvider<Map<String, Object?>> _pointProvider;

  @override
  int get frameCount => _frameCount;

  @override
  Duration get frameDuration => _frameDuration;

  @override
  ChartOption createChartOption() {
    final rows = _generateWaveFrame(0);
    _waveProvider = createProvider(rows, idGetter: _waveId);
    _pointProvider = createProvider(_pointsOf(rows), idGetter: _waveId);
    return _buildWaveOption(_waveProvider, _pointProvider);
  }

  @override
  void updateFrame(int frame) {
    final rows = _generateWaveFrame(frame);
    _waveProvider.setData(rows);
    _pointProvider.setData(_pointsOf(rows));
  }

  @override
  Widget build(BuildContext context) {
    return SceneLayout(
      chart: chart,
      backgroundColor: _backgroundColor,
      controls: buildControls(
        color: _controlColor,
        activeColor: const Color(0xff1890ff),
        inactiveColor: const Color(0xff263047),
        labelWidth: 68,
      ),
    );
  }
}

ChartOption _buildWaveOption(
  DataProvider<Map<String, Object?>> waveProvider,
  DataProvider<Map<String, Object?>> pointProvider,
) {
  return ChartOption(
    theme: ChartTheme.dark.copyWith(background: _backgroundColor, plotBackground: _backgroundColor),
    padding: const EdgeInsets.fromLTRB(12, 16, 16, 8),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        background: _backgroundColor,
        axisStyles: [const AxisSpec.ofX(enable: false), const AxisSpec.ofY(enable: false)],
      ),
    ],
    marks: [
      // 面积按 [0, y] 的区间绘制，避免多条波浪默认堆叠
      AreaMark<Map<String, Object?>>(
        dataProvider: waveProvider,
        animation: _pathAnimation,
        encoders: _waveEncoders(_areaStyleScale, rangedY: true, styleScaleId: 'wave-area-style'),
      ),
      LineMark<Map<String, Object?>>(
        dataProvider: waveProvider,
        animation: _pathAnimation,
        encoders: _waveEncoders(_lineStyleScale, rangedY: false, styleScaleId: 'wave-line-style'),
      ),
      PointMark<Map<String, Object?>>(
        id: _pointMarkId,
        dataProvider: pointProvider,
        animation: _pointAnimation,
        encoders: [
          ..._pointEncoders(),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) => row['waveKey'],
            scale: _pointStyleScale,
            scaleId: 'wave-point-style',
          ),
        ],
      ),
    ],
    toolTip: sceneTooltip(
      dark: true,
      describe: (row) {
        final waveIndex = row['wave'] as int;
        final energy = row['energy'] as double;
        return (
          title: '波浪 ${waveIndex + 1}',
          desc: [
            '位置：${(row['x'] as double).toStringAsFixed(1)}',
            '振幅：${(row['y'] as double).toStringAsFixed(1)}',
            '能量：${(energy * 100).toStringAsFixed(0)}%',
          ].join('\n'),
          value: energy,
        );
      },
    ),
    interactions: [SceneMarkTooltipInteraction(_pointMarkId)],
  );
}

List<Encoder<Map<String, Object?>>> _waveEncoders(
  ScaleSpec styleScale, {
  required bool rangedY,
  required String styleScaleId,
}) => [
  Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['key']),
  xField('x', fieldName: '位置', scale: _xScale),
  Encoder.of(
    dim: Dim.y,
    fieldName: '能量',
    scale: _yScale,
    accessor: (row, _) => rangedY ? [0.0, row['y'] as double] : row['y'],
  ),
  Encoder.of(dim: Dim.series, accessor: (row, _) => row['waveKey']),
  Encoder.of(
    dim: Dim.style,
    accessor: (row, _) => row['waveKey'],
    scale: styleScale,
    scaleId: styleScaleId,
  ),
];

List<Encoder<Map<String, Object?>>> _pointEncoders() => [
  Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['key']),
  xField('x', scale: _xScale),
  yField('y', scale: _yScale),
  Encoder.of(dim: Dim.width, accessor: (row, _) => row['energy'], scale: _sizeScale),
  Encoder.of(dim: Dim.height, accessor: (row, _) => row['energy'], scale: _sizeScale),
];

List<Map<String, Object?>> _pointsOf(List<Map<String, Object?>> rows) {
  return rows.where((row) => (row['energy'] as double) > _energyThreshold).toList();
}

List<Map<String, Object?>> _generateWaveFrame(int frame) {
  final time = frame * 0.05;
  final rows = <Map<String, Object?>>[];
  for (var waveIndex = 0; waveIndex < _waveCount; waveIndex++) {
    // 每条波浪错开相位，并按序号衰减振幅、抬高基线
    final wavePhase = waveIndex * math.pi * 0.4;
    final decay = math.exp(-waveIndex * 0.15);
    for (var i = 0; i < _pointCount; i++) {
      final x = i / _pointCount * 100;
      final amplitude = _waveAmplitude(x, time + wavePhase);
      final y = amplitude * decay + waveIndex * 20;
      rows.add(<String, Object?>{
        'key': 'wave-$waveIndex-$i',
        'x': x,
        'y': y,
        'wave': waveIndex,
        'waveKey': 'wave-$waveIndex',
        'energy': amplitude.abs() / 30,
      });
    }
  }
  return rows;
}

double _waveAmplitude(double x, double t) {
  final wave1 = math.sin(x * 0.1 + t * 2) * 15;
  final wave2 = math.sin(x * 0.15 - t * 1.5) * 10;
  final wave3 = math.sin(x * 0.08 + t * 2.5) * 8;
  return wave1 + wave2 + wave3;
}

/// 在逐帧采样点上统计整段动画的 y 值域，保证折线不会越过画布被裁平
({double min, double max}) _measureWaveBounds() {
  var min = double.infinity;
  var max = -double.infinity;
  for (var frame = 0; frame < _frameCount; frame++) {
    final time = frame * 0.05;
    for (var waveIndex = 0; waveIndex < _waveCount; waveIndex++) {
      final decay = math.exp(-waveIndex * 0.15);
      final baseline = waveIndex * 20.0;
      for (var i = 0; i < _pointCount; i++) {
        final y =
            _waveAmplitude(i / _pointCount * 100, time + waveIndex * math.pi * 0.4) * decay +
            baseline;
        min = math.min(min, y);
        max = math.max(max, y);
      }
    }
  }
  return (min: min, max: max);
}

String _waveId(Map<String, Object?> row) => row['key'] as String;
