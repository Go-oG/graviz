import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Align;
import 'package:graviz/graviz.dart';

final class ParallelData {
  ParallelData._();

  static const String carsUrl =
      'assets/data/antv/cars3.json';

  static const List<String> carMetrics = [
    'economy (mpg)',
    'cylinders',
    'displacement (cc)',
    'power (hp)',
    'weight (lb)',
    '0-60 mph (s)',
    'year',
  ];

  static const List<Color> brBG = [
    Color(0xff003c30),
    Color(0xff01665e),
    Color(0xff35978f),
    Color(0xff80cdc1),
    Color(0xffc7eae5),
    Color(0xfff5f5f5),
    Color(0xfff6e8c3),
    Color(0xffdfc27d),
    Color(0xffbf812d),
    Color(0xff8c510a),
    Color(0xff543005),
  ];

  static List<Map<String, Object?>> buildSegments(
    List<Map<String, Object?>> source,
  ) {
    return [
      for (final row in source)
        for (var i = 0; i < carMetrics.length - 1; i++)
          if (row[carMetrics[i]] is num && row[carMetrics[i + 1]] is num)
            {
              'name': row['name'] ?? row['Name'] ?? row['key'] ?? row.hashCode,
              'sourceMetric': carMetrics[i],
              'targetMetric': carMetrics[i + 1],
              'sourceValue': row[carMetrics[i]],
              'targetValue': row[carMetrics[i + 1]],
              'weight (lb)': row['weight (lb)'],
            },
    ];
  }

  static AssetDataProvider source() => AssetDataProvider(asset: carsUrl);

  static DataProvider<Map<String, Object?>> segmentProvider() {
    return TransformDataProvider<Map<String, Object?>, Map<String, Object?>>(
      source: source(),
      converter: (rows) async => buildSegments(rows),
    );
  }
}
