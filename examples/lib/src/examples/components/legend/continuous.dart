import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final continuousExample = ExampleItem.of(
  '连续图例',
  'assets/previews/components/legend/continuous.png',
  sourceCode: exampleSources['components/legend/continuous.dart']!,
  builder: (context) => LayoutBuilder(
    builder: (context, constraints) => Column(
      children: [
        SizedBox(height: constraints.maxHeight * .62, child: Chart(_chart)),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: FractionallySizedBox(
            widthFactor: .86,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return ClipPath(
                  clipper: const _RibbonClipper(),
                  child: ContinuousLegendView(
                    item: const ContinuousLegendItem(
                      dim: Dim.style,
                      min: 5,
                      max: 35,
                      minLabel: '5',
                      maxLabel: '35',
                      gradient: LinearGradient(colors: _colors),
                    ),
                    spec: ContinuousLegendSpec(
                      size: Size(constraints.maxWidth, 48),
                      ticks: const [5, 10, 15, 20, 25, 30, 35],
                    ),
                    direction: AxisDir.horizontal,
                    fallbackLabelStyle: const LabelStyle(
                      textStyle: TextStyle(color: Color(0xff777777), fontSize: 13, height: 1.9),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    ),
  ),
);

const _colors = [
  Color(0xffc543ad),
  Color(0xfff64094),
  Color(0xffff615f),
  Color(0xffff9829),
  Color(0xffb8ec3d),
  Color(0xff40ef63),
  Color(0xff16d5a8),
  Color(0xff259ed2),
  Color(0xff5069ca),
  Color(0xff6940a9),
];

final _chart = ChartOption(
  animation: AnimationSpec.none,
  legend: const Legend(show: false),
  coord: [
    Cartesian(
      axisStyles: const [
        AxisSpec.ofX(tick: null, label: AxisLabel(interval: 0, padding: 5)),
        AxisSpec.ofY(tick: null, label: AxisLabel(interval: 0, padding: 4)),
      ],
    ),
  ],
  marks: [
    CellMark<Map<String, Object?>>(
      dataProvider: AssetDataProvider(
        asset: 'assets/data/antv/seattle-weather.json',
        transform: [
          MapTransform((row) {
            final date = DateTime.parse(row['date'].toString());
            return {...row, 'day': '${date.day}', 'month': '${date.month - 1}'};
          }),
          const AggregateTransform(
            fields: ['temp_max'],
            operations: [AggregateOp.max],
            asFields: ['temp_max'],
            groupBy: ['day', 'month'],
          ),
        ],
      ),
      encoders: [
        xField(
          'day',
          scale: ScaleSpec(
            type: ScaleType.band,
            domains: [for (var day = 1; day <= 31; day++) '$day'],
          ),
        ),
        yField(
          'month',
          scale: ScaleSpec(
            type: ScaleType.band,
            domains: [for (var month = 0; month < 12; month++) '$month'],
          ),
        ),
        styleField(
          'temp_max',
          scale: const ScaleSpec(
            type: ScaleType.color,
            domains: [5, 35],
            ranges: _colors,
            colorInterpolator: RgbInterpolator(),
          ),
        ),
      ],
      shapeBuilder: (view, spec, desc) => RectShape.fromRect(desc.boundary.asRect.deflate(.55)),
    ),
  ],
  interactions: [TooltipInteraction(shared: false)],
);

class _RibbonClipper extends CustomClipper<Path> {
  const _RibbonClipper();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 47)
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_RibbonClipper oldClipper) => false;
}
