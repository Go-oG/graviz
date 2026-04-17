import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barStackedDivergingRoundedExample = ExampleItem(
  "圆角发散堆叠条形图",
  'assets/previews/charts/bar/bar_stacked_diverging_rounded.jpg',
  sourceCode: exampleSources['charts/bar/bar_stacked_diverging_rounded.dart']!,
  option: ChartOption(
    coord: [
      Cartesian(
        padding: EdgeInsets.only(left: 36, right: 24),
        axisStyles: [
          AxisSpec.ofY(
            align: Align.end,
            label: AxisLabel(formatter: (v) => "$v%"),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          xField('user', scale: ScaleSpec(innerPadding: 0.2, outerPadding: 0.4)),
          yField('value', scale: ScaleSpec(domains: [-100, 100])),
          styleField(
            'key',
            scale: ScaleSpec(
              domains: ["lost > 100\$", "lost <= 100\$", "gained <= 100\$", "gained > 100\$"],
              ranges: ["#97e3d5", "#61cdbb", "#e25c3b", "#f47560"],
            ),
          ),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/nivo-gain-lost.json',
          transform: [
            FoldTransform(<String>{"lost > 100\$", "lost <= 100\$", "gained <= 100\$", "gained > 100\$"}),
          ],
        ),
        transforms: [StackMarkTransform()],
        label: DataLabel(
          text: (e) {
            if (e is! LeafElement) {
              return null;
            }
            final y0 = e.datum.rowDimData(Dim.y0);
            final y1 = e.datum.rowDimData(Dim.y1);
            if (y0 is num && y1 is num) {
              if ((y1 - y0).abs() <= kAccuracy) {
                return null;
              }
              return LabelData([LabelItem('${(y1 - y0).round()}%')]);
            }
            return null;
          },

          position: (e) => LabelPosition.inside,
          transform: ShiftYOverlapTransform(),
          style: (e) => LabelStyle(textStyle: TextStyle(color: Colors.black87, fontSize: 10)),
        ),
      ),
      LineYMark(
        encoders: [
          Encoder.valueOf(value: 0, dim: Dim.y),
          Encoder.valueOf(
            value: PaintStyle.stroke(strokeColor: Color(0xFFe25c3b), strokeWidth: 2),
            dim: Dim.style,
          ),
        ],
        dataProvider: ConstDataProvider([0]),
      ),
      TextMark.of(
        clip: false,
        text: 'lost',
        x: Num.fixed(0),
        y: Num.percent(0.75),
        offset: Offset(0, -10),
        style: LabelStyle(
          textStyle: TextStyle(color: Color(0xFF61cdbb), fontWeight: FontWeight.bold),
        ),
      ),

      TextMark.of(
        clip: false,
        text: 'gain',
        x: Num.fixed(0),
        y: Num.percent(0.2),
        offset: Offset(0, -10),
        style: LabelStyle(
          textStyle: TextStyle(color: Color(0xFFe25c3b), fontWeight: FontWeight.bold),
        ),
      ),
    ],
  ),
);
