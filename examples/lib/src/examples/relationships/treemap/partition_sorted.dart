import 'dart:math' as math;

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

const _labelStyle = LabelStyle(
  textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 12, color: Color(0xFF000000)),
  maxLines: 1,
);

final partitionSortedExample = ExampleItem(
  '火焰图（排序）',
  'assets/previews/relationships/treemap/partition_sorted.png',
  sourceCode: exampleSources['relationships/treemap/partition_sorted.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(16, 16, 20, 12),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        containLabel: true,
        round: false,
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('Time/Order', labelStyle: _labelStyle),
            label: AxisLabel(hideOverLap: true, style: _labelStyle),
          ),
          AxisSpec.ofY(enable: false),
        ],
      ),
    ],
    marks: [
      RectMark<Map<String, Object?>>(
        dataProvider: AssetDataProvider(
          asset: 'assets/data/github/partition.json',
          idGetter: (row) => row['id'] as String,
          transform: [CustomTransform(_partitionSorted)],
        ),
        encoders: [
          xField('x', scale: const ScaleSpec(type: ScaleType.linear, nice: false)),
          yField('y', scale: const ScaleSpec(type: ScaleType.linear, nice: false)),
          Encoder.of(dim: Dim.label, fieldName: 'name', accessor: (row, _) => row['name']),
          styleField(
            'name',
            scale: const ScaleSpec(type: ScaleType.ordinal, ranges: [Color(0xFFECA039), Color(0xFFC44439), Color(0xFFD3B43C), Color(0xFFE6433F)]),
          ),
        ],
        shapeBuilder: (_, _, desc) {
          final rect = desc.boundary.asRect;
          return RectShape.fromRect(Rect.fromCenter(center: rect.center, width: math.max(0, rect.width - 1), height: math.max(0, rect.height - 1)));
        },
        label: DataLabel(
          labelEmit: false,
          position: (_) => LabelPosition.centerRight,
          // 从右侧左对齐锚点移到矩形左边缘内缩 8 像素的位置
          offset: (element) => Offset(8 - element.shape.boundary.asRect.width, 0),
          style: (_) => _labelStyle,
          transform: const _HideOverflowLabels(),
        ),
        tooltip: Tooltip(
          item: CallbackTooltipItemSpec((context, view, element, tooltip) {
            final node = element as LeafElement;
            final row = node.datum.origin as Map<String, Object?>;
            return TooltipItem(
              title: row['path'] as String,
              desc: 'value: ${row['value']}',
              value: row['value'],
              element: node,
              markIndex: node.datum.markIndex,
              shape: node.generateShapeType(),
              style: node.style,
              titleStyle: tooltip.getTitleStyle(context),
              descStyle: tooltip.getItemDescStyle(context),
            );
          }),
        ),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  ),
);

List<Map<String, Object?>> _partitionSorted(List<Map<String, Object?>> roots) {
  final result = <Map<String, Object?>>[];

  double valueOf(Map<String, Object?> node) => (node['value'] as num?)?.toDouble() ?? 0;

  void visit(Map<String, Object?> node, double left, double right, int depth, String id, List<String> ancestors) {
    final name = node['name'] as String;
    final path = [...ancestors, name];
    result.add({
      'id': id,
      'name': name,
      'value': node['value'] ?? 0,
      'path': path.join(' / '),
      'x': [left, right],
      'y': [depth, depth + 1],
    });

    final children = (node['children'] as List?)?.cast<Map<String, Object?>>() ?? const <Map<String, Object?>>[];
    final total = children.fold(0.0, (sum, child) => sum + valueOf(child));
    final order = List.generate(children.length, (index) => index)
      ..sort((a, b) {
        final comparison = valueOf(children[b]).compareTo(valueOf(children[a]));
        return comparison != 0 ? comparison : a.compareTo(b);
      });
    final ranges = List<(double, double)>.filled(children.length, (left, left));
    var cursor = left;
    // value 已是当前调用的累计值，按兄弟节点的比例铺满父区间，避免重复累加祖先的值
    for (var i = 0; i < order.length; i++) {
      final index = order[i];
      final ratio = total > 0 ? valueOf(children[index]) / total : 1 / children.length;
      final end = i == order.length - 1 ? right : cursor + (right - left) * ratio;
      ranges[index] = (cursor, end);
      cursor = end;
    }
    // 只改变节点的区间位置，保留原始遍历顺序，使标识和名称配色与未排序示例一致
    for (var i = 0; i < children.length; i++) {
      visit(children[i], ranges[i].$1, ranges[i].$2, depth + 1, '$id/$i', path);
    }
  }

  var cursor = 0.0;
  for (var i = 0; i < roots.length; i++) {
    final end = cursor + valueOf(roots[i]);
    visit(roots[i], cursor, end, 0, '$i', const []);
    cursor = end;
  }
  return result;
}

class _HideOverflowLabels extends LabelTransform {
  const _HideOverflowLabels();

  @override
  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport) {
    for (final element in elements) {
      final rect = element.shape.boundary.asRect;
      for (final label in element.labels) {
        final bounds = label.labelBounds;
        label.show = !bounds.isEmpty && bounds.left >= rect.left && bounds.right <= rect.right && bounds.top >= rect.top && bounds.bottom <= rect.bottom;
      }
    }
  }
}
