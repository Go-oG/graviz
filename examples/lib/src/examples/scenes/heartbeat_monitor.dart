import 'dart:math' as math;

import '../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart' hide Stack;

import '../source_code.g.dart';
import 'scene_support.dart';

const _pointCount = 150;
const _frameCount = 120;
const _sampleRate = 50;
// 50Hz 采样每 100ms 推进五个点，保持显示心率与滚动时间一致
const _samplesPerFrame = 5;
const _frameDuration = Duration(milliseconds: 100);
const _animationDuration = Duration(milliseconds: 80);
const _statusStyles = {
  'normal': (label: '基线', color: Color(0xff52c41a)),
  'active': (label: '活跃', color: Color(0xff1890ff)),
  'peak': (label: '峰值', color: Color(0xffff4d4f)),
};
const _gridLine = SplitLine(
  s1: PaintStyle.stroke(strokeColor: Color(0xffe5efe5)),
  s2: PaintStyle.stroke(strokeColor: Color(0xffe5efe5)),
);

final heartbeatMonitorExample = ExampleItem.of(
  '心率监测仪',
  'assets/previews/scenes/heartbeat_monitor.gif',
  sourceCode: exampleSources['scenes/heartbeat_monitor.dart']!,
  builder: (_) => const _HeartbeatMonitorExample(),
);

class _HeartbeatMonitorExample extends StatefulWidget {
  const _HeartbeatMonitorExample();

  @override
  State<_HeartbeatMonitorExample> createState() => _HeartbeatMonitorExampleState();
}

class _HeartbeatMonitorExampleState extends SceneExampleState<_HeartbeatMonitorExample> {
  late math.Random _random;
  late final List<Map<String, Object?>> _points;
  late final DataProvider<Map<String, Object?>> _provider;
  int _sampleIndex = 0;
  double _beatPhase = 0;
  double _heartRate = 75;

  @override
  int get frameCount => _frameCount;

  @override
  Duration get frameDuration => _frameDuration;

  @override
  ChartOption createChartOption() {
    _random = math.Random(42);
    _points = List.generate(_pointCount, (_) => _nextPoint(_heartRate));
    _provider = createProvider(_segmentsOf(_points), idGetter: _pointId);
    return _buildHeartbeatOption(_provider);
  }

  @override
  void updateFrame(int frame) {
    final heartRate = _heartRateAt(frame);
    // 只替换窗口边缘的采样点，保留已有波形和噪声，避免整段心电图闪动
    _points.removeRange(0, _samplesPerFrame);
    _points.addAll(List.generate(_samplesPerFrame, (_) => _nextPoint(heartRate)));
    _provider.setData(_segmentsOf(_points));
    _heartRate = heartRate;
  }

  Map<String, Object?> _nextPoint(double heartRate) {
    final value = _ecgValue(_beatPhase) + (_random.nextDouble() - 0.5) * 0.02;
    final point = <String, Object?>{
      'key': _sampleIndex,
      'time': _sampleIndex / _sampleRate,
      'value': value,
      'status': _statusOf(value.abs()),
    };
    _sampleIndex++;
    // 累积心跳相位，心率变化和播放周期切换时都保持波形连续
    _beatPhase = (_beatPhase + heartRate / (60 * _sampleRate)) % 1;
    return point;
  }

  @override
  void reset() {
    _random = math.Random(42);
    _sampleIndex = 0;
    _beatPhase = 0;
    _heartRate = 75;
    _points
      ..clear()
      ..addAll(List.generate(_pointCount, (_) => _nextPoint(_heartRate)));
    _provider.setData(_segmentsOf(_points));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: chart),
              Positioned(
                right: 24,
                top: 12,
                child: IgnorePointer(
                  child: AnimatedDefaultTextStyle(
                    duration: _animationDuration,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: _heartRate > 85
                          ? _statusStyles['peak']!.color
                          : _statusStyles['normal']!.color,
                    ),
                    child: Text('心率：${_heartRate.round()} BPM'),
                  ),
                ),
              ),
            ],
          ),
        ),
        buildControls(
          status: Row(
            children: [
              const Expanded(child: Text('模拟心电图')),
              Text(frameLabel),
            ],
          ),
        ),
      ],
    );
  }
}

