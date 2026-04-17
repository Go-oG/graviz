import 'dart:math' as math;

import '../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../source_code.g.dart';
import 'scene_support.dart';

const _stages = ['访问首页', '浏览商品', '加入购物车', '下单', '支付'];
const _baseUsers = 10000;
const _frameCount = 150;
const _frameDuration = Duration(milliseconds: 100);
const _animationDuration = Duration(milliseconds: 80);
const _statusStyles = {
  'normal': (label: '正常', color: Color(0xff1890ff)),
  'warning': (label: '需关注', color: Color(0xfffaad14)),
  'danger': (label: '高流失', color: Color(0xffff4d4f)),
  'success': (label: '最终转化', color: Color(0xff52c41a)),
};

final _frames = List.generate(_frameCount, _generateFunnelData);
final _thousandSeparator = RegExp(r'\B(?=(\d{3})+(?!\d))');

final _legend = SceneLegend(
  items: [
    for (final status in _statusStyles.values)
      SceneLegendItem(
        label: status.label,
        color: status.color,
        borderRadius: BorderRadius.circular(2),
      ),
  ],
);

final funnelConversionExample = ExampleItem.of(
  '漏斗转化分析',
  'assets/previews/scenes/funnel_conversion.gif',
  sourceCode: exampleSources['scenes/funnel_conversion.dart']!,
  builder: (_) => const _FunnelConversionExample(),
);

class _FunnelConversionExample extends StatefulWidget {
  const _FunnelConversionExample();

  @override
  State<_FunnelConversionExample> createState() => _FunnelConversionExampleState();
}

class _FunnelConversionExampleState extends SceneExampleState<_FunnelConversionExample> {
  late final DataProvider<Map<String, Object?>> _provider;

  @override
  int get frameCount => _frameCount;

  @override
  Duration get frameDuration => _frameDuration;

  @override
  ChartOption createChartOption() {
    _provider = createProvider(_frames.first, idGetter: _stageId);
    return _buildFunnelOption(_provider);
  }

  @override
  void updateFrame(int frame) {
    _provider.setData(_frames[frame]);
  }

  @override
  Widget build(BuildContext context) {
    return SceneLayout(chart: chart, legend: _legend, controls: buildControls(labelWidth: 68));
  }
}

ChartOption _buildFunnelOption(DataProvider<Map<String, Object?>> provider) {
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(16, 16, 48, 16),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        transposed: true,
        axisStyles: [
          const AxisSpec.ofX(
            title: AxisTitle.ofY('转化阶段'),
            label: AxisLabel(
              style: LabelStyle(textStyle: TextStyle(fontSize: 12, color: Colors.black87)),
            ),
          ),
          AxisSpec.ofY(
            title: const AxisTitle('用户数'),
            label: AxisLabel(
              formatter: (value) => value is num ? '${(value / 1000).toStringAsFixed(0)}k' : '',
            ),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: provider,
        corner: const Corner.all(6),
        encoders: [
          Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['index']),
          xField(
            'stage',
            fieldName: '转化阶段',
            scale: const ScaleSpec(
              type: ScaleType.band,
              domains: _stages,
              innerPadding: 0.16,
              outerPadding: 0.08,
            ),
          ),
          yField(
            'users',
            fieldName: '用户数',
            scale: const ScaleSpec(type: ScaleType.linear, domains: [0, _baseUsers], nice: false),
          ),
          styleField(
            'status',
            scale: ScaleSpec(
              type: ScaleType.ordinal,
              domains: _statusStyles.keys.toList(),
              ranges: [
                for (final status in _statusStyles.values)
                  PaintStyle.fill(fillColor: status.color.withValues(alpha: 0.85)),
              ],
            ),
          ),
        ],
        transforms: const [SymmetryTransform()],
        animation: const AnimationSpec(
          enter: null,
          update: AnimData(animation: MorphAnimation(), duration: _animationDuration),
          exit: null,
        ),
        label: DataLabel(
          position: (element) => LabelPosition.inside,
          text: (element) {
            if (element is! LeafElement) return null;
            final row = element.datum.origin as Map<String, Object?>;
            return LabelData([
              LabelItem(
                '${_formatUsers(row['users'] as int)}人',
                style: LabelStyle(
                  textStyle: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              LabelItem(
                '转化率 ${(row['conversionRate'] as double).toStringAsFixed(1)}%',
                style: LabelStyle(textStyle: TextStyle(color: Colors.white, fontSize: 10)),
                offset: Offset(0, 16),
              ),
            ]);
          },
        ),
      ),
    ],
    toolTip: sceneTooltip(
      title: '转化详情',
      describe: (row) {
        return (
          title: '${row['stage']} · ${_statusStyles[row['status']]?.label}',
          desc: [
            '当前用户数：${_formatUsers(row['users'] as int)} 人',
            '总体转化率：${(row['conversionRate'] as double).toStringAsFixed(1)}%',
            '本阶段流失率：${(row['lossRate'] as double).toStringAsFixed(1)}%',
          ].join('\n'),
          value: row['users'],
        );
      },
    ),
    interactions: [ElementHighlight(), TooltipInteraction()],
  );
}

List<Map<String, Object?>> _generateFunnelData(int frame) {
  final phase = frame / _frameCount * math.pi * 2;
  final data = <Map<String, Object?>>[];
  var remainingUsers = _baseUsers;

  for (var index = 0; index < _stages.length; index++) {
    // 使用整数周期保持各阶段不同的波动节奏，同时保证首尾循环连续
    final dropRate = switch (index) {
      1 => 0.35 + math.sin(phase * 2 + index) * 0.15,
      2 => 0.6 + math.sin(phase * 3 + index) * 0.15,
      3 => 0.3 + math.sin(phase * 2 + index) * 0.12,
      4 => 0.15 + math.sin(phase * 4 + index) * 0.08,
      _ => 0.0,
    };
    final users = index == 0 ? _baseUsers : (remainingUsers * (1 - dropRate)).round();
    final conversionRate = (users / _baseUsers * 1000).round() / 10;
    final lossRate = index == 0
        ? 0.0
        : ((remainingUsers - users) / remainingUsers * 1000).round() / 10;
    final status = index == _stages.length - 1
        ? 'success'
        : lossRate > 55
        ? 'danger'
        : lossRate > 35
        ? 'warning'
        : 'normal';
    data.add({
      'stage': _stages[index],
      'users': users,
      'conversionRate': conversionRate,
      'lossRate': lossRate,
      'status': status,
      'index': index,
    });
    remainingUsers = users;
  }
  return data;
}

String _formatUsers(int users) => users.toString().replaceAll(_thousandSeparator, ',');

String _stageId(Map<String, Object?> row) => '${row['index']}';
