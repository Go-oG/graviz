import 'dart:math' as math;

import '../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Align, Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../source_code.g.dart';
import 'scene_support.dart';

const _starCount = 80;
const _frameCount = 120;
const _frameDuration = Duration(milliseconds: 40);
const _animationDuration = Duration(milliseconds: 36);
const _backgroundColor = Color(0xff0a0e27);
const _controlColor = Color(0xffdbeafe);
const _pointMarkId = 'starry-sky-points';
const _starColor = Color(0xffffffff);
const _meteorColor = Color(0xfffaad14);
const _positionScale = ScaleSpec(
  type: ScaleType.linear,
  domains: [0, 100],
  start0: false,
  nice: false,
);
const _sizeScale = ScaleSpec(
  type: ScaleType.linear,
  domains: [0.4, 3.0],
  ranges: [2, 20],
  start0: false,
  nice: false,
);
const _pointAnimation = AnimationSpec(
  enter: AnimData(animation: FadeInAnimation(), duration: _animationDuration, threshold: -1),
  update: AnimData(animation: MorphAnimation(), duration: _animationDuration, threshold: -1),
  exit: AnimData(animation: FadeOutAnimation(), duration: _animationDuration, threshold: -1),
);

final _stars = _createStars();
final _meteors = _createMeteors();

class _Star {
  final double x;
  final double y;
  final double baseSize;
  final double phase;
  final double speed;

  const _Star({
    required this.x,
    required this.y,
    required this.baseSize,
    required this.phase,
    required this.speed,
  });
}

class _Meteor {
  final double startX;
  final double startY;
  final double angle;
  final double speed;
  final int startFrame;
  final double lifespan;

  const _Meteor({
    required this.startX,
    required this.startY,
    required this.angle,
    required this.speed,
    required this.startFrame,
    required this.lifespan,
  });
}

final starrySkyExample = ExampleItem.of(
  '星空粒子系统',
  'assets/previews/scenes/starry_sky.gif',
  sourceCode: exampleSources['scenes/starry_sky.dart']!,
  builder: (_) => const _StarrySkyExample(),
);

class _StarrySkyExample extends StatefulWidget {
  const _StarrySkyExample();

  @override
  State<_StarrySkyExample> createState() => _StarrySkyExampleState();
}

class _StarrySkyExampleState extends SceneExampleState<_StarrySkyExample> {
  late final DataProvider<Map<String, Object?>> _provider;

  @override
  int get frameCount => _frameCount;

  @override
  Duration get frameDuration => _frameDuration;

  @override
  ChartOption createChartOption() {
    _provider = createProvider(_generateSkyFrame(0), idGetter: _skyId);
    return _buildSkyOption(_provider);
  }

  @override
  void updateFrame(int frame) {
    _provider.setData(_generateSkyFrame(frame));
  }

  @override
  Widget build(BuildContext context) {
    return SceneLayout(
      chart: chart,
      backgroundColor: _backgroundColor,
      controls: buildControls(
        color: _controlColor,
        activeColor: _meteorColor,
        inactiveColor: const Color(0xff263047),
        labelWidth: 68,
      ),
    );
  }
}

