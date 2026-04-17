import 'package:flutter/widgets.dart' hide Align;
import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final spaceFlexExample = ExampleItem.of(
  '弹性容器',
  'assets/previews/views/space/space_flex.png',
  sourceCode: exampleSources['views/space/space_flex.dart']!,
  builder: (context) => Center(
    child: AspectRatio(
      aspectRatio: 949 / 601,
      child: LayoutBuilder(builder: (context, bounds) => Chart(_chart(bounds.maxWidth / 949))),
    ),
  ),
);

ChartOption _chart(double unit) {
  final weather = ConstDataProvider<Map<String, Object?>>(
    const [],
    transform: [
      CustomTransform(
        (_) async => JsonDataProvider(
          await rootBundle.loadString('assets/data/antv/seattle-weather.json'),
        ).onBuildDataTable(),
      ),
      MapTransform((row) {
        final date = DateTime.parse(row['date'].toString()).toUtc();
        return {...row, 'day': '${date.day}', 'month': '${date.month - 1}'};
      }),
    ],
  );
  final days = [for (var day = 1; day <= 31; day++) '$day'];
  final months = [for (var month = 0; month < 12; month++) '$month'];
  final dayScale = ScaleSpec(type: ScaleType.band, domains: days, innerPadding: 0);
  final monthScale = ScaleSpec(type: ScaleType.band, domains: months, innerPadding: 0);
  const dailyTemperature = ScaleSpec(domains: [0, 39], nice: false, interval: 10);
  const monthlyTemperature = ScaleSpec(domains: [0, 36], nice: false, interval: 10);
  const bar = PaintStyle.fill(fillColor: Color(0xff4f89b8));
  final narrow = unit < .5;
  final temperatureTitle = narrow ? 'Max temp' : 'max of temp_max';
  final titleStyle = LabelStyle(
    textStyle: TextStyle(fontSize: narrow ? 10 : 12, color: const Color(0xff43474b)),
  );
  const axisLabel = AxisLabel(
    padding: 4,
    interval: 0,
    style: LabelStyle(textStyle: TextStyle(color: Color(0xff777777), fontSize: 10)),
  );
  final verticalLabel = axisLabel.copyWith(labelExtendSize: 17);
  return ChartOption(
    padding: EdgeInsets.fromLTRB(28 * unit, 19 * unit, 30 * unit, 44 * unit),
    animation: AnimationSpec.none,
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        id: 'daily',
        axisStyles: [
          const AxisSpec.ofX(enable: false),
          AxisSpec.ofY(
            title: AxisTitle.ofY(temperatureTitle, labelStyle: titleStyle),
            label: verticalLabel,
            tick: null,
            splitLine: const SplitLine(dash: [2, 3]),
          ),
        ],
      ),
      Cartesian(
        id: 'calendar',
        axisStyles: [
          AxisSpec.ofX(
            title: AxisTitle('Date', align: Align.center, labelStyle: titleStyle),
            tick: null,
            label: axisLabel.copyWith(interval: narrow ? 2 : 0),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('Month', labelStyle: titleStyle),
            tick: null,
            label: verticalLabel.copyWith(interval: narrow ? 2 : 0),
          ),
        ],
      ),
      Cartesian(
        id: 'monthly',
        transposed: true,
        axisStyles: [
          const AxisSpec.ofX(enable: false),
          AxisSpec.ofY(
            title: AxisTitle(temperatureTitle, align: Align.center, labelStyle: titleStyle),
            tick: null,
            label: axisLabel,
            splitLine: const SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    composition: SpaceFlex(
      direction: Direction.v,
      gap: 35 * unit,
      children: [
        FlexItem(
          composition: SpaceFlex(
            gap: 27 * unit,
            children: [
              FlexItem(ratio: 2.1, composition: CoordComposition('daily')),
              FlexItem(composition: SpaceLayer(children: [])),
            ],
          ),
        ),
        FlexItem(
          ratio: 1.94,
          composition: SpaceFlex(
            gap: 27 * unit,
            children: [
              FlexItem(ratio: 2.1, composition: CoordComposition('calendar')),
              FlexItem(composition: CoordComposition('monthly')),
            ],
          ),
        ),
      ],
    ),
    marks: [
      IntervalMark<Map<String, Object?>>(
        coordId: 'daily',
        dataProvider: weather,
        encoders: [
          xField('day', scale: dayScale),
          yField('temp_max', scale: dailyTemperature),
          Encoder.valueOf(dim: Dim.style, value: bar),
        ],
        transforms: [
          GroupXTransform(
            reducers: [ReducerItem.of(dim: Dim.y, reducer: Reducers.max)],
          ),
        ],
        shapeBuilder: (view, _, desc) => RectShape.fromRect(desc.boundary.asRect.deflate(.35)),
      ),
      CellMark<Map<String, Object?>>(
        coordId: 'calendar',
        dataProvider: weather,
        encoders: [
          xField('day', scale: dayScale),
          yField('month', scale: monthScale),
          styleField('temp_max', scale: ScaleSpec(colorInterpolator: Palette.gnBu())),
        ],
        transforms: [
          GroupTransform(
            reducers: [ReducerItem.of(dim: Dim.style, reducer: Reducers.max)],
          ),
        ],
        shapeBuilder: (view, _, desc) => RectShape.fromRect(desc.boundary.asRect.deflate(.5)),
      ),
      IntervalMark<Map<String, Object?>>(
        coordId: 'monthly',
        dataProvider: weather,
        encoders: [
          xField('month', scale: monthScale),
          yField('temp_max', scale: monthlyTemperature),
          Encoder.valueOf(dim: Dim.style, value: bar),
        ],
        transforms: [
          GroupXTransform(
            reducers: [ReducerItem.of(dim: Dim.y, reducer: Reducers.max)],
          ),
        ],
        shapeBuilder: (view, _, desc) => RectShape.fromRect(desc.boundary.asRect.deflate(.9)),
      ),
    ],
    interactions: [TooltipInteraction(shared: false)],
  );
}
