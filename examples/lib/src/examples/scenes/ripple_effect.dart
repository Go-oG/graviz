import 'dart:math' as math;

import '../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../source_code.g.dart';
import 'scene_support.dart';

const _frameCount = 80;
const _lifespan = 40;
const _maxRadius = 15.0;
const _frameDuration = Duration(milliseconds: 33);
const _animationDuration = Duration(milliseconds: 40);
const _accentColor = Color(0xff1890ff);
const _ringColors = [Color(0xff1890ff), Color(0xff52c41a), Color(0xfffaad14)];
const _positionScale = ScaleSpec(type: ScaleType.linear, domains: [0, 100], nice: false);
const _sizeScale = ScaleSpec(
  type: ScaleType.linear,
  domains: [1, 8],
  ranges: [1, 16],
  start0: false,
  nice: false,
);
const _rippleAnimation = AnimationSpec(
  enter: AnimData(animation: FadeInAnimation(), duration: _animationDuration, threshold: -1),
  update: AnimData(animation: MorphAnimation(), duration: _animationDuration, threshold: -1),
  exit: AnimData(animation: FadeOutAnimation(), duration: _animationDuration, threshold: -1),
);
const _ripples = [
  _Ripple(20, 30, 0),
  _Ripple(50, 50, 10),
  _Ripple(35, 70, 20),
  _Ripple(70, 40, 30),
  _Ripple(60, 80, 40),
  _Ripple(25, 55, 50),
  _Ripple(80, 65, 60),
  _Ripple(45, 25, 70),
];

final _gridPoints = <Map<String, Object?>>[
  for (var x = 0; x < 100; x += 5)
    for (var y = 0; y < 100; y += 5) {'key': 'grid-$x-$y', 'x': x, 'y': y},
];
final _frames = List.generate(
  _frameCount,
  (frame) => <Map<String, Object?>>[for (final ripple in _ripples) ...ripple.pointsAt(frame)],
);

final rippleEffectExample = ExampleItem.of(
  '粒子涟漪效果',
  'assets/previews/scenes/ripple_effect.gif',
  sourceCode: exampleSources['scenes/ripple_effect.dart']!,
  builder: (_) => const _RippleEffectExample(),
);

class _Ripple {
  final double x;
  final double y;
  final int startFrame;

  const _Ripple(this.x, this.y, this.startFrame);

  List<Map<String, Object?>> pointsAt(int frame) {
    final age = frame - startFrame;
    if (age < 0 || age > _lifespan) return const [];

    final progress = age / _lifespan;
    final radius = progress * _maxRadius;
    final opacity = 1 - progress;
    final points = <Map<String, Object?>>[];

    // 三圈同心波纹，外圈先出现；半径越大采样点越多，保持珠状圆环的疏密感
    for (var ring = 0; ring < 3; ring++) {
      final ringRadius = radius - ring * 3;
      if (ringRadius <= 0) continue;

      final count = math.max(8, (ringRadius * 4).floor());
      for (var index = 0; index < count; index++) {
        final angle = index / count * math.pi * 2;
        points.add({
          'key': '$startFrame-$ring-$index',
          'x': x + math.cos(angle) * ringRadius,
          'y': y + math.sin(angle) * ringRadius,
          'size': math.max(1.0, (1 - progress) * 8 - ring * 2),
          'alpha': opacity * (1 - ring * 0.3),
          'ring': ring,
        });
      }
    }
    return points;
  }
}

class _RippleEffectExample extends StatefulWidget {
  const _RippleEffectExample();

  @override
  State<_RippleEffectExample> createState() => _RippleEffectExampleState();
}

class _RippleEffectExampleState extends SceneExampleState<_RippleEffectExample> {
  late final DataProvider<Map<String, Object?>> _gridProvider;
  late final DataProvider<Map<String, Object?>> _provider;

  @override
  int get frameCount => _frameCount;

  @override
  Duration get frameDuration => _frameDuration;

  @override
  ChartOption createChartOption() {
    _gridProvider = createProvider(_gridPoints, idGetter: _particleId);
    _provider = createProvider(_frames.first, idGetter: _particleId);
    return _buildRippleOption(_gridProvider, _provider);
  }

  @override
  void updateFrame(int frame) {
    _provider.setData(_frames[frame]);
  }

  @override
  Widget build(BuildContext context) {
    return SceneLayout(
      chart: chart,
      backgroundColor: const Color(0xffffffff),
      square: true,
      controls: buildControls(activeColor: _accentColor),
    );
  }
}

ChartOption _buildRippleOption(
  DataProvider<Map<String, Object?>> gridProvider,
  DataProvider<Map<String, Object?>> provider,
) {
  return ChartOption(
    padding: const EdgeInsets.all(8),
    coord: [
      Cartesian(
        padding: EdgeInsets.zero,
        axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
      ),
    ],
    legend: const Legend(show: false),
    toolTip: null,
    interactions: const [],
    marks: [
      // 静态水面使用独立数据源，不参与粒子的逐帧动画
      PointMark<Map<String, Object?>>(
        dataProvider: gridProvider,
        animation: AnimationSpec.none,
        encoders: [
          xField('x', scale: _positionScale),
          yField('y', scale: _positionScale),
          Encoder.valueOf(dim: Dim.width, value: 2.2),
          Encoder.valueOf(dim: Dim.height, value: 2.2),
          Encoder.valueOf(
            dim: Dim.style,
            value: PaintStyle.fill(fillColor: Color(0x8cd9d9d9)),
          ),
        ],
      ),
      PointMark<Map<String, Object?>>(
        dataProvider: provider,
        defaultShape: ShapeSpec.circle,
        encoders: [
          Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['key']),
          xField('x', scale: _positionScale),
          yField('y', scale: _positionScale),
          Encoder.of(dim: Dim.width, accessor: (row, _) => row['size'], scale: _sizeScale),
          Encoder.of(dim: Dim.height, accessor: (row, _) => row['size'], scale: _sizeScale),
          Encoder.of(
            dim: Dim.style,
            // 颜色与透明度按行直接计算；若交给离散样式比例尺，数值型 ring 会被当作连续域插值成调色板颜色
            accessor: (row, _) {
              final color = _ringColors[row['ring'] as int];
              return PaintStyle.fill(fillColor: color.withValues(alpha: row['alpha'] as double));
            },
          ),
        ],
        animation: _rippleAnimation,
      ),
    ],
  );
}

String _particleId(Map<String, Object?> row) => row['key'] as String;
