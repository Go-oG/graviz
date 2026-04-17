import 'dart:math' as math;

import '../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Tooltip;
import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart' hide Align, Stack;
import 'package:graviz_geo/graviz_geo.dart';

import '../source_code.g.dart';
import 'geo_data.dart';

const _mapWidth = 928.0;
const _mapHeight = 581.0;
const _binRadius = 10.0;
const _dataAssets = 'assets/data/geo/hexbin_map';

typedef _HexbinMapData = ({ChartOption option, int minDate, int maxDate});

// 迁移自 Mike Bostock 的 https://observablehq.com/@d3/hexbin-map
final hexbinMapExample = ExampleItem.of(
  'Walmart 门店六边形地图',
  'assets/previews/maps/hexbin_map.png',
  sourceCode: exampleSources['maps/hexbin_map.dart']!,
  builder: (_) => const _HexbinMap(),
);

class _HexbinMap extends StatefulWidget {
  const _HexbinMap();

  @override
  State<_HexbinMap> createState() => _HexbinMapState();
}

class _HexbinMapState extends State<_HexbinMap> {
  late Future<_HexbinMapData> _data = _loadMap();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_HexbinMapData>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => _data = _loadMap()),
              child: const Text('地图数据加载失败，点击重试'),
            ),
          );
        }
        final data = snapshot.data;
        if (data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _OpeningYearLegend(minDate: data.minDate, maxDate: data.maxDate),
              ),
            ),
            Expanded(child: Chart(data.option)),
          ],
        );
      },
    );
  }
}

Future<_HexbinMapData> _loadMap() async {
  final sources = await Future.wait([
    rootBundle.loadString('$_dataAssets/walmart.tsv'),
    rootBundle.loadString('$_dataAssets/states-10m.json'),
  ]);
  final stores = CSVDataProvider(sources[0], delimiter: '\t');
  try {
    await stores.init();
    return _buildMap(stores.value, GeoFeatureParser.parseString(sources[1], object: 'states'));
  } finally {
    stores.dispose();
  }
}

_HexbinMapData _buildMap(List<Map<String, Object?>> stores, List<GeoFeature> states) {
  final projector = GeoPathBuilder(
    bounds: const Rect.fromLTWH(0, 0, _mapWidth, _mapHeight),
    features: const [],
    projection: const GeoProjection(
      type: GeoProjectionType.albersUsa,
      fit: GeoFit.none,
      scale: 4 / 3 * _mapWidth,
      translate: Offset(_mapWidth / 2, _mapHeight / 2),
    ),
  );
  final bins = <(int, int), List<int>>{};
  for (var index = 0; index < stores.length; index++) {
    final store = stores[index];
    final point = projector.centroid(
      geoFeature(
        id: index,
        type: 'Point',
        coordinates: [double.parse('${store['0']}'), double.parse('${store['1']}')],
      ),
    );
    if (point == null) {
      continue;
    }
    final hex = _hexbinKey(point);
    final date = (store['date'] as String).split('/').map(int.parse).toList();
    bins
        .putIfAbsent(hex, () => [])
        .add(DateTime.utc(date[2], date[0], date[1]).millisecondsSinceEpoch);
  }

  final cells = bins.entries.map((entry) {
    final dates = entry.value..sort();
    final middle = dates.length ~/ 2;
    final median = dates.length.isOdd
        ? dates[middle]
        : ((dates[middle - 1] + dates[middle]) / 2).toInt();
    return (hex: entry.key, count: dates.length, date: median);
  }).toList()..sort((a, b) => b.count.compareTo(a.count));
  final minDate = cells.map((cell) => cell.date).reduce(math.min);
  final maxDate = cells.map((cell) => cell.date).reduce(math.max);
  final maxCount = cells.first.count;
  final features = <GeoFeature>[];
  for (final cell in cells) {
    final x = _binRadius * math.sqrt(3) * (cell.hex.$1 + cell.hex.$2 / 2);
    final y = _binRadius * 1.5 * cell.hex.$2;
    final radius = _binRadius * math.sqrt(2 * cell.count / maxCount);
    // 将屏幕分箱的顶点还原为经纬度，让六边形与州界共用同一投影和缩放
    final ring = List.generate(6, (index) {
      final angle = index * math.pi / 3 - math.pi / 2;
      final point = projector.unproject(
        Offset(x + radius * math.cos(angle), y + radius * math.sin(angle)),
      )!;
      return [point.lng, point.lat];
    });
    features.add(
      geoFeature(
        id: '${cell.hex.$1}:${cell.hex.$2}',
        type: 'Polygon',
        coordinates: [
          [...ring, ring.first],
        ],
        properties: {
          'name': '${cell.count} 家门店',
          'count': cell.count,
          'medianDate': cell.date,
          'medianYear': DateTime.fromMillisecondsSinceEpoch(cell.date, isUtc: true).year,
        },
      ),
    );
  }

  final coord = CustomCoord(id: 'walmart-hexbin-map');
  const projection = GeoProjection(type: GeoProjectionType.albersUsa);
  const padding = EdgeInsets.all(16);
  return (
    minDate: minDate,
    maxDate: maxDate,
    option: ChartOption(
      coord: [coord],
      marks: [
        GeoMark(
          coordId: coord.id,
          features: states,
          fitFeatures: states,
          projection: projection,
          padding: padding,
          style: (_, _) => const PaintStyle.stroke(
            strokeColor: Color(0xff777777),
            strokeWidth: 0.5,
            strokeJoin: StrokeJoin.round,
          ),
        ),
        GeoMark(
          coordId: coord.id,
          features: features,
          fitFeatures: states,
          projection: projection,
          padding: padding,
          style: (feature, _) {
            final date = feature.properties!['medianDate'] as int;
            final color = Palette.interpolateSpectral((date - minDate) / (maxDate - minDate));
            final lab = LABColor.fromColor(color);
            return PaintStyle(
              fillColor: color,
              strokeColor: LABColor(lab.l - 18, lab.a, lab.b).toColor(),
              strokeWidth: 1,
            );
          },
          tooltip: geoTooltip(value: 'medianYear', suffix: ' 年开业中位数'),
        ),
      ],
      legend: const Legend(show: false),
      interactions: [ElementHighlight(), TooltipInteraction()],
    ),
  );
}

