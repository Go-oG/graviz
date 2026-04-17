import 'package:graviz/graviz.dart';
import 'package:flutter/painting.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final pieHoverScaleExample = ExampleItem(
  '饼图元素放大',
  'assets/previews/interaction/element/pie_hover_scale.gif',
  sourceCode: exampleSources['interaction/element/pie_hover_scale.dart']!,
  option: _buildChart(),
);

const _text = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF62676D), fontFamily: 'NotoSansSC', fontSize: 12),
);

ChartOption _buildChart() {
  final colors = const [0xFF2888FE, 0xFF25C5C8, 0xFFF39159, 0xFFD687FE, 0xFF7E6CFC].map(Color.new);
  final data = ConstDataProvider<Map<String, Object?>>([
    for (final (i, name) in const ['事例一', '事例二', '事例三', '事例四', '事例五'].indexed)
      {
        'item': name,
        'percent': const [40, 21, 17, 13, 9][i],
      },
  ]);

  return ChartOption(
    padding: const EdgeInsets.all(16),
    legend: const Legend(
      position: Position.bottom,
      align: Align.center,
      icon: ShapeSpec.rect,
      margin: EdgeInsets.only(top: 20, bottom: 18),
    ),
    theme: ChartTheme.light.copyWith(legendTextStyle: _text),
    marks: [
      IntervalMark<Map<String, Object?>>(
        animation: AnimationSpec.none,
        clip: false,
        tileCache: false,
        stateResolver: (_) => null,
        dataProvider: data,
        encoders: [
          Encoder.of(
            dim: Dim.y,
            fieldName: 'percent',
            accessor: (row, _) => row['visible'] == false ? 0 : row['percent'],
            scale: const ScaleSpec(domains: [0, 1], nice: false),
          ),
          styleField(
            'item',
            scale: ScaleSpec(
              ranges: [
                for (final color in colors)
                  PaintStyle(
                    fillColor: color,
                    strokeColor: const Color(0xFFFFFFFF),
                    strokeWidth: 1.4,
                  ),
              ],
            ),
          ),
          Encoder.of(dim: Dim.label, accessor: (row, _) => "${row['item']}: ${row['percent']}%"),
        ],
        transforms: const [
          StackMarkTransform(groupBy: []),
          NormalizeMarkTransform(groupBy: []),
        ],
        label: DataLabel(
          position: (_) => LabelPosition.outside,
          style: (_) => _text,
          labelLine: const PaintStyle.stroke(strokeColor: Color(0xFF9AA0A6)),
          transform: const SpiderLabelLayout(),
        ),
      ),
    ],
    coord: [
      Theta(
        outerRadius: const Num.percent(0.83),
        innerRadius: const Num.percent(0),
        padding: const EdgeInsets.symmetric(horizontal: 78, vertical: 8),
        axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
      ),
    ],
    toolTip: Tooltip(
      minWidth: 118,
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final row = leaf.datum.origin as Map<String, Object?>;
        return TooltipItem(
          element: leaf,
          markIndex: leaf.datum.markIndex,
          title: row['item'] as String,
          value: row['percent'],
          desc: "${row['percent']}%",
          style: leaf.style,
          shape: ShapeSpec.circle,
          titleStyle: _text.textStyle,
          descStyle: _text.textStyle,
        );
      }),
    ),
    interactions: [_PieLegendFilter(data), _SectorScale(), TooltipInteraction()],
  );
}

class _SectorScale extends ElementHoverScale {
  _SectorScale() : super(hoverScaleRatio: 1.16);

  @override
  void repaintDirty(MarkView view, List<Rect> dirty) {
    for (final element in view.getAllElements().whereType<MarkElement>()) {
      final sector = element.boundary;
      if (sector is! PolarBoundary) continue;
      final active = element.containsState(NodeState.active);
      final scale = active ? hoverScaleRatio : 1.0;
      if (element.shape.scaleX == scale) continue;
      dirty.add(element.paintBounds);
      element.shape
        ..transformOrigin = sector.center
        ..scale = scale;
      element.style = element.style.copyWith(
        strokeColor: active ? const Color(0xFF252525) : const Color(0xFFFFFFFF),
      );
      dirty.add(element.paintBounds);
    }
    super.repaintDirty(view, dirty);
  }
}

class _PieLegendFilter extends LegendFilter {
  _PieLegendFilter(this.data) : super(allowEmptySelection: false);

  final ConstDataProvider<Map<String, Object?>> data;

  @override
  void onSelectionChanged({
    required LegendItem item,
    required bool selected,
    required Map<String, bool> selectedMap,
  }) {
    _applySelection(selectedMap);
  }

  void _applySelection(Map<String, bool> selected) {
    // 在堆叠前把隐藏项的角度设为零，剩余扇区重新填满整圆。
    data.setData([
      for (final row in data.value) {...row, 'visible': selected[row['item']] ?? true},
    ]);
  }
}
