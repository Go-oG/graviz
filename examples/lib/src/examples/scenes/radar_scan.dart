import 'dart:math' as math;

import '../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Align, Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../source_code.g.dart';
import 'scene_support.dart';

const _targetCount = 15;
const _frameCount = 120;
const _sweepTurns = 3;
const _trailCount = 14;
const _trailStep = 2.0;
const _wakeAngle = 80.0;
const _frameDuration = Duration(milliseconds: 33);
const _animationDuration = Duration(milliseconds: 40);
const _backgroundColor = Color(0xff0a0e1a);
const _scanColor = Color(0xff00ff88);
const _controlColor = Color(0xffdbeafe);
const _targetMarkId = 'radar-targets';
const _targetColors = {
  'safe': Color(0xff52c41a),
  'unknown': Color(0xfffaad14),
  'threat': Color(0xffff4d4f),
};
const _targetLabels = {'safe': '✅ 安全目标', 'unknown': '❓ 未知目标', 'threat': '⚠️ 威胁目标'};
const _angleScale = ScaleSpec(
  type: ScaleType.linear,
  domains: [0, 360],
  start0: false,
  nice: false,
);
const _distanceScale = ScaleSpec(
  type: ScaleType.linear,
  domains: [0, 100],
  start0: false,
  nice: false,
);
const _sizeScale = ScaleSpec(
  type: ScaleType.linear,
  domains: [0, 18],
  ranges: [0, 18],
  start0: false,
  nice: false,
);
const _sweepAnimation = AnimationSpec(
  enter: AnimData(animation: FadeInAnimation(), duration: _animationDuration, threshold: -1),
  update: AnimData(animation: MorphAnimation(), duration: _animationDuration, threshold: -1),
  exit: AnimData(animation: FadeOutAnimation(), duration: _animationDuration, threshold: -1),
);

final _targets = _createTargets();
final _gridRows = _createGridRows();
final _frames = List.generate(_frameCount, _generateRadarFrame);

final radarScanExample = ExampleItem.of(
  '雷达扫描效果',
  'assets/previews/scenes/radar_scan.gif',
  sourceCode: exampleSources['scenes/radar_scan.dart']!,
  builder: (_) => const _RadarScanExample(),
);

class _RadarTarget {
  final int id;
  final double angle;
  final double distance;
  final String type;
  final double strength;

  const _RadarTarget({
    required this.id,
    required this.angle,
    required this.distance,
    required this.type,
    required this.strength,
  });
}

class _RadarScanExample extends StatefulWidget {
  const _RadarScanExample();

  @override
  State<_RadarScanExample> createState() => _RadarScanExampleState();
}

class _RadarScanExampleState extends SceneExampleState<_RadarScanExample> {
  late final DataProvider<Map<String, Object?>> _gridProvider;
  late final DataProvider<Map<String, Object?>> _sweepProvider;
  late final DataProvider<Map<String, Object?>> _targetProvider;

  @override
  int get frameCount => _frameCount;

  @override
  Duration get frameDuration => _frameDuration;

  @override
  ChartOption createChartOption() {
    _gridProvider = createProvider(_gridRows, idGetter: _rowId);
    _sweepProvider = createProvider(_frames.first.sweep, idGetter: _rowId);
    _targetProvider = createProvider(_frames.first.targets, idGetter: _rowId);
    return _buildRadarOption(_gridProvider, _sweepProvider, _targetProvider);
  }

  @override
  void updateFrame(int frame) {
    _sweepProvider.setData(_frames[frame].sweep);
    _targetProvider.setData(_frames[frame].targets);
  }

  @override
  Widget build(BuildContext context) {
    return SceneLayout(
      chart: chart,
      backgroundColor: _backgroundColor,
      square: true,
      controls: buildControls(
        color: _controlColor,
        activeColor: _scanColor,
        inactiveColor: const Color(0xff263047),
        labelWidth: 68,
      ),
    );
  }
}

ChartOption _buildRadarOption(
  DataProvider<Map<String, Object?>> gridProvider,
  DataProvider<Map<String, Object?>> sweepProvider,
  DataProvider<Map<String, Object?>> targetProvider,
) {
  return ChartOption(
    theme: ChartTheme.dark.copyWith(background: _backgroundColor, plotBackground: _backgroundColor),
    padding: EdgeInsets.zero,
    legend: const Legend(show: false),
    coord: [
      Polar(
        background: _backgroundColor,
        padding: const EdgeInsets.all(8),
        axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
      ),
    ],
    marks: [
      // 固定网格（刻度环、方位辐条、中心点）使用独立数据源，不参与逐帧动画
      PointMark<Map<String, Object?>>(
        dataProvider: gridProvider,
        animation: AnimationSpec.none,
        encoders: [
          ..._polarEncoders(),
          ..._dotSizeEncoders((row) {
            return switch (row['kind']) {
              'rim' => 2.6,
              'center' => 3.6,
              'spoke' => 1.4,
              _ => 2.0,
            };
          }),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) {
              final alpha = switch (row['kind']) {
                'rim' => 0.45,
                'center' => 0.9,
                'spoke' => 0.1,
                _ => 0.18,
              };
              return PaintStyle.fill(fillColor: _scanColor.withValues(alpha: alpha));
            },
          ),
        ],
      ),
      // 扫描光束：前缘最亮，向后拖出渐隐的尾迹
      PointMark<Map<String, Object?>>(
        dataProvider: sweepProvider,
        animation: _sweepAnimation,
        encoders: [
          ..._polarEncoders(),
          ..._dotSizeEncoders((row) => row['size'] as double),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) =>
                PaintStyle.fill(fillColor: _scanColor.withValues(alpha: row['alpha'] as double)),
          ),
        ],
      ),
      PointMark<Map<String, Object?>>(
        id: _targetMarkId,
        dataProvider: targetProvider,
        animation: _sweepAnimation,
        encoders: [
          ..._polarEncoders(),
          ..._dotSizeEncoders((row) => row['size'] as double),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) {
              final color = _targetColors[row['targetType']]!;
              final alpha = row['alpha'] as double;
              return PaintStyle(
                fillColor: color.withValues(alpha: 0.95 * alpha),
                strokeColor: color.withValues(alpha: 0.5 * alpha),
                strokeWidth: 1.5,
              );
            },
          ),
        ],
      ),
    ],
    toolTip: sceneTooltip(
      dark: true,
      describe: (row) {
        return (
          title: _targetLabels[row['targetType']] ?? '目标',
          desc: [
            '方位：${(row['angle'] as double).toStringAsFixed(0)}°',
            '距离：${(row['distance'] as double).toStringAsFixed(0)} km',
            '信号强度：${((row['strength'] as double) * 100).toStringAsFixed(0)}%',
          ].join('\n'),
          value: row['distance'],
        );
      },
    ),
    interactions: [SceneMarkTooltipInteraction(_targetMarkId)],
  );
}

