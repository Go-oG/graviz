import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

void main() {
  final coord = CustomCoord(id: 'globe');
  final projection = GeoProjection(
    type: GeoProjectionType.orthographic,
    rotate: [-15, -20],
  );
  const padding = EdgeInsets.all(16);

  // 经纬度按经度在前、纬度在后的顺序连接伦敦、开罗和开普敦
  const cities = [
    [-0.12, 51.50],
    [31.24, 30.04],
    [18.42, -33.92],
  ];
  final option = ChartOption(
    coord: [coord],
    marks: [
      GeoMark(
        coordId: coord.id,
        features: [GeoSphere()],
        projection: projection,
        padding: padding,
        style: (_, _) => const PaintStyle.fill(fillColor: Color(0xFFEAF4FC)),
      ),
      GeoMark(
        coordId: coord.id,
        features: GeoMark.graticule(),
        projection: projection,
        padding: padding,
        style: (_, _) => const PaintStyle.stroke(
          strokeColor: Color(0xFF92B1CF),
          strokeWidth: 0.6,
        ),
      ),
      GeoMark.fromMap(
        const {'type': 'LineString', 'coordinates': cities},
        coordId: coord.id,
        projection: projection,
        padding: padding,
        style: (_, _) => const PaintStyle.stroke(
          strokeColor: Color(0xFFE45A30),
          strokeWidth: 3,
        ),
      ),
      GeoMark.fromMap(
        const {'type': 'MultiPoint', 'coordinates': cities},
        coordId: coord.id,
        projection: projection,
        padding: padding,
        pointRadius: 5,
        style: (_, _) => const PaintStyle(
          fillColor: Color(0xFFE45A30),
          strokeColor: Color(0xFFFFFFFF),
          strokeWidth: 2,
        ),
      ),
    ],
    legend: Legend.none,
    interactions: [GeoRoamInteraction(coordId: coord.id)],
  );

  runApp(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      debugShowCheckedModeBanner: false,
      builder: (_, _) => ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SafeArea(
          child: Center(
            child: SizedBox(width: 540, height: 540, child: Chart(option)),
          ),
        ),
      ),
    ),
  );
}
