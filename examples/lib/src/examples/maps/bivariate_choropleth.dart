import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart' hide Tooltip;
import 'package:material_ui/material_ui.dart' as material show Tooltip;
import 'package:graviz/graviz.dart' hide Align, Stack;
import 'package:graviz_geo/graviz_geo.dart';

import '../../model/base.dart';
import '../source_code.g.dart';

const _mapAsset = 'assets/data/geo/d3_maps/counties-albers-10m.json';
const _ratesAsset = 'assets/data/observable/unemployment.csv';
const _levels = ['低', '中', '高'];

// 迁移自 Mike Bostock 的 https://observablehq.com/@d3/bivariate-choropleth
final bivariateChoroplethExample = ExampleItem.of(
  '双变量分级地图',
  'assets/previews/maps/bivariate_choropleth.png',
  sourceCode: exampleSources['maps/bivariate_choropleth.dart']!,
  builder: (_) => const _BivariateChoropleth(),
);

enum _ColorScheme {
  rdBu('RdBu', [
    Color(0xFFE8E8E8),
    Color(0xFFE4ACAC),
    Color(0xFFC85A5A),
    Color(0xFFB0D5DF),
    Color(0xFFAD9EA5),
    Color(0xFF985356),
    Color(0xFF64ACBE),
    Color(0xFF627F8C),
    Color(0xFF574249),
  ]),
  buPu('BuPu', [
    Color(0xFFE8E8E8),
    Color(0xFFACE4E4),
    Color(0xFF5AC8C8),
    Color(0xFFDFB0D6),
    Color(0xFFA5ADD3),
    Color(0xFF5698B9),
    Color(0xFFBE64AC),
    Color(0xFF8C62AA),
    Color(0xFF3B4994),
  ]),
  gnBu('GnBu', [
    Color(0xFFE8E8E8),
    Color(0xFFB5C0DA),
    Color(0xFF6C83B5),
    Color(0xFFB8D6BE),
    Color(0xFF90B2B3),
    Color(0xFF567994),
    Color(0xFF73AE80),
    Color(0xFF5A9178),
    Color(0xFF2A5A5B),
  ]),
  puOr('PuOr', [
    Color(0xFFE8E8E8),
    Color(0xFFE4D9AC),
    Color(0xFFC8B35A),
    Color(0xFFCBB8D7),
    Color(0xFFC8ADA0),
    Color(0xFFAF8E53),
    Color(0xFF9972AF),
    Color(0xFF976B82),
    Color(0xFF804D36),
  ]);

  final String label;
  final List<Color> colors;

  const _ColorScheme(this.label, this.colors);
}

typedef _MapData = ({List<GeoFeature> counties, List<GeoFeature> borders});

class _BivariateChoropleth extends StatefulWidget {
  const _BivariateChoropleth();

  @override
  State<_BivariateChoropleth> createState() => _BivariateChoroplethState();
}