(int, int) _hexbinKey(Offset point) {
  // 按 d3-hexbin 的交错行网格和归一化距离判定边界归属
  final y = point.dy / (_binRadius * 1.5);
  var row = y.round();
  final x = point.dx / (_binRadius * math.sqrt(3)) - (row & 1) / 2;
  var column = x.round();
  final dy = y - row;
  if (dy.abs() * 3 > 1) {
    final dx = x - column;
    final alternateColumn = column + (x < column ? -0.5 : 0.5);
    final alternateRow = row + (y < row ? -1 : 1);
    final alternateDx = x - alternateColumn;
    final alternateDy = y - alternateRow;
    if (dx * dx + dy * dy > alternateDx * alternateDx + alternateDy * alternateDy) {
      column = (alternateColumn + (row.isOdd ? 0.5 : -0.5)).round();
      row = alternateRow;
    }
  }
  return (column - (row - (row & 1)) ~/ 2, row);
}

class _OpeningYearLegend extends StatelessWidget {
  final int minDate;
  final int maxDate;

  const _OpeningYearLegend({required this.minDate, required this.maxDate});

  @override
  Widget build(BuildContext context) {
    final firstYear = DateTime.fromMillisecondsSinceEpoch(minDate, isUtc: true).year;
    final lastYear = DateTime.fromMillisecondsSinceEpoch(maxDate, isUtc: true).year;
    return SizedBox(
      width: 260,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('开业年份中位数', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Container(
            height: 10,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: List.generate(65, (index) => Palette.interpolateSpectral(index / 64)),
              ),
            ),
          ),
          SizedBox(
            height: 24,
            child: LayoutBuilder(
              builder: (context, constraints) => Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var year = firstYear; year <= lastYear; year++)
                    if (year % 5 == 0 && DateTime.utc(year).millisecondsSinceEpoch >= minDate)
                      Positioned(
                        left:
                            (DateTime.utc(year).millisecondsSinceEpoch - minDate) /
                            (maxDate - minDate) *
                            constraints.maxWidth,
                        child: FractionalTranslation(
                          translation: const Offset(-0.5, 0),
                          child: Column(
                            children: [
                              Container(width: 1, height: 4, color: Colors.black54),
                              Text('$year', style: const TextStyle(fontSize: 10)),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
