import 'dart:math';

import 'package:examples/src/data/asset_data_provider.dart';

import 'package:examples/src/model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Element;
import 'package:graviz/graviz.dart' hide Align;

import '../../source_code.g.dart';

const _formatColors = <String, Color>{
  'LP/EP': Color(0xff2a5784),
  'Vinyl Single': Color(0xff43719f),
  '8 - Track': Color(0xff5b8db8),
  'Cassette': Color(0xff7aaad0),
  'Cassette Single': Color(0xff9bc7e4),
  'Other Tapes': Color(0xffbaddf1),
  'Kiosk': Color(0xffe1575a),
  'CD': Color(0xffee7423),
  'CD Single': Color(0xfff59d3d),
  'SACD': Color(0xffffc686),
  'DVD Audio': Color(0xff9d7760),
  'Music Video (Physical)': Color(0xfff1cf63),
  'Download Album': Color(0xff7c4d79),
  'Download Single': Color(0xff9b6a97),
  'Ringtones & Ringbacks': Color(0xffbe89ac),
  'Download Music Video': Color(0xffd5a5c4),
  'Other Digital': Color(0xffefc9e6),
  'Synchronization': Color(0xffbbb1ac),
  'Paid Subscription': Color(0xff24693d),
  'On-Demand Streaming (Ad-Supported)': Color(0xff398949),
  'Other Ad-Supported Streaming': Color(0xff61aa57),
  'SoundExchange Distributions': Color(0xff7dc470),
  'Limited Tier Paid Subscription': Color(0xffb4e0a7),
};

// 迁移自 Mike Bostock 的 https://observablehq.com/@d3/revenue-by-music-format-1973-2018
final revenueByFormatExample = ExampleItem(
  '音乐载体收入（1973–2018）',
  'assets/previews/charts/bar/revenue_by_format.png',
  sourceCode: exampleSources['charts/bar/revenue_by_format.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'Year', accessor: (obj, i) => obj['Year'].toString()),
          Encoder.of(dim: Dim.y, fieldName: 'Revenue', accessor: (obj, i) => max(0, (obj['Revenue'] as num).toInt())),
          styleField(
            'Format',
            scale: ScaleSpec(
              type: ScaleType.ordinal,
              domains: _formatColors.keys.toList(),
              ranges: [for (final color in _formatColors.values) PaintStyle.fill(fillColor: color)],
            ),
          ),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/observable/music_revenue_data.csv'),
        transforms: const [StackMarkTransform(reversed: true)],
      ),
      TextMark.of(
        text: 'Revenue (billions, adj.)',
        x: Num.percent(0),
        y: Num.percent(1),
        align: Alignment.topRight,
        clip: false,
        style: const LabelStyle(
          textStyle: TextStyle(
            color: Color(0xff000000),
            fontSize: 10,
            fontWeight: FontWeight.bold,
            fontFamily: 'NotoSansSC',
          ),
          maxLines: 1,
          direction: AxisDir.horizontal,
        ),
      ),
    ],
    interactions: [TooltipInteraction(), ElementHighlight()],
    legend: const Legend(maxWidth: null, maxHeight: 300, margin: EdgeInsets.only(bottom: 16)),
  ),
);
