import 'dart:math' as math;

import '../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../source_code.g.dart';
import 'scene_support.dart';

const _nodeCount = 8;
const _frameCount = 300;
const _packetsPerLink = 2;
const _tailLength = 5;
const _packetCycles = 4;
const _frameDuration = Duration(milliseconds: 60);
const _animationDuration = Duration(milliseconds: 40);
const _backgroundColor = Color(0xff0a0e1a);
const _pulseColor = Color(0xff52c41a);
const _controlColor = Color(0xffdbeafe);
const _nodeMarkId = 'network-nodes';
const _positionScale = ScaleSpec(type: ScaleType.linear, domains: [0, 100], nice: false);
const _sizeScale = ScaleSpec(
  type: ScaleType.linear,
  domains: [0, 12],
  ranges: [1, 24],
  nice: false,
);

final _nodes = _createNodes();
final _connections = _createConnections();
final _linkData = <Map<String, Object?>>[
  for (var index = 0; index < _connections.length; index++)
    {
      'key': 'link-$index',
      'x': _nodes[_connections[index].from].x,
      'y': _nodes[_connections[index].from].y,
      'toX': _nodes[_connections[index].to].x,
      'toY': _nodes[_connections[index].to].y,
    },
];
final _frames = List.generate(_frameCount, _generateNetworkFrame);

final networkPulseExample = ExampleItem.of(
  '数据脉冲网络',
  'assets/previews/scenes/network_pulse.gif',
  sourceCode: exampleSources['scenes/network_pulse.dart']!,
  builder: (_) => const _NetworkPulseExample(),
);

class _NetworkNode {
  final int id;
  final double x;
  final double y;
  final bool active;

  const _NetworkNode(this.id, this.x, this.y, this.active);

  String get name => 'Node ${id + 1}';
}

class _NetworkPulseExample extends StatefulWidget {
  const _NetworkPulseExample();

  @override
  State<_NetworkPulseExample> createState() => _NetworkPulseExampleState();
}

class _NetworkPulseExampleState extends SceneExampleState<_NetworkPulseExample> {
  late final DataProvider<Map<String, Object?>> _linkProvider;
  late final DataProvider<Map<String, Object?>> _nodeProvider;
  late final DataProvider<Map<String, Object?>> _pulseProvider;

  @override
  int get frameCount => _frameCount;

  @override
  Duration get frameDuration => _frameDuration;

  @override
  ChartOption createChartOption() {
    _linkProvider = createProvider(_linkData, idGetter: _dataId);
    _nodeProvider = createProvider(_frames.first.nodes, idGetter: _dataId);
    _pulseProvider = createProvider(_frames.first.pulses, idGetter: _dataId);
    return _buildNetworkOption(_linkProvider, _nodeProvider, _pulseProvider);
  }

  @override
  void updateFrame(int frame) {
    _nodeProvider.setData(_frames[frame].nodes);
    _pulseProvider.setData(_frames[frame].pulses);
  }

  @override
  Widget build(BuildContext context) {
    return SceneLayout(
      chart: chart,
      backgroundColor: _backgroundColor,
      square: true,
      controls: buildControls(
        color: _controlColor,
        activeColor: _pulseColor,
        inactiveColor: const Color(0xff263047),
        labelWidth: 68,
      ),
    );
  }
}

