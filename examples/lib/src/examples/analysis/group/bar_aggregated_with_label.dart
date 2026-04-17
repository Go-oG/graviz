import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final barAggregatedWithLabelExample = ExampleItem(
  "带数据标签的聚合条形图",
  'assets/previews/analysis/group/bar_aggregated_with_label.png',
  sourceCode: exampleSources['analysis/group/bar_aggregated_with_label.dart']!,
  option: _barAggregatedWithLabel(),
);

ChartOption _barAggregatedWithLabel() {
  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        label: DataLabel(
          text: (e) {
            if (e is! LeafElement) {
              return null;
            }
            return LabelData([LabelItem(_formatNumber(e.rawDimData(Dim.y)))]);
          },
          position: (e) => LabelPosition.top,
        ),
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'clarity', accessor: (e, _) => e['clarity']),
          Encoder.of(dim: Dim.y, fieldName: 'price', accessor: (e, _) => e['price']),
          Encoder.of(
            dim: Dim.style,
            fieldName: 'price',
            accessor: (e, _) => shared.toNum(e['price']) < 11700
                ? const Color(0xffE49361)
                : const Color(0xff4787F7),
          ),
        ],
        dataProvider: _diamondMaxByClarity(),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}

AssetDataProvider _diamondMaxByClarity() {
  return AssetDataProvider(
    asset: 'assets/data/antv/diamond.json',
    transform: [
      AggregateTransform(
        fields: ['price'],
        operations: [AggregateOp.max],
        asFields: ['price'],
        groupBy: ['clarity'],
      ),
    ],
  );
}

String _formatNumber(Object? value) {
  final number = shared.toNum(value);
  if (number >= 1000) {
    return '${(number / 1000).toStringAsFixed(1)}k';
  }
  return number.toStringAsFixed(0);
}
