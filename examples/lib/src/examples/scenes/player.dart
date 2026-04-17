import 'dart:math' as math;

import '../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../source_code.g.dart';
import 'scene_support.dart';

const _bands = 32;
const _frameCount = 120;
const _frameDuration = Duration(milliseconds: 200);
const _energyLevels = {
  'low': (label: '低', color: Color(0xff1890ff)),
  'medium': (label: '中', color: Color(0xff52c41a)),
  'high': (label: '高', color: Color(0xffff4d4f)),
};

// 提前生成全部帧，播放时只更新数据，复用图表配置和频段标识
final _frames = _generateFrames();

final _legend = SceneLegend(
  items: [
    for (final level in _energyLevels.values)
      SceneLegendItem(
        label: level.label,
        color: level.color,
        borderRadius: BorderRadius.circular(2),
      ),
  ],
);

final playerExample = ExampleItem.of(
  '音频播放器可视化',
  'assets/previews/scenes/player.gif',
  sourceCode: exampleSources['scenes/player.dart']!,
  builder: (_) => const _PlayerExample(),
);

class _PlayerExample extends StatefulWidget {
  const _PlayerExample();

  @override
  State<_PlayerExample> createState() => _PlayerExampleState();
}

class _PlayerExampleState extends SceneExampleState<_PlayerExample> {
  late final DataProvider<Map<String, Object?>> _provider;

  @override
  int get frameCount => _frameCount;

  @override
  Duration get frameDuration => _frameDuration;

  @override
  ChartOption createChartOption() {
    _provider = createProvider(_frames.first, idGetter: _bandId);
    return _buildPlayerOption(_provider);
  }

  @override
  void updateFrame(int frame) {
    _provider.setData(_frames[frame]);
  }

  @override
  Widget build(BuildContext context) {
    return SceneLayout(chart: chart, legend: _legend, controls: buildControls());
  }
}

ChartOption _buildPlayerOption(DataProvider<Map<String, Object?>> provider) {
  return ChartOption(
    padding: const EdgeInsets.all(16),
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            title: const AxisTitle('频段'),
            label: AxisLabel(
              interval: 0,
              formatter: (value) => value is num && value % 4 == 0 ? '$value' : '',
            ),
          ),
          AxisSpec.ofY(title: const AxisTitle.ofY('振幅 (dB)')),
        ],
      ),
    ],
    // 自动图例会随当前帧的系列增减和重排，改由固定组件显示全部能量等级
    legend: const Legend(show: false),
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: provider,
        corner: const Corner.all(4),
        encoders: [
          // 对应 G2 的 key 编码，能量等级变化时仍然追踪同一频段
          Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['band']),
          xField(
            'band',
            fieldName: '频段',
            scale: ScaleSpec(
              type: ScaleType.band,
              domains: List.generate(_bands, (index) => index),
              innerPadding: 0.2,
            ),
          ),
          yField(
            'amplitude',
            fieldName: '振幅 (dB)',
            scale: const ScaleSpec(type: ScaleType.linear, domains: [0, 100], nice: false),
          ),
          styleField(
            'energy',
            scale: ScaleSpec(
              type: ScaleType.ordinal,
              domains: _energyLevels.keys.toList(),
              ranges: [
                for (final level in _energyLevels.values) PaintStyle.fill(fillColor: level.color),
              ],
            ),
          ),
        ],
        animation: const AnimationSpec(
          enter: null,
          update: AnimData(animation: MorphAnimation(), duration: _frameDuration),
          exit: null,
        ),
      ),
    ],
    toolTip: sceneTooltip(
      title: '频段详情',
      describe: (row) {
        final amplitude = row['amplitude'] as double;
        return (
          title: '频段 ${row['band']}',
          desc:
              '频率：${row['frequency']}\n振幅：${amplitude.toStringAsFixed(1)} dB\n能量：${_energyLevels[row['energy']]?.label}',
          value: amplitude,
        );
      },
    ),
    interactions: [ElementHighlight(), TooltipInteraction()],
  );
}

List<List<Map<String, Object?>>> _generateFrames() {
  final random = math.Random(42);
  return List.generate(_frameCount, (frame) {
    final time = frame * 0.1;
    return List.generate(_bands, (band) {
      final bassWave = math.sin(time * 2 + band * 0.2) * 0.3;
      final midWave = math.sin(time * 4 + band * 0.4) * 0.4;
      final highWave = math.sin(time * 8 + band * 0.6) * 0.3;
      final pulse = random.nextDouble() > 0.85 ? random.nextDouble() * 0.5 : 0.0;
      final amplitude =
          ((bassWave + midWave + highWave + pulse) * 50 + 30 + random.nextDouble() * 10)
              .clamp(0.0, 100.0)
              .toDouble();
      return <String, Object?>{
        'band': band,
        'frequency': '${(band / _bands * 10000).toStringAsFixed(0)}Hz',
        'amplitude': amplitude,
        'energy': amplitude > 70 ? 'high' : (amplitude > 45 ? 'medium' : 'low'),
      };
    });
  });
}

String _bandId(Map<String, Object?> row) => '${row['band']}';
