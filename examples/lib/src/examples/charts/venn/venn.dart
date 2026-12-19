import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_venn/graviz_venn.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

const _vennColors = [
  Color(0xFF0083FB),
  Color(0xFF00C9C7),
  Color(0xFFF78755),
  Color(0xFFD97FFB),
  Color(0xFF7563FB),
  Color(0xFF4FC33D),
  Color(0xFFC18F33),
  Color(0xFFFF7FC7),
  Color(0xFF0091B1),
  Color(0xFF00C773),
  Color(0xFFA9B929),
  Color(0xFFBD7BF7),
  Color(0xFF007BB9),
];

const _labelStyle = LabelStyle(
  textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 12, color: Color(0xFF1D2129)),
);

final _lastFmVennData = TransformDataProvider<Map<String, Object?>, VennData>(
  source: AssetDataProvider(asset: 'assets/data/antv/lastfm.json'),
  converter: (rows) {
    final labels = <Object, String>{};
    for (final row in rows) {
      final sets = row['sets'];
      final label = row['label'];
      if (sets is List && sets.length == 1 && label is String) {
        labels[sets.first] = label;
      }
    }
    return [
      for (final row in rows)
        if (row['sets'] is List && row['size'] is num)
          VennData(
            sets: [for (final id in row['sets'] as List) labels[id] ?? '$id'],
            size: (row['size'] as num).toDouble(),
          ),
    ];
  },
);

final vennExample = ExampleItem(
  '韦恩图',
  'assets/previews/charts/venn/venn.png',
  sourceCode: exampleSources['charts/venn/venn.dart']!,
  option: ChartOption.custom(
    padding: const EdgeInsets.fromLTRB(24, 20, 24, 25),
    legend: Legend.none,
    marks: [
      ShapeMark<VennData>(
        dataProvider: _lastFmVennData,
        layoutTransform: VennMarkLayout(VennConfig(), padding: 16),
        encoders: [
          styleOf(
            (datum) => datum.sets.join(' ∩ '),
            fieldName: '集合',
            scale: const ScaleSpec(ranges: _vennColors),
          ),
          opacityOf((datum) => datum.sets.length > 1 ? 0.001 : 0.5),
          labelOf((datum) => datum.sets.length == 1 ? datum.sets.first : ''),
        ],
        label: DataLabel(
          position: (_) => LabelPosition.inside,
          offset: (element) => element.boundary.boxCenter - element.shape.labelPosition(LabelPosition.inside).position,
          style: (_) => _labelStyle,
          text: (element) {
            if (element is! LeafElement) return null;
            final datum = element.datum.origin;
            if (datum is! VennData || datum.sets.length != 1) return null;
            return LabelData([LabelItem(datum.sets.first)]);
          },
        ),
        tooltip: Tooltip(
          item: TooltipItemSpec.format<VennData>(
            title: (datum) => datum.sets.join(' ∩ '),
            value: (datum) => datum.size.round(),
          ),
        ),
      ),
    ],
    interactions: Interactions.basic(shared: false),
  ),
);
