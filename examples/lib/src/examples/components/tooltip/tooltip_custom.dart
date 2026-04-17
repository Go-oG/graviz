import 'package:flutter/widgets.dart' hide Align, Animation;
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final tooltipCustomExample = ExampleItem(
  '自定义提示',
  'assets/previews/components/tooltip/tooltip_custom.gif',
  sourceCode: exampleSources['components/tooltip/tooltip_custom.dart']!,
  option: _chart(),
);

ChartOption _chart() {
  final source = AssetDataProvider(asset: 'assets/data/antv/morley.json');
  final boxes = TransformDataProvider(
    source: source,
    converter: (rows) => _stats(rows, showOutliers: false),
  );
  final outliers = TransformDataProvider(
    source: source,
    converter: (rows) => _stats(rows, showOutliers: true),
  );
  const xScale = ScaleSpec(type: ScaleType.band, domains: ['1', '2', '3', '4', '5']);
  const yScale = ScaleSpec(domains: [615, 1076], start0: false, nice: false, interval: 100);
  return ChartOption(
    animation: AnimationSpec.none,
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(title: AxisTitle('Expt', align: Align.center)),
          AxisSpec.ofY(
            title: AxisTitle.ofY('Speed'),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [
      BoxMark<Map<String, Object?>>(
        dataProvider: boxes,
        boxType: BoxType.boxplot,
        encoders: [
          xField('Expt', scale: xScale),
          yField('Speed', scale: yScale),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle(fillColor: Color(0xff3285f9), strokeColor: Color(0xff455363)),
          ),
        ],
      ),
      PointMark<Map<String, Object?>>(
        dataProvider: outliers,
        expectedStyleType: StyleType.side,
        encoders: [
          xField('Expt', scale: xScale),
          yField('Speed', scale: yScale),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xff3285f9)),
          ),
          Encoder.valueOf(dim: Dim.width, value: 5),
          Encoder.valueOf(dim: Dim.height, value: 5),
        ],
      ),
    ],
    toolTip: Tooltip(
      minWidth: 122,
      item: const FieldTooltipItemSpec(titleDim: Dim.y, valueDim: Dim.y),
      itemBuilder: (item, _) {
        final value = item.value;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: value is List<num>
              ? [
                  for (final (index, label) in const ['min', 'q1', 'q2', 'q3', 'max'].indexed)
                    _stat(
                      label,
                      value[index],
                      index == 4 ? const Color(0xffe94d54) : const Color(0xff3285f9),
                    ),
                ]
              : [_stat('outlier', value, const Color(0xff3285f9))],
        );
      },
    ),
    interactions: [TooltipInteraction(shared: false, clickLock: true)],
  );
}

Widget _stat(String name, Object? value, Color color) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: const SizedBox.square(dimension: 7),
        ),
        const SizedBox(width: 5),
        SizedBox(width: 57, child: Text(name)),
        Text('$value'),
      ],
    ),
  );
}

List<Map<String, Object?>> _stats(List<Map<String, Object?>> rows, {required bool showOutliers}) {
  final experiments = <String, List<num>>{};
  for (final row in rows) {
    experiments.putIfAbsent(row['Expt'].toString(), () => []).add(row['Speed'] as num);
  }
  final result = <Map<String, Object?>>[];
  for (final entry in experiments.entries) {
    final speeds = entry.value..sort();
    final q1 = _quartile(speeds, .25);
    final q2 = _quartile(speeds, .5);
    final q3 = _quartile(speeds, .75);
    final fence = (q3 - q1) * 1.5;
    final inliers = speeds.where((speed) => speed >= q1 - fence && speed <= q3 + fence);
    if (showOutliers) {
      result.addAll([
        for (final speed in speeds)
          if (speed < q1 - fence || speed > q3 + fence) {'Expt': entry.key, 'Speed': speed},
      ]);
    } else {
      result.add({
        'Expt': entry.key,
        'Speed': [inliers.first, q1, q2, q3, inliers.last],
      });
    }
  }
  return result;
}

num _quartile(List<num> values, double quantile) {
  final index = (values.length - 1) * quantile;
  final left = index.floor();
  return values[left] + (values[index.ceil()] - values[left]) * (index - left);
}
