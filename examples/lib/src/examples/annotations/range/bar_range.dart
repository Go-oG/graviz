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
        Cartesian.axes(
          xTitle: '职业',
          yTitle: '平均年收入',
          yFormat: (v) => v is num ? '${v.toInt()}万' : '$v万',
          yGrid: false,
        ),
      ],
      legend: const Legend(icon: ShapeSpec.rect),
      marks: [
        RangeMark.bandY(0, 25, id: 'income-range-low', color: const Color(0x66d8d0c0)),
        RangeMark.bandY(25, 50, id: 'income-range-high', color: const Color(0x66a3dda1)),
        IntervalMark<Map<String, Object?>>(
          id: 'income-bars',
          encoders: [xField('job'), yField('income'), styleField('city')],
          dataProvider: data,
          transforms: [DodgeTransform()],
          tooltip: Tooltip(
            item: TooltipItemSpec.dim(Dim.y, title: '平均年收入', formatter: (value) => '$value万'),
          ),
        ),
      ],
      interactions: Interactions.basic(),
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
