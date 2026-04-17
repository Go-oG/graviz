import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final _data = ConstDataProvider<Map<String, Object?>>([
  for (final (index, value) in const [3, 4, 3.5, 5, 4.9, 6, 7, 9, 13].indexed)
    {'year': '${1991 + index}', 'value': value},
]);
final _x = xField<Map<String, Object?>>('year', scale: _years);
final _y = yField<Map<String, Object?>>(
  'value',
  scale: const ScaleSpec(domains: [0, 14], nice: false, splitCount: 7),
);

final lineExample = ExampleItem(
  '配置线的样式',
  'assets/previews/style/graphic/line.png',
  sourceCode: exampleSources['style/graphic/line.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(42, 22, 36, 20),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('year', align: Align.center, labelStyle: _axisTitle),
            label: AxisLabel(style: _axisLabel),
            tick: null,
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('value', labelStyle: _axisTitle),
            label: AxisLabel(style: _axisLabel),
            splitLine: SplitLine(dash: [3, 3]),
            tick: null,
          ),
        ],
      ),
    ],
    marks: [
      LineXMark<Map<String, Object?>>(
        dataProvider: ConstDataProvider(const [
          {'year': '1998'},
        ]),
        encoders: [
          _x,
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xffb7b7b7), strokeWidth: 1.4),
          ),
        ],
        shapeBuilder: (view, _, desc) {
          final binding = view.xBinding;
          final datum = desc.datum;
          if (binding == null || datum == null) return null;
          final position = PositionPicker.pick(datum, view.scaleOf(view.mark, Dim.x), isX: true);
          if (position == null) return null;
          final x = view.coord.pixelOf(binding, position);
          final box = view.coord.paintBoundary?.asRect ?? (Offset.zero & view.size);
          return LineShape(Offset(x, box.top), Offset(x, box.bottom));
        },
      ),
      LineMark<Map<String, Object?>>(
        dataProvider: _data,
        lineStyle: const _OffsetStroke(),
        dash: const [6, 8],
        encoders: [
          _x,
          _y,
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(
              strokeColor: Color(0x209c9c9c),
              strokeWidth: 6,
              strokeCap: StrokeCap.round,
            ),
          ),
        ],
      ),
      LineMark<Map<String, Object?>>(
        dataProvider: _data,
        dash: const [6, 8],
        encoders: [
          _x,
          _y,
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(
              strokeColor: Color(0xff87d0ef),
              strokeWidth: 4.5,
              strokeCap: StrokeCap.round,
            ),
          ),
        ],
      ),
    ],
    interactions: [TooltipInteraction(shared: true)],
  ),
);

const _years = ScaleSpec(
  type: ScaleType.band,
  domains: ['1991', '1992', '1993', '1994', '1995', '1996', '1997', '1998', '1999'],
);
const _axisLabel = LabelStyle(
  textStyle: TextStyle(color: Color(0xff90969b), fontSize: 14, fontFamily: 'NotoSansSC'),
);
const _axisTitle = LabelStyle(
  textStyle: TextStyle(color: Color(0xff303030), fontSize: 14, fontFamily: 'NotoSansSC'),
);

class _OffsetStroke implements LineStyle {
  const _OffsetStroke();

  @override
  List<Curve> apply(List<Offset> points) =>
      const NormalLineStyle().apply([for (final point in points) point + const Offset(4, 5)]);
}
