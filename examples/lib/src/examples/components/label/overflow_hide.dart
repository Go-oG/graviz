import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final overflowHideExample = ExampleItem(
  '数据标签超出隐藏',
  'assets/previews/components/label/overflow_hide.png',
  sourceCode: exampleSources['components/label/overflow_hide.dart']!,
  option: ChartOption(
    animation: AnimationSpec.none,
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('letter', align: Align.center),
            label: AxisLabel(interval: 0, padding: 4),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('frequency'),
            label: AxisLabel(formatter: _percent),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: AssetDataProvider(asset: 'assets/data/antv/alphabet.json'),
        encoders: [
          xField('letter'),
          yField(
            'frequency',
            scale: const ScaleSpec(domains: [0, .12702], interval: .02, nice: false),
          ),
          Encoder.valueOf(dim: Dim.style, value: const Color(0xff4682b4)),
        ],
        label: DataLabel(
          text: (element) => LabelFormatters.ofDim(element, Dim.y, formatter: _percent),
          position: (_) => LabelPosition.inside,
          style: (_) =>
              const LabelStyle(textStyle: TextStyle(color: Color(0xffffffff), fontSize: 11)),
          transform: const _HideOutsideBar(),
        ),
      ),
    ],
    interactions: const [],
  ),
);

String _percent(Object? value) => '${((value as num) * 100).round()}%';

class _HideOutsideBar extends LabelTransform {
  const _HideOutsideBar();

  @override
  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport) {
    for (final element in elements) {
      final bar = element.shape.boundary.asRect;
      for (final label in element.labels) {
        final bounds = label.labelBounds;
        label.show = bar.intersect(bounds) == bounds;
      }
    }
  }
}