ChartOption _buildNetworkOption(
  DataProvider<Map<String, Object?>> linkProvider,
  DataProvider<Map<String, Object?>> nodeProvider,
  DataProvider<Map<String, Object?>> pulseProvider,
) {
  return ChartOption(
    theme: ChartTheme.dark.copyWith(background: _backgroundColor, plotBackground: _backgroundColor),
    padding: const EdgeInsets.all(8),
    coord: [
      Cartesian(
        padding: EdgeInsets.zero,
        background: _backgroundColor,
        axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
      ),
    ],
    legend: const Legend(show: false),
    marks: [
      // 静态连接单独绘制，避免每一帧重新生成连接线上的采样点
      LinkMark<Map<String, Object?>>(
        dataProvider: linkProvider,
        animation: AnimationSpec.none,
        encoders: [
          xFields(['x', 'toX'], scale: _positionScale),
          yFields(['y', 'toY'], scale: _positionScale),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xff2a2a3e), strokeWidth: 1),
          ),
        ],
      ),
      PointMark<Map<String, Object?>>(
        dataProvider: pulseProvider,
        encoders: [
          ..._pointEncoders(),
          Encoder.of(
            dim: Dim.opacity,
            accessor: (row, _) => row['opacity'],
            scale: const ScaleSpec(
              type: ScaleType.linear,
              domains: [0, 1],
              ranges: [0, 1],
              nice: false,
            ),
          ),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle(
              fillColor: _pulseColor,
              strokeColor: _pulseColor,
              strokeWidth: 1,
            ),
          ),
        ],
        animation: const AnimationSpec(
          enter: AnimData(
            animation: FadeInAnimation(),
            duration: _animationDuration,
            threshold: -1,
          ),
          update: AnimData(
            animation: MorphAnimation(),
            duration: _animationDuration,
            threshold: -1,
          ),
          exit: AnimData(
            animation: FadeOutAnimation(),
            duration: _animationDuration,
            threshold: -1,
          ),
        ),
      ),
      PointMark<Map<String, Object?>>(
        id: _nodeMarkId,
        dataProvider: nodeProvider,
        encoders: [
          ..._pointEncoders(),
          styleField(
            'status',
            scale: const ScaleSpec(
              type: ScaleType.ordinal,
              domains: ['normal', 'active'],
              ranges: [
                PaintStyle(
                  fillColor: Color(0xe61890ff),
                  strokeColor: Color(0xccffffff),
                  strokeWidth: 2,
                ),
                PaintStyle(
                  fillColor: Color(0xe6ff4d4f),
                  strokeColor: Color(0xccffffff),
                  strokeWidth: 2,
                ),
              ],
            ),
          ),
        ],
        animation: const AnimationSpec(
          enter: null,
          update: AnimData(animation: MorphAnimation(), duration: _animationDuration),
          exit: null,
        ),
      ),
    ],
    toolTip: sceneTooltip(
      title: '节点信息',
      dark: true,
      describe: (row) {
        return (
          title: '${row['name']}',
          desc: '状态：${row['status'] == 'active' ? '活跃' : '正常'}',
          value: row['name'],
        );
      },
    ),
    interactions: [SceneMarkTooltipInteraction(_nodeMarkId)],
  );
}

List<Encoder<Map<String, Object?>>> _pointEncoders() => [
  Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['key']),
  xField('x', scale: _positionScale),
  yField('y', scale: _positionScale),
  Encoder.of(dim: Dim.width, accessor: (row, _) => row['size'], scale: _sizeScale),
  Encoder.of(dim: Dim.height, accessor: (row, _) => row['size'], scale: _sizeScale),
];

List<_NetworkNode> _createNodes() {
  final random = math.Random(42);
  return List.generate(_nodeCount, (index) {
    final angle = index / _nodeCount * math.pi * 2 - math.pi / 2;
    return _NetworkNode(
      index,
      50 + math.cos(angle) * 40,
      50 + math.sin(angle) * 40,
      index == 0 || random.nextDouble() > 0.7,
    );
  });
}

List<({int from, int to})> _createConnections() {
  final random = math.Random(7);
  return [
    for (var index = 0; index < _nodeCount; index++) ...[
      (from: index, to: (index + 1) % _nodeCount),
      if (random.nextDouble() > 0.6) (from: index, to: (index + 3) % _nodeCount),
    ],
  ];
}

({List<Map<String, Object?>> nodes, List<Map<String, Object?>> pulses}) _generateNetworkFrame(
  int frame,
) {
  final phase = frame / _frameCount;
  final nodeData = <Map<String, Object?>>[
    for (final node in _nodes)
      {
        'key': 'node-${node.id}',
        'x': node.x,
        'y': node.y,
        'name': node.name,
        'status': node.active ? 'active' : 'normal',
        'size': node.active ? 12 * (0.7 + math.sin(phase * math.pi * 6 + node.id) * 0.3) : 8.0,
      },
  ];
  final pulses = <Map<String, Object?>>[];

  for (var index = 0; index < _connections.length; index++) {
    final connection = _connections[index];
    final from = _nodes[connection.from];
    final to = _nodes[connection.to];

    for (var packet = 0; packet < _packetsPerLink; packet++) {
      final travel = phase * _packetCycles + index * 0.3 + packet * 0.5;
      final currentJourney = travel.floor();
      // 保留上一批数据包尚未到达终点的尾迹，新一批从起点独立发出
      for (var back = 0; back < 2; back++) {
        final journey = currentJourney - back;
        for (var tail = 0; tail < _tailLength; tail++) {
          final progress = travel - journey - tail * 0.05;
          if (progress < 0 || progress >= 1) continue;

          pulses.add({
            // 批次标识阻止数据包沿连线倒退，周期取模保持整段动画首尾连续
            'key': 'pulse-$index-$packet-${journey % _packetCycles}-$tail',
            'x': from.x + (to.x - from.x) * progress,
            'y': from.y + (to.y - from.y) * progress,
            'size': math.max(0.5, 4.0 - tail),
            'opacity': (1 - tail / _tailLength) * 0.8,
          });
        }
      }
    }
  }
  return (nodes: nodeData, pulses: pulses);
}

String _dataId(Map<String, Object?> row) => row['key'] as String;
