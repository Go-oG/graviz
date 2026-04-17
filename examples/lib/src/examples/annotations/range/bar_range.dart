import 'package:material_ui/material_ui.dart' hide Align, Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final barRangeExample = _barRange();

ExampleItem _barRange() {
  final data = ConstDataProvider(_incomeData);

  return ExampleItem(
    '区域标注的柱状图',
    'assets/previews/annotations/range/bar_range.png',
    sourceCode: exampleSources['annotations/range/bar_range.dart']!,
    option: ChartOption(
      coord: [
        Cartesian(
          axisStyles: [
            AxisSpec.ofX(title: AxisTitle('职业', align: Align.center)),
            AxisSpec.ofY(
              title: AxisTitle.ofY('平均年收入'),
              label: AxisLabel(formatter: (v) => v is num ? '${v.toInt()}万' : '$v万'),
            ),
          ],
        ),
      ],
      legend: const Legend(icon: ShapeSpec.rect),
      marks: [
        RangeMark<Map<String, Object?>>(
          id: 'income-ranges',
          extendX: true,
          encoders: [
            Encoder.of(dim: Dim.y, accessor: (e, _) => e['y']),
            Encoder.of(
              dim: Dim.style,
              accessor: (e, _) => PaintStyle.fill(
                fillColor: e['region'] == 1 ? const Color(0x66d8d0c0) : const Color(0x66a3dda1),
              ),
            ),
          ],
          dataProvider: ConstDataProvider([
            {
              'y': [0, 25],
              'region': 1,
            },
            {
              'y': [25, 50],
              'region': 2,
            },
          ]),
        ),
        IntervalMark<Map<String, Object?>>(
          id: 'income-bars',
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => e['job']),
            Encoder.of(dim: Dim.y, accessor: (e, _) => e['income']),
            Encoder.of(dim: Dim.style, accessor: (e, _) => e['city']),
          ],
          dataProvider: data,
          transforms: [DodgeTransform()],
          tooltip: Tooltip(
            item: CallbackTooltipItemSpec((context, view, element, tooltip) {
              final node = element as LeafElement;
              final value = node.datum.rowDimData(Dim.y);
              return TooltipItem(
                title: '平均年收入',
                desc: '$value万',
                value: value,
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
      interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
    ),
  );
}

const List<Map<String, Object?>> _incomeData = [
  {'city': '北京', 'job': '教师', 'income': 12},
  {'city': '北京', 'job': '医生', 'income': 30},
  {'city': '北京', 'job': '销售', 'income': 18},
  {'city': '北京', 'job': '公务员', 'income': 15},
  {'city': '北京', 'job': '律师', 'income': 40},
  {'city': '北京', 'job': '程序员', 'income': 35},
  {'city': '上海', 'job': '教师', 'income': 13},
  {'city': '上海', 'job': '医生', 'income': 29},
  {'city': '上海', 'job': '销售', 'income': 19},
  {'city': '上海', 'job': '公务员', 'income': 16},
  {'city': '上海', 'job': '律师', 'income': 42},
  {'city': '上海', 'job': '程序员', 'income': 36},
  {'city': '杭州', 'job': '教师', 'income': 11},
  {'city': '杭州', 'job': '医生', 'income': 25},
  {'city': '杭州', 'job': '销售', 'income': 16},
  {'city': '杭州', 'job': '公务员', 'income': 14},
  {'city': '杭州', 'job': '律师', 'income': 35},
  {'city': '杭州', 'job': '程序员', 'income': 28},
];