ChartOption _buildSkyOption(DataProvider<Map<String, Object?>> provider) {
  return ChartOption(
    theme: ChartTheme.dark.copyWith(background: _backgroundColor, plotBackground: _backgroundColor),
    padding: EdgeInsets.zero,
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        padding: EdgeInsets.zero,
        background: _backgroundColor,
        axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
      ),
    ],
    marks: [
      PointMark<Map<String, Object?>>(
        id: _pointMarkId,
        dataProvider: provider,
        animation: _pointAnimation,
        encoders: [
          Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['key']),
          xField('x', fieldName: '位置', scale: _positionScale),
          yField('y', fieldName: '位置', scale: _positionScale),
          Encoder.of(dim: Dim.width, accessor: (row, _) => row['size'], scale: _sizeScale),
          Encoder.of(dim: Dim.height, accessor: (row, _) => row['size'], scale: _sizeScale),
          Encoder.of(
            dim: Dim.style,
            // 亮度逐帧变化，样式按行直接计算，而不是按类型使用离散比例尺
            accessor: (row, _) {
              final brightness = row['brightness'] as double;
              if (row['type'] == 'star') {
                return PaintStyle.fill(
                  fillColor: _starColor.withValues(alpha: 0.6 + brightness * 0.4),
                );
              }
              return PaintStyle(
                fillColor: _meteorColor.withValues(alpha: brightness),
                strokeColor: _meteorColor.withValues(alpha: brightness * 0.5),
                strokeWidth: 1,
              );
            },
          ),
        ],
      ),
    ],
    toolTip: sceneTooltip(
      dark: true,
      describe: (row) {
        final brightness = row['brightness'] as double;
        return (
          title: row['type'] == 'star' ? '⭐ 星星' : '☄️ 流星',
          desc: [
            '位置：(${(row['x'] as double).toStringAsFixed(1)}, ${(row['y'] as double).toStringAsFixed(1)})',
            '亮度：${(brightness * 100).toStringAsFixed(0)}%',
          ].join('\n'),
          value: brightness,
        );
      },
    ),
    interactions: [SceneMarkTooltipInteraction(_pointMarkId)],
  );
}

List<_Star> _createStars() {
  final random = math.Random(7);
  return List.generate(
    _starCount,
    (_) => _Star(
      x: random.nextDouble() * 100,
      y: random.nextDouble() * 100,
      baseSize: 0.5 + random.nextDouble() * 2,
      phase: random.nextDouble() * math.pi * 2,
      speed: 0.05 + random.nextDouble() * 0.1,
    ),
  );
}

List<_Meteor> _createMeteors() {
  final random = math.Random(11);
  return [
    for (final startFrame in [0, 40, 80])
      _Meteor(
        startX: random.nextDouble() * 100,
        startY: random.nextDouble() * 50,
        angle: math.pi / 4 + (random.nextDouble() - 0.5) * math.pi / 6,
        speed: 3 + random.nextDouble() * 2,
        startFrame: startFrame,
        lifespan: 30 + random.nextDouble() * 20,
      ),
  ];
}

List<Map<String, Object?>> _generateSkyFrame(int frame) {
  return [
    for (var index = 0; index < _stars.length; index++) _starRow(_stars[index], index, frame),
    for (final meteor in _meteors) ..._meteorRows(meteor, frame),
  ];
}

Map<String, Object?> _starRow(_Star star, int index, int frame) {
  // 亮度按各自相位与速度正弦闪烁，尺寸同步轻微起伏
  final brightness = 0.5 + 0.5 * math.sin(frame * star.speed + star.phase);
  return <String, Object?>{
    'key': 'star-$index',
    'x': star.x,
    'y': star.y,
    'size': star.baseSize * (0.8 + brightness * 0.4),
    'brightness': brightness,
    'type': 'star',
  };
}

Iterable<Map<String, Object?>> _meteorRows(_Meteor meteor, int frame) sync* {
  final age = frame - meteor.startFrame;
  if (age < 0 || age > meteor.lifespan) {
    return;
  }
  final progress = age / meteor.lifespan;
  final distance = meteor.speed * age;
  const trailLength = 10;
  for (var i = 0; i < trailLength; i++) {
    // 尾迹沿飞行方向向后采样，越靠后越暗、越小
    final offset = i * 0.5;
    final x = meteor.startX + math.cos(meteor.angle) * (distance - offset);
    final y = meteor.startY + math.sin(meteor.angle) * (distance - offset);
    if (x < -10 || x > 110 || y < -10 || y > 110) {
      continue;
    }
    final brightness = (1 - progress) * (1 - i / trailLength);
    final size = math.max(0.5, (3 - i * 0.2) * (1 - progress * 0.5));
    yield <String, Object?>{
      'key': '${meteor.startFrame}-$i',
      'x': x,
      'y': y,
      'size': size,
      'brightness': brightness,
      'type': 'meteor',
    };
  }
}

String _skyId(Map<String, Object?> row) => row['key'] as String;