List<Encoder<Map<String, Object?>>> _polarEncoders() => [
  Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['key']),
  Encoder.of(dim: Dim.x, accessor: (row, _) => row['angle'], scale: _angleScale),
  Encoder.of(dim: Dim.y, accessor: (row, _) => row['distance'], scale: _distanceScale),
];

List<Encoder<Map<String, Object?>>> _dotSizeEncoders(
  double Function(Map<String, Object?> row) sizeOf,
) => [
  Encoder.of(dim: Dim.width, accessor: (row, _) => sizeOf(row), scale: _sizeScale),
  Encoder.of(dim: Dim.height, accessor: (row, _) => sizeOf(row), scale: _sizeScale),
];

List<_RadarTarget> _createTargets() {
  final random = math.Random(42);
  return List.generate(_targetCount, (index) {
    final roll = random.nextDouble();
    return _RadarTarget(
      id: index,
      angle: random.nextDouble() * 360,
      distance: 18 + random.nextDouble() * 74,
      type: roll > 0.72
          ? 'threat'
          : roll > 0.38
          ? 'unknown'
          : 'safe',
      strength: 0.35 + random.nextDouble() * 0.65,
    );
  });
}

List<Map<String, Object?>> _createGridRows() {
  final rows = <Map<String, Object?>>[
    {'key': 'center', 'angle': 0.0, 'distance': 0.0, 'kind': 'center'},
  ];
  // 刻度环按 5° 采样成点，形成断续的同心圆
  for (var ring = 1; ring <= 5; ring++) {
    final radius = ring * 20.0;
    final kind = ring == 5 ? 'rim' : 'ring';
    for (var angle = 0; angle < 360; angle += 5) {
      rows.add({
        'key': 'ring-$ring-$angle',
        'angle': angle.toDouble(),
        'distance': radius,
        'kind': kind,
      });
    }
  }
  // 方位辐条同样用点采样，避免极坐标下绘制直线的额外标记
  for (var spoke = 0; spoke < 12; spoke++) {
    for (var distance = 8; distance < 100; distance += 8) {
      rows.add({
        'key': 'spoke-$spoke-$distance',
        'angle': spoke * 30.0,
        'distance': distance.toDouble(),
        'kind': 'spoke',
      });
    }
  }
  return rows;
}

({List<Map<String, Object?>> sweep, List<Map<String, Object?>> targets}) _generateRadarFrame(
  int frame,
) {
  // 每帧旋转 9°，120 帧恰好转满 3 圈，循环边界不会跳变
  final sweepAngle = (frame * 360.0 * _sweepTurns / _frameCount) % 360;
  final sweep = <Map<String, Object?>>[];

  for (var trail = 0; trail < _trailCount; trail++) {
    final angle = (sweepAngle - trail * _trailStep) % 360;
    final trailAlpha = trail == 0 ? 1.0 : 0.6 * math.pow(1 - trail / _trailCount, 1.2).toDouble();
    // 前缘采样更密，尾迹可以稀疏一些
    final step = trail == 0 ? 2.0 : 6.0;
    for (var distance = 0.0; distance <= 100; distance += step) {
      final radialAlpha = 1 - distance / 125;
      sweep.add({
        'key': 'sweep-$trail-${distance.round()}',
        'angle': angle,
        'distance': distance,
        'alpha': trailAlpha * radialAlpha,
        'size': trail == 0 ? 3.0 : 1.8,
      });
    }
  }

  final targets = <Map<String, Object?>>[];
  for (final target in _targets) {
    // 只保留扫描线刚刚扫过、仍有余晖的目标，随角度差线性衰减
    final behind = (sweepAngle - target.angle) % 360;
    if (behind >= _wakeAngle) {
      continue;
    }
    final fade = 1 - behind / _wakeAngle;
    final pulse = 0.72 + 0.28 * math.sin(frame * 0.32 + target.id * 1.7);
    final alpha = fade * pulse;
    final size = (5.5 + target.strength * 9.5) * (0.75 + pulse * 0.4) * (0.55 + fade * 0.45);
    targets.add({
      'key': 'target-${target.id}',
      'angle': target.angle,
      'distance': target.distance,
      'targetType': target.type,
      'strength': target.strength,
      'alpha': alpha,
      'size': size,
    });
  }
  return (sweep: sweep, targets: targets);
}

String _rowId(Map<String, Object?> row) => row['key'] as String;