ChartOption _buildHeartbeatOption(DataProvider<Map<String, Object?>> provider) {
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(16, 56, 16, 12),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            title: const AxisTitle('时间 (s)'),
            splitLine: _gridLine,
            label: AxisLabel(formatter: (value) => value is num ? value.toStringAsFixed(1) : ''),
          ),
          const AxisSpec.ofY(title: AxisTitle.ofY('电压 (mV)'), splitLine: _gridLine),
        ],
      ),
    ],
    marks: [
      LinkMark<Map<String, Object?>>(
        dataProvider: provider,
        encoders: [
          Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['key']),
          // 按相邻采样点连接线段，确保状态颜色在形变动画中也能正确保留
          xFields(
            ['time', 'nextTime'],
            fieldName: '时间 (s)',
            scale: const ScaleSpec(
              type: ScaleType.linear,
              start0: false,
              nice: false,
              splitCount: 6,
            ),
          ),
          yFields(
            ['value', 'nextValue'],
            fieldName: '电压 (mV)',
            scale: const ScaleSpec(type: ScaleType.linear, domains: [-0.5, 1.2], nice: false),
          ),
          Encoder.valueOf(dim: Dim.series, value: 'ecg'),
          styleField(
            'status',
            scale: ScaleSpec(
              type: ScaleType.ordinal,
              domains: _statusStyles.keys.toList(),
              ranges: [
                for (final status in _statusStyles.values)
                  PaintStyle.stroke(
                    strokeColor: status.color,
                    strokeWidth: 2,
                    strokeCap: StrokeCap.round,
                  ),
              ],
            ),
          ),
        ],
        animation: const AnimationSpec(
          enter: null,
          update: AnimData(
            animation: MorphAnimation(),
            duration: _animationDuration,
            threshold: -1,
          ),
          exit: null,
        ),
      ),
    ],
    toolTip: sceneTooltip(
      title: '心电采样',
      itemSpacing: 0,
      describe: (row) {
        final time = row['time'] as double;
        final value = row['value'] as double;
        return (
          title: '时间：${time.toStringAsFixed(2)} s',
          desc: '电压：${value.toStringAsFixed(3)} mV\n状态：${_statusStyles[row['status']]?.label}',
          value: value,
        );
      },
    ),
    interactions: [TooltipInteraction(crosshairsX: true)],
  );
}

List<Map<String, Object?>> _segmentsOf(List<Map<String, Object?>> points) {
  return [
    for (var index = 0; index < points.length - 1; index++)
      {
        ...points[index],
        'nextTime': points[index + 1]['time'],
        'nextValue': points[index + 1]['value'],
        'status': _statusOf(
          math.max(
            (points[index]['value'] as double).abs(),
            (points[index + 1]['value'] as double).abs(),
          ),
        ),
      },
  ];
}

double _heartRateAt(int frame) {
  if (frame <= 30) return 75;
  if (frame < 70) return 75 + (frame - 30) * 0.5;
  return 95 - (frame - 70) * 20 / (_frameCount - 1 - 70);
}

double _ecgValue(double phase) {
  if (phase < 0.1) return 0.15 * math.sin(phase / 0.1 * math.pi);
  if (phase < 0.2) return 0;
  if (phase < 0.25) return -0.1 * math.sin((phase - 0.2) / 0.05 * math.pi);
  if (phase < 0.3) return math.sin((phase - 0.25) / 0.05 * math.pi);
  if (phase < 0.35) return -0.2 * math.sin((phase - 0.3) / 0.05 * math.pi);
  if (phase < 0.45) return 0;
  if (phase < 0.6) return 0.25 * math.sin((phase - 0.45) / 0.15 * math.pi);
  return 0;
}

String _statusOf(double amplitude) =>
    amplitude > 0.8 ? 'peak' : (amplitude > 0.15 ? 'active' : 'normal');

String _pointId(Map<String, Object?> row) => '${row['key']}';
