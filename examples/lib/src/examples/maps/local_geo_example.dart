import 'dart:convert';

import 'package:material_ui/material_ui.dart' hide Tooltip;
import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart' hide Stack;
import 'package:graviz_geo/graviz_geo.dart';

const d3GeoAssets = 'assets/data/geo/d3_maps';

class LocalGeoScene {
  final ChartOption option;
  final Size size;
  final List<Widget> overlays;

  const LocalGeoScene({required this.option, required this.size, this.overlays = const []});
}

/// 加载本地地图数据，并按原示例画布比例缩放地图、气泡与图例
class LocalGeoExample extends StatefulWidget {
  final Future<LocalGeoScene> Function() load;

  const LocalGeoExample({super.key, required this.load});

  @override
  State<LocalGeoExample> createState() => _LocalGeoExampleState();
}

class _LocalGeoExampleState extends State<LocalGeoExample> {
  late Future<LocalGeoScene> _scene = widget.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LocalGeoScene>(
      future: _scene,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => _scene = widget.load()),
              child: const Text('地图数据加载失败，点击重试'),
            ),
          );
        }
        final scene = snapshot.data;
        if (scene == null) return const Center(child: CircularProgressIndicator());
        return Center(
          child: FittedBox(
            child: SizedBox(
              width: scene.size.width,
              height: scene.size.height,
              child: Stack(
                fit: StackFit.expand,
                children: [Chart(scene.option), ...scene.overlays],
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<Map<String, dynamic>> loadLocalGeoJson(String file) async =>
    jsonDecode(await rootBundle.loadString('$d3GeoAssets/$file')) as Map<String, dynamic>;

Future<List<Map<String, Object?>>> loadLocalGeoCsv(String file) async {
  final text = (await rootBundle.loadString('$d3GeoAssets/$file')).replaceFirst('\uFEFF', '');
  final provider = CSVDataProvider(text);
  try {
    await provider.init();
    return provider.value.toList();
  } finally {
    provider.dispose();
  }
}

/// 只绘制多个区域共用的拓扑弧段，避免在海岸线和小岛边缘额外描边
List<GeoFeature> localGeoBorders(Map<String, dynamic> topology, String object) {
  final geometry = (topology['objects'] as Map)[object] as Map;
  final owners = <int, Set<int>>{};
  void visit(Object? arcs, int owner) {
    if (arcs is int) {
      owners.putIfAbsent(arcs < 0 ? ~arcs : arcs, () => {}).add(owner);
    } else if (arcs is List) {
      for (final arc in arcs) {
        visit(arc, owner);
      }
    }
  }

  final geometries = geometry['geometries'] as List;
  for (var index = 0; index < geometries.length; index++) {
    visit((geometries[index] as Map)['arcs'], index);
  }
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

class GeoColorLegend extends StatelessWidget {
  final String title;
  final List<Color> colors;
  final double min;
  final double max;
  final List<num> ticks;
  final bool discrete;

  const GeoColorLegend({
    super.key,
    required this.title,
    required this.colors,
    required this.min,
    required this.max,
    required this.ticks,
    this.discrete = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      height: 46,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            height: 10,
            child: discrete
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final color in colors) Expanded(child: ColoredBox(color: color)),
                    ],
                  )
                : DecoratedBox(
                    decoration: BoxDecoration(gradient: LinearGradient(colors: colors)),
                  ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final tick in ticks)
                    Positioned(
                      left: (tick - min) / (max - min) * constraints.maxWidth,
                      child: FractionalTranslation(
                        translation: const Offset(-0.5, 0),
                        child: Column(
                          children: [
                            Container(width: 1, height: 4, color: Colors.black54),
                            Text(tick.toStringAsFixed(0), style: const TextStyle(fontSize: 10)),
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
