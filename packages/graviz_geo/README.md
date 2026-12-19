# graviz_geo

[简体中文](README_zh.md) · **English** · [Graviz](../../README_en.md) · [Public API](lib/graviz_geo.dart)

Draw GeoJSON and TopoJSON with `GeoMark` on a Flutter canvas. Share coordinates to overlay basemaps, borders, routes and data points. Start with a [world choropleth](../../examples/lib/src/examples/maps/choropleth_world.dart), [bubble map](../../examples/lib/src/examples/maps/bubble_map.dart) or [projection comparison](../../examples/lib/src/examples/maps/projection_comparison.dart).

<p align="center">
  <a href="../../examples/lib/src/examples/maps/choropleth_world.dart"><img src="../../examples/assets/previews/maps/choropleth_world.png" width="31%" alt="World choropleth" title="World choropleth · View source"></a>
  <a href="../../examples/lib/src/examples/maps/bubble_map.dart"><img src="../../examples/assets/previews/maps/bubble_map.png" width="31%" alt="Bubble map" title="Bubble map · View source"></a>
  <a href="../../examples/lib/src/examples/maps/hexbin_map.dart"><img src="../../examples/assets/previews/maps/hexbin_map.png" width="31%" alt="Hexbin map" title="Hexbin map · View source"></a>
</p>

## Installation

