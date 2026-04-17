import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:geotypes/geotypes.dart' as gt;
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

void main() {
  test('parse feature collection and build paths', () {
    const geoJson = '''
{
  "type": "FeatureCollection",
  "features": [
    {
      "type": "Feature",
      "id": "a",
      "properties": {"name": "A"},
      "geometry": {
        "type": "Polygon",
        "coordinates": [[[100, 0], [101, 0], [101, 1], [100, 1], [100, 0]]]
      }
    }
  ]
}
''';

    final features = GeoFeatureParser.parseString(geoJson);

    expect(features, hasLength(1));
    expect(features.first.id, 'a');
    expect(features.first.properties?['name'], 'A');
    final polygon = features.first.geometry as gt.Polygon;
    expect(polygon.coordinates.single, hasLength(5));

    final builder = GeoPathBuilder(
      bounds: const Rect.fromLTWH(0, 0, 200, 100),
      features: features,
      projection: const GeoProjection(type: GeoProjectionType.equirectangular),
    );
    final path = builder.buildPolygon(polygon);

    final bounds = path.getBounds();
    expect(bounds.left, closeTo(50, 0.01));
    expect(bounds.top, closeTo(0, 0.01));
    expect(bounds.width, closeTo(100, 0.01));
    expect(bounds.height, closeTo(100, 0.01));
  });

  test('configure layer styles separately', () {
    final feature = gt.Feature<gt.GeometryObject>(
      geometry: gt.Polygon(
        coordinates: [
          [
            gt.Position(0, 0),
            gt.Position(1, 0),
            gt.Position(1, 1),
            gt.Position(0, 0),
          ],
        ],
      ),
    );
    final mark = GeoMark(
      features: [feature],
      layerStyle: GeoLayerStyle(
        polygon: (_, _) => const PaintStyle(fillColor: Color(0x11000000)),
        line: (_, _) => const PaintStyle(strokeColor: Color(0x22000000)),
        point: (_, _) => const PaintStyle(fillColor: Color(0x33000000)),
      ),
    );

    expect(
      mark.layerStyle.polygon(feature, 0).fillColor,
      const Color(0x11000000),
    );
    expect(
      mark.layerStyle.line(feature, 0).strokeColor,
      const Color(0x22000000),
    );
    expect(
      mark.layerStyle.point(feature, 0).fillColor,
      const Color(0x33000000),
    );
  });
}