class _BivariateChoroplethState extends State<_BivariateChoropleth> {
  late Future<_MapData> _data = _loadData();
  _ColorScheme _scheme = _ColorScheme.buPu;
  ChartOption? _option;
  double? _chartWidth;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              const Text('Color scheme'),
              const SizedBox(width: 12),
              DropdownButton<_ColorScheme>(
                value: _scheme,
                items: [
                  for (final scheme in _ColorScheme.values)
                    DropdownMenuItem(value: scheme, child: Text(scheme.label)),
                ],
                onChanged: (scheme) {
                  if (scheme == null || scheme == _scheme) return;
                  setState(() {
                    _scheme = scheme;
                    _option = null;
                  });
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<_MapData>(
            future: _data,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: () => setState(() => _data = _loadData()),
                    child: const Text('地图数据加载失败，点击重试'),
                  ),
                );
              }
              final data = snapshot.data;
              if (data == null) return const Center(child: CircularProgressIndicator());
              return Center(
                child: AspectRatio(
                  aspectRatio: 975 / 610,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      if (_chartWidth != width) {
                        _chartWidth = width;
                        _option = null;
                      }
                      final scale = width / 975;
                      _option ??= _buildChart(data, _scheme, scale);
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          Chart(_option!, key: ValueKey((_scheme, width))),
                          Positioned(
                            left: 775 * scale,
                            top: 360 * scale,
                            width: 190 * scale,
                            height: 190 * scale,
                            child: _BivariateLegend(scheme: _scheme),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

Future<_MapData> _loadData() async {
  final [map, rates] = await Future.wait([
    rootBundle.loadString(_mapAsset),
    rootBundle.loadString(_ratesAsset),
  ]);
  final topology = jsonDecode(map) as Map<String, dynamic>;
  final values = <String, ({double diabetes, double obesity})>{};
  for (final row in await CSVDataProvider(rates).onBuildDataTable()) {
    final diabetes = double.tryParse('${row['diabetes']}');
    final obesity = double.tryParse('${row['obesity']}');
    if (diabetes == null || obesity == null || !diabetes.isFinite || !obesity.isFinite) continue;
    values['${row['county']}'.padLeft(5, '0')] = (diabetes: diabetes, obesity: obesity);
  }

  final diabetes = QuantileScale<int>(
    domain: values.values.map((value) => value.diabetes).toList(),
    range: [0, 1, 2],
  );
  final obesity = QuantileScale<int>(
    domain: values.values.map((value) => value.obesity).toList(),
    range: [0, 1, 2],
  );
  final states = {
    for (final state in (topology['objects']['states']['geometries'] as List))
      '${state['id']}': state['properties']['name'],
  };
  final counties = <GeoFeature>[];
  for (final county in GeoFeatureParser.parseMap(topology, object: 'counties')) {
    final id = '${county.id}'.padLeft(5, '0');
    final value = values[id];
    final x = value == null ? null : diabetes.map(value.diabetes);
    final y = value == null ? null : obesity.map(value.obesity);
    counties.add(
      GeoFeature(
        id: county.id,
        geometry: county.geometry,
        properties: {
          ...?county.properties,
          'name': '${county.properties?['name']}, ${states[id.substring(0, 2)]}',
          'colorIndex': x == null || y == null ? null : y + x * 3,
          'description': value == null
              ? 'N/A'
              : '${value.diabetes}% Diabetes（${_levels[x!]}）\n'
                    '${value.obesity}% Obesity（${_levels[y!]}）',
        },
      ),
    );
  }
  return (counties: counties, borders: _stateBorders(topology));
}

List<GeoFeature> _stateBorders(Map<String, dynamic> topology) {
  final owners = <int, Set<int>>{};
  void visit(Object arcs, int state) {
    if (arcs is List) {
      for (final arc in arcs) {
        visit(arc as Object, state);
      }
    } else {
      final index = arcs as int;
      owners.putIfAbsent(index < 0 ? ~index : index, () => {}).add(state);
    }
  }

  final states = topology['objects']['states']['geometries'] as List;
  for (var i = 0; i < states.length; i++) {
    visit(states[i]['arcs'] as Object, i);
  }
  // 只绘制不同州共用的拓扑弧段，与 topojson.mesh 的内部州界筛选一致
  return GeoFeatureParser.parseMap({
    ...topology,
    'objects': {
      'borders': {
        'type': 'MultiLineString',
        'arcs': [
          for (final entry in owners.entries)
            if (entry.value.length > 1) [entry.key],
        ],
      },
    },
  }, object: 'borders');
}

ChartOption _buildChart(_MapData data, _ColorScheme scheme, double scale) {
  final coord = CustomCoord();
  // 原始县界已经投影为屏幕坐标，按原例画布比例缩放，保留阿拉斯加和夏威夷插图
  final projection = GeoProjection(
    type: GeoProjectionType.identity,
    fit: GeoFit.none,
    scale: scale,
  );
  return ChartOption(
    coord: [coord],
    marks: [
      GeoMark(
        coordId: coord.id,
        features: data.counties,
        projection: projection,
        animation: AnimationSpec.none,
        style: (feature, _) {
          final index = feature.properties?['colorIndex'] as int?;
          return PaintStyle.fill(
            fillColor: index == null ? const Color(0xFFCCCCCC) : scheme.colors[index],
          );
        },
        tooltip: Tooltip(
          transitionDuration: Duration.zero,
          item: TooltipItemSpec.mapper((context, view, element, tooltip) {
            final node = element as LeafElement;
            final feature = node.datum.origin as GeoFeature;
            final description = feature.properties!['description'] as String;
            return TooltipItem(
              title: feature.properties!['name'] as String,
              desc: description,
              value: description,
              element: node,
              markIndex: node.datum.markIndex,
              shape: node.generateShapeType(),
              style: node.style,
              titleStyle: tooltip.getTitleStyle(context),
              descStyle: tooltip.getItemDescStyle(context),
            );
          }),
        ),
      ),
      GeoMark(
        coordId: coord.id,
        features: data.borders,
        projection: projection,
        animation: AnimationSpec.none,
        style: (_, _) => PaintStyle.stroke(
          strokeColor: Colors.white,
          strokeWidth: scale,
          strokeJoin: StrokeJoin.round,
        ),
      ),
    ],
    legend: const Legend(show: false),
    interactions: [
      TooltipInteraction(
        filter: (item) =>
            (item.element.datum.origin as GeoFeature).properties?.containsKey('colorIndex') == true,
      ),
    ],
  );
}

class _BivariateLegend extends StatelessWidget {
  final _ColorScheme scheme;

  const _BivariateLegend({required this.scheme});

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      child: SizedBox(
        width: 190,
        height: 190,
        child: Stack(
          children: [
            Positioned(
              left: 59,
              top: 54,
              child: Transform.rotate(
                angle: -math.pi / 4,
                child: SizedBox.square(
                  dimension: 72,
                  child: Stack(
                    children: [
                      for (var i = 0; i < 3; i++)
                        for (var j = 0; j < 3; j++)
                          Positioned(
                            left: i * 24,
                            top: (2 - j) * 24,
                            width: 24,
                            height: 24,
                            child: material.Tooltip(
                              message: 'Diabetes（${_levels[j]}）\nObesity（${_levels[i]}）',
                              child: ColoredBox(color: scheme.colors[j * 3 + i]),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ),
            const Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: _LegendAxesPainter())),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendAxesPainter extends CustomPainter {
  const _LegendAxesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(95, 90);
    canvas.rotate(-math.pi / 4);
    canvas.translate(-36, -36);
    final paint = Paint()
      ..color = Colors.black
      ..strokeWidth = 1.5;
    void arrow(Offset start, Offset end) {
      canvas.drawLine(start, end, paint);
      final direction = (end - start) / (end - start).distance;
      final normal = Offset(-direction.dy, direction.dx);
      canvas.drawPath(
        Path()
          ..moveTo(end.dx + direction.dx * 3, end.dy + direction.dy * 3)
          ..lineTo(
            end.dx - direction.dx * 6 + normal.dx * 3,
            end.dy - direction.dy * 6 + normal.dy * 3,
          )
          ..lineTo(
            end.dx - direction.dx * 6 - normal.dx * 3,
            end.dy - direction.dy * 6 - normal.dy * 3,
          )
          ..close(),
        paint,
      );
    }

    arrow(const Offset(0, 72), const Offset(72, 72));
    arrow(const Offset(0, 72), Offset.zero);
    void text(String label, Offset position, {double angle = 0}) {
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            fontFamily: 'NotoSansSC',
            color: Colors.black,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(position.dx, position.dy);
      canvas.rotate(angle);
      painter.paint(canvas, Offset(-painter.width / 2, 0));
      canvas.restore();
      painter.dispose();
    }

    text('Diabetes', const Offset(-6, 36), angle: math.pi / 2);
    text('Obesity', const Offset(36, 78));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LegendAxesPainter oldDelegate) => false;
}