Add the packages used below to `pubspec.yaml` and run `flutter pub get`. See the [workspace guide](../../README_en.md#dependencies) for SDK requirements and local development.

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_geo: ^0.0.1
```

## Capabilities

Projection uses `d4_geo`, a Dart port of d3-geo. The default is Equal Earth. Spherical paths go through rotation, antimeridian cutting, clipping and adaptive great-circle resampling before fitting the canvas.

- GeoJSON FeatureCollection, Feature, Point, MultiPoint, LineString, MultiLineString, Polygon, MultiPolygon and GeometryCollection
- Named TopoJSON objects, quantized coordinates, delta-encoded arcs and reversed arcs
- Sixteen projection types including Mercator, Equal Earth, Equirectangular, Natural Earth, Albers, Albers USA, conic projections and orthographic projection
- Projection center, three-axis rotation, planar rotation, reflection, standard parallels, precision, scale, translation and clipping
- Extent fitting, width fitting, explicit outlines and shared extents across layers
- Holes, antimeridian crossings, globe outlines and graticules
- Layer styles, data-driven point radii, dashed strokes and `zIndex`
- Graviz encoders, tooltips, labels, interactions, filters, updates, animation and tile caching

Orthographic projection draws a globe on the same 2D canvas.

## Draw an intercontinental route

GeoJSON uses longitude followed by latitude. This route passes through New York, London and Beijing. Both layers share a `CustomCoord` so the globe sets the extent. Place `Chart(option)` in a bounded parent and drag or zoom the map. Later snippets reuse these imports.

```dart
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

const route = '''
{
  "type": "LineString",
  "coordinates": [[-74.01, 40.71], [-0.12, 51.50], [116.41, 39.90]]
}
''';

final map = CustomCoord(id: 'map');
final option = ChartOption(
  coord: [map],
  marks: [
    GeoMark(
      coordId: map.id,
      features: [GeoSphere()],
      interactive: false,
      padding: const EdgeInsets.all(12),
    ),
    GeoMark.fromJson(
      route,
      coordId: map.id,
      style: (_, _) => const PaintStyle.stroke(
        strokeColor: Color(0xffd04a25),
        strokeWidth: 3,
      ),
    ),
  ],
  interactions: [GeoRoamInteraction(coordId: map.id), TooltipInteraction()],
);
```

Use `GeoMark.fromJson` for text, `GeoMark.fromMap` for decoded maps and `GeoMark.fromGeoObject` for geometry objects. The direct `GeoMark` constructor requires exactly one of `features` and `dataProvider`.

## Navigation and positioning

- `GeoRoamInteraction` supports dragging, inertial panning, wheel, pinch and double-tap zoom. Target a map with `coordId` and limit scale with `minZoom` and `maxZoom`. For orthographic maps, use `GeoGlobeRotateInteraction` to rotate with a drag. Disable drag panning on that view to avoid competing gestures.
- Pass a `ChartController` to `Chart(option, controller: controller)` and create `GeoController(controller, coordId: map.id)`. After layout, use `projectToScreen` and `screenToGeo` to convert between geographic and chart-local coordinates. `visibleGeoBounds` estimates the visible extent. Move the camera with `flyTo`, `fitBounds`, `fitFeature` and `resetCamera`. Dispose of both caller-owned controllers with the page.
- `strokeScaleMode`, `pointScaleMode` and `labelScaleMode` default to `GeoScaleMode.screen` for constant screen size. `world` scales linearly with the map and `dampened` follows the square root of the zoom factor.

## Large datasets and tile caching

Visible tiles are cached by default. Load large JSON strings through the async entry point.

```dart
Future<GeoMark> loadCountries(String topoJson) => GeoMark.fromJsonAsync(
  topoJson,
  object: 'countries',
  workerVertexThreshold: 4096,
  simplifyTolerance: 0.5,
  maxTextureBytes: 32 << 20,
);
```

- On native platforms, parsing can run in the background. At `workerVertexThreshold`, built-in projections can also offload fitting, projection, simplification preparation and geometry indexing. Custom projection factories run on the current isolate. On the web, Flutter’s `compute` runs on the same thread.
- `simplifyTolerance` is measured in logical pixels. Lines select Douglas–Peucker vertices by zoom level. Tiny plain filled polygons may be skipped when zoomed out. Ring clipping preserves visible holes and shared borders. Set the tolerance to zero for full detail.
- Static layers record pictures in world coordinates and rasterize visible tiles by default. The per-mark texture budget defaults to 32 MiB. `EngineConfig.maxCacheMarkTiles` caps the tile count. Use `useImageTileCache: false` for vector tiles or `tileCache: false` for direct drawing.
- Labels draw above each layer’s tiled geometry. Animation draws individual features. Partial repaints refresh intersecting tiles and relayout rebuilds the layer cache.

## TopoJSON objects

`GeoFeatureParser.parseString`, `parseMap`, `GeoMark.fromJson` and `fromMap` recognize `type: 'Topology'`. Choose a named entry from `objects` with `object`. Missing or unknown names throw `FormatException`. Try the [sample data](../../examples/assets/data/geo/d3_maps/countries-50m.json).

```dart
List<GeoFeature> readCountries(String topoJson) =>
    GeoFeatureParser.parseString(topoJson, object: 'countries');

GeoMark countryLayer(Map<String, dynamic> topology) =>
    GeoMark.fromMap(topology, object: 'countries');
```

A top-level GeometryCollection becomes a feature list. Nested collections stay together as one feature. Decoding retains IDs, properties and bounding boxes and skips null geometries. When a transform is present, points use scale and translation and arcs use delta decoding. Without it, coordinates are absolute. Arcs support reversed references and shared endpoints.

## Layer maps

Give every layer the same `CustomCoord.id`. Implicit fitting combines the full data of all map layers on that coordinate system. Runtime filters leave the extent stable. Changing the basemap triggers relayout of dependent overlays. The first implicitly fitted layer supplies projection, padding and winding settings. Explicit `fitFeatures` layers use their own settings. A zero `zIndex` uses declaration order. Other values specify a drawing level.

```dart
ChartOption buildMap(List<GeoFeature> regions, List<GeoFeature> locations) {
  final coord = CustomCoord(id: 'map');
  const projection = GeoProjection(type: GeoProjectionType.equalEarth);

  return ChartOption(
    coord: [coord],
    marks: [
      GeoMark(
        coordId: coord.id,
        features: [GeoSphere()],
        interactive: false,
        projection: projection,
        style: (_, _) => const PaintStyle.fill(fillColor: Color(0xFFE8F1F7)),
      ),
      GeoMark(
        coordId: coord.id,
        features: regions,
        projection: projection,
      ),
      GeoMark(
        coordId: coord.id,
        features: GeoMark.graticule(),
        interactive: false,
        projection: projection,
        style: (_, _) => const PaintStyle.stroke(
          strokeColor: Color(0x553F7FDE),
          strokeWidth: 0.5,
        ),
      ),
      GeoMark(
        coordId: coord.id,
        features: locations,
        projection: projection,
        pointRadiusMapper: (feature, _) =>
            (feature.properties?['radius'] as num?)?.toDouble() ?? 3,
        zIndex: 10,
      ),
    ],
    interactions: [GeoRoamInteraction(coordId: coord.id), ElementHighlight(), TooltipInteraction()],
  );
}
```

To fix the extent, set `fitFeatures: regions` on every layer. Without a `coordId`, each custom mark gets its own coordinate system.

## Encodings, labels and tooltips

Use `Encoder<GeoFeature>` to read `feature.properties`. Scales apply to `Dim.style`, `Dim.opacity`, `Dim.label` and `Dim.width`. Encoded width is the point diameter in pixels and takes precedence over `pointRadiusMapper` and `pointRadius`. Geometry determines position.

```dart
GeoMark namedRegions(List<GeoFeature> regions) => GeoMark(
  features: regions,
  labelAnchor: GeoLabelAnchor.visualCenter,
  encoders: [
    Encoder.of(
      dim: Dim.label,
      accessor: (feature, _) => feature.properties?['name'],
    ),
  ],
  label: DataLabel.of(
    dim: Dim.label,
    position: (_) => LabelPosition.center,
  ),
  tooltip: Tooltip(
    transitionDuration: Duration.zero,
    item: TooltipItemSpec.field(valueDim: Dim.label),
  ),
);
```

Each feature has one `LeafElement` and is available as `element.datum.origin`. Parts of a MultiPolygon or GeometryCollection share a hit target, label and tooltip. Centered labels use the projected centroid by default. `GeoLabelAnchor.visualCenter` places polygon labels in the main region. Exclude decorations from hit testing with `interactive: false`.

Hover queries an R-tree of feature bounds. Complex polygons index edges during projection to narrow the winding calculation. Large geometry collections also filter candidates by part bounds.

Use `layerStyle` for separate point, line and polygon styles or `style` for a common callback. A `Dim.style` encoding overrides layer styling. For outlines only, use `PaintStyle.stroke`.

## Projection utilities

Pass a nonempty region list to `mercator`. Call `buildFeature(feature)` on the builder for a path or `centroid(feature)` for its center.

```dart
GeoPathBuilder mercator(List<GeoFeature> regions) => GeoPathBuilder(
  bounds: const Rect.fromLTWH(0, 0, 800, 500),
  features: regions,
  projection: GeoProjection(
    type: GeoProjectionType.mercator,
    rotate: [-110, 0],
    precision: 0.3,
    fit: GeoFit.extent,
  ),
);
```

- `GeoFit.extent` centers and fits the padded canvas proportionally.
- `GeoFit.width` fits the width and allows vertical overflow while keeping the map centered.
- `GeoFit.none` keeps the original projection size. Explicit `scale` and `translate` override the fit result in any mode.
- `project` maps a point directly. `projectVisible` also applies path clipping. `unproject` recovers geographic coordinates.
- `GeoProjectionType.identity` accepts planar coordinates without spherical cutting or resampling.
- `GeoProjection.factory` supplies a custom `d4_geo.GeoProjection`.

Angles are in degrees. Translation, point radii, clip extents and precision use pixels. `center` sets the projection center and `rotate` controls spherical rotation. Conic projections accept `parallels`. Albers USA is a composite projection with size, precision, scale and translation controls.

## Data conventions

`normalizeWinding` defaults to true. It converts typical outer rings and holes to d3-geo’s spherical winding convention. Rings around a pole keep their original order to preserve spherical complement semantics. For areas larger than a hemisphere, such as oceans, supply d3-geo winding and set `normalizeWinding: false`.

`GeoSphere` represents the globe outline and can be decoded from `{"type": "Sphere"}`. Features with null geometry are ignored.

For dynamic layers, supply a `DataProvider<GeoFeature>`. Use unique, stable feature IDs or a provider `idGetter` to match features across updates and animations.

## License

[BSD-3-Clause](LICENSE)
