import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final axisExample = ExampleItem(
  '自定义坐标轴标签',
  'assets/previews/components/axis/axis.png',
  sourceCode: exampleSources['components/axis/axis.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
    animation: AnimationSpec.none,
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            tick: null,
            title: AxisTitle(
              'FORMULA 1 GULF AIR BAHRAIN GRAND PRIX 2023 - RACE RESULT',
              align: Align.center,
              labelStyle: LabelStyle(textStyle: TextStyle(fontSize: 11, color: Color(0xff292d32))),
            ),
            label: AxisLabel(
              interval: 0,
              formatter: _position,
              style: LabelStyle(
                textStyle: TextStyle(
                  fontFamily: 'NotoSansSC',
                  fontSize: 12,
                  color: Color(0xff707070),
                ),
              ),
            ),
          ),
          AxisSpec.ofY(enable: false),
        ],
      ),
    ],
    marks: [
      IntervalMark<_Result>(
        dataProvider: ConstDataProvider(const [
          (
            rank: '1',
            driver: 'Max Verstappen',
            time: '1:33:56.736',
            points: 25,
            team: 'Red Bull Racing',
          ),
          (
            rank: '2',
            driver: 'Sergio Perez',
            time: '+11.987s',
            points: 18,
            team: 'Red Bull Racing',
          ),
          (
            rank: '3',
            driver: 'Fernando Alonso',
            time: '+38.637s',
            points: 15,
            team: 'Aston Martin',
          ),
          (rank: '4', driver: 'Carlos Sainz', time: '+48.052s', points: 12, team: 'Ferrari'),
          (rank: '5', driver: 'Lewis Hamilton', time: '+50.977s', points: 10, team: 'Mercedes'),
        ]),
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (row, _) => row.rank),
          Encoder.of(
            dim: Dim.y,
            accessor: (row, _) => row.points,
            fieldName: 'pts',
            scale: const ScaleSpec(domains: [0, 25], nice: false),
          ),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) => row.rank,
            scale: const ScaleSpec(
              ranges: [
                Color(0xff152756),
                Color(0xff39aabd),
                Color(0xff9ad8bf),
                Color(0xffe6f5b7),
                Color(0xfffbfdd9),
              ],
            ),
          ),
        ],
        label: DataLabel(
          position: (_) => LabelPosition.top,
          offset: (_) => const Offset(0, 17),
          text: (element) {
            final row = (element as LeafElement).datum.origin as _Result;
            final color = row.rank == '1' ? const Color(0xffeeeeee) : const Color(0xff34424b);
            return LabelData([
              LabelItem(
                row.driver,
                style: LabelStyle(textStyle: TextStyle(color: color, fontSize: 11)),
              ),
              LabelItem(
                row.time,
                offset: const Offset(0, 17),
                style: LabelStyle(
                  textStyle: TextStyle(color: color, fontSize: 11, fontStyle: FontStyle.italic),
                ),
              ),
            ]);
          },
        ),
      ),
    ],
    toolTip: Tooltip(
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final row = leaf.datum.origin as _Result;
        return TooltipItem(
          title: row.team,
          desc: '${row.points} pts',
          value: row.points,
          shape: ShapeSpec.circle,
          style: leaf.style,
          markIndex: leaf.datum.markIndex,
          element: leaf,
          titleStyle: tooltip.getItemTitleStyle(context),
          descStyle: tooltip.getItemDescStyle(context),
        );
      }),
    ),
    interactions: [TooltipInteraction(shared: false)],
  ),
);

typedef _Result = ({String rank, String driver, String time, int points, String team});

String _position(Object? rank) => switch (rank) {
  '1' => '🏅\n冠军🏆',
  '2' => '🏅\n亚军🥈',
  '3' => '🏅\n季军🥉',
  _ => '第$rank名',
};
