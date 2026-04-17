# Graviz extension-package routing

Use this reference when a chart request touches a package next to `packages/graviz`. Verify the package's current public exports and README before relying on a constructor or option because extension APIs evolve separately from the core package.

## Package map

| Package | Use it for | Primary entry points | Data and layout contract | Examples |
| --- | --- | --- | --- | --- |
| `graviz_graph` | Network, force, Sankey, chord, radial, dagre, MDS, and other graph layouts | `GraphMark<V, E>`, `GraphLayout`, `ConstGraphDataProvider`, `GraphNodePinInteraction`, `GraphFocusInteraction` | The provider owns a `Graph<V, E>`. The mark renders vertices and edges from a package layout. Use `CustomCoord`, preserve vertex IDs, and use `markId` for graph interactions. | `../../../../../examples/lib/src/examples/relationships/flow/sankey.dart`, `relationships/flow/chord.dart`, `relationships/network/force/force_graph.dart`, `relationships/network/mds.dart` |
| `graviz_tree` | Tree, dendrogram, radial tree, mind map, treemap, sunburst, partition, flame, and circle packing | `TreeMark<D>`, `TreeMapMark<D>`, `TreeDataProvider`, `TreeD3Layout`, `SunburstTransform`, `RectTreeMapLayout`, `PackLayout` | The provider exposes `TreeNode<D>` values and requires a stable `idGetter`. The layout computes node and edge geometry. Use tree interactions for hit testing, selection, expansion, and drill-down. | `../../../../../examples/lib/src/examples/relationships/tree/tree.dart`, `relationships/tree/radial_tree.dart`, `relationships/treemap/treemap.dart`, `relationships/sunburst/visit_sequence_sunburst.dart` |
| `graviz_geo` | GeoJSON, TopoJSON, projections, choropleths, bubble maps, paths, points, and map overlays | `GeoMark`, `GeoFeatureParser`, `GeoProjection`, `GeoLayerStyle`, `GeoMark.fromJson`, `GeoMark.fromMap` | The mark receives `GeoFeature` objects and uses `GeoLayout`. Geometry supplies map positions. Use Geo encoders for feature properties. Multiple layers that share a projection should use one `CustomCoord` and the same `coordId`, with `zIndex` for draw order. | `../../../../../examples/lib/src/examples/maps/bubble_map.dart`, `maps/choropleth_world.dart`, `maps/london_tube_lines.dart`, `maps/hexbin_map.dart` |
| `graviz_constraint` | Constraint-based positioning of ordinary marks and graph nodes | `ConstraintLayout<D>`, `ConstraintBox<D>`, `GraphConstraintLayout<V, E>` | Business data extends `ConstraintData` and configures a generated `ConstraintNode`. Attach `ConstraintLayout` to an existing `PointMark` or `RectMark`. Attach `GraphConstraintLayout` to `GraphMark`. The existing Mark remains responsible for rendering and interaction. | Search `../../../../../examples` and package tests for `ConstraintLayout` or `GraphConstraintLayout` when adding examples. |
| `graviz_venn` | Area-proportional Venn and Euler diagrams | `vennMark`, `VennMarkLayout`, `VennData`, `VennShapeSpec` | `vennMark` creates a `ShapeMark<VennData>` and computes geometry from the actual plot size. The layout owns position and shape channels. Add style, label, tooltip, and state encoders. Recalculate through the mark/provider lifecycle when data changes. | Search `../../../../../examples` and `packages/graviz_venn` tests for `vennMark` and `VennData`. |
| `graviz_word_cloud` | Word placement and collision-aware word-cloud layout | `WordCloud`, `WeightedWord`, `WordCloudResult` | The public package export currently exposes `WordCloud` as a layout engine that needs the available `CanvasSize`. The repository also contains an internal `WordCloudLayout` integration, so inspect its export and usage before depending on it. Use the standalone painter for the public standalone example. | `../../../../../examples/lib/src/examples/charts/text/word_cloud_canvas.dart` |
| `graviz_svg` | SVG assets inside Graviz shapes | `SvgShapeSpec`, `SvgShape` | Put `SvgShapeSpec` in `Dim.shape` on an existing mark and use the package's shape builder through the mark. Keep position and size in Graviz channels. | Search `../../../../../examples` for `SvgShapeSpec`. |
| `graviz_lottie` | Lottie assets inside animated Graviz shapes | `LottieShapeSpec`, `lottieShapeBuilder`, `LottieShape` | Put `LottieShapeSpec` in `Dim.shape` on an existing mark, set width/height encoders when needed, and pass `lottieShapeBuilder` to the mark. Keep chart animation and asset loading concerns separate. | `../../../../../examples/lib/src/examples/animation/lottie/lottie.dart` |
| `graviz_scale` | Shared numeric, categorical, time, and color scale behavior | `ScaleSpec`, scale types, tick and interpolation APIs | Reuse the package's scale inference and ranges through encoder `scale` values. Do not duplicate domain, tick, or interpolation logic in a chart-specific helper. | Core examples under `../../../../../examples/lib/src/examples/charts` |

## Combination rules

### Core marks with extension layouts

Use an extension layout when it supplies geometry while a core mark already supplies the desired shape, label, tooltip, animation, and interaction behavior. The constraint package is the clearest example.

```dart
final mark = PointMark<Item>(
  dataProvider: ConstDataProvider(items, idGetter: (item) => item.id),
  encoders: const [],
  layoutTransform: const ConstraintLayout<Item>(),
  defaultShape: ShapeSpec.rect,
);
```

The same composition rule applies to `GraphMark` with `GraphConstraintLayout`. Keep graph vertices and edges in the graph provider and let the constraint layout position the vertices.

### Extension marks with core overlays

Layer a package mark with core annotations or overlays when they share a coordinate and visual bounds. Examples include a `GeoMark` with a core `TextMark`, or a `GraphMark` with a core annotation mark. Set matching `coordId` values and use compatible scale or coordinate settings.

### Multiple package marks

Use a shared explicit coordinate when package marks must align. Geo layers commonly share a `CustomCoord(id: 'map')`. Graph and tree marks usually own their layout space and should be combined only when their coordinate and interaction behavior are understood from the implementation.

### Asset shapes

Use SVG or Lottie as a shape on an existing core Mark. This keeps chart positioning, hit testing, labels, and tooltips on the Mark runtime. Supply `shapeBuilder` and the package-specific `ShapeSpec` exactly as the package export requires.

## Package-specific checks

- Graph layouts may be static or dynamic. Confirm whether a layout needs a `GraphMark` interaction, a `CustomCoord`, or a refresh after changing layout options.
- Tree and treemap layouts depend on hierarchy construction, node IDs, value functions, and visibility settings such as `onlyDrawLeaf` or `maxVisibleDepth`.
- Geo layers use projection and fitting rather than x/y scales. Shared map layers need compatible `projection`, `padding`, and fitting configuration.
- Constraint layouts solve generated nodes from business data. Do not pass `ConstraintNode` objects as the business data source.
- Venn region bounds come from the layout. Width and height encoders do not resize a Venn region.
- Word-cloud placement depends on the available view size. Re-run layout when the size changes.
- SVG and Lottie resources can load asynchronously. A valid position does not imply that the asset has finished loading.
