# Choosing a Graviz Mark

Choose the geometry that matches the intended layout. Then verify the coordinate and transform assumptions in the implementation.

## Selection guide

Choose an extension-package mark first when the data is inherently a graph, hierarchy, map, constraint model, Venn model, or asset-backed shape. Use the core marks below for ordinary tabular rows and for layers that compose with those package marks.

- Use `PointMark` for independent observations.
- Use `LineMark` for an ordered path. Add `Dim.series` when each series needs its own path and inspect `LineLayout` sorting when the input order is not already correct.
- Use `AreaMark` when the path encloses a filled region. Use stacking, normalization, or a baseline transform when the area is derived from multiple series.
- Use `IntervalMark` for bars, columns, pies, radial bars, and funnel stages. In polar coordinates it is the standard sector geometry. `IntervalMark.funnel` supplies funnel-specific shape behavior.
- Use `RangeMark`, `RangeXMark`, or `RangeYMark` for highlighted intervals or bands that span one axis.
- Use `CellMark` for a rectangular category grid. Use its band behavior when every cell should fill its category slot.
- Use `BoxMark` for pre-grouped statistical observations. Feed the box statistics in one positional list and the category or secondary extent in the other list.
- Use `TextMark` for standalone text. Use `TextMark.of` for fixed annotations and a dynamic `TextMark` when text and position come from each row.
- Use `RectMark` for explicit rectangular bounds and `ShapeMark` for arbitrary registered shapes at points.
- Use `PolygonMark` when one datum contains multiple x/y positions that form a closed polygon.
- Use `VectorMark` for a directed segment with rotation and size. Use `LinkMark` for a start/end connection with optional arrow and `ConnectorMark` for orthogonal routing.
- Use `DensityMark` only when KDE-derived data is the intended geometry. For a manually prepared density series, an `AreaMark` is usually closer to the actual input model.
- Use `AggregateMark` for custom aggregation that outputs a shape through `AggregateLayout`. It is a custom-coordinate mark and follows a different data flow from ordinary positional marks.

## Combining marks

Layer marks in one `ChartOption` when they share a coordinate and their scales should align. The examples use an area plus line, a link plus point, and an interval plus text in this way.

Use the same field accessors and compatible `ScaleSpec` values for marks that should share a scale. Use `scaleId` when several marks need an explicitly shared scale key. Use separate coordinates and `coordId` when two marks must have independent axes or coordinate behavior.

Use `DodgeTransform` for grouped intervals that should appear side by side. Use `StackMarkTransform` for stacked intervals and areas. Add `GroupXTransform`, `GroupYTransform`, or a reducer before selecting a mark when the raw rows contain multiple observations for one visual element.

For package compositions, keep the package layout responsible for its native geometry and add core marks for annotations or overlays. Examples include a `GeoMark` plus `TextMark`, a `GraphMark` plus an annotation mark, or a constraint layout attached to an existing `PointMark` or `RectMark`. Read [extension-packages.md](extension-packages.md) before introducing a custom layout or renderer.

## Coordinate choices

- `Cartesian` is the default for point, line, area, interval, range, cell, box, text, rectangle, shape, vector, link, connector, and density marks.
- `Polar` maps one visual axis to angle and the other to radius. `Theta` is a transposed polar coordinate whose radius mapping can cover the full normalized range. `Radar` builds on the polar view with radar axis behavior.
- A mark's `expectedCoordType` helps `ChartOption` create a coordinate automatically. It does not override an explicit `coord` list. For an interval pie or radial chart, pass `coord: [Polar(...)]` and make sure the mark resolves to that coordinate.
- Use `coordId` on a mark when several coordinates are present. The id must exactly match one item in `ChartOption.coord`.

## Example patterns

The repository examples provide the most reliable syntax for each chart family.

| Goal | Example |
| --- | --- |
| Basic point and style channels | `../../../../../examples/lib/src/examples/charts/point/point_basic.dart` |
| Point labels and custom label channel | `../../../../../examples/lib/src/examples/charts/point/point_label.dart` |
| Line with explicit series | `../../../../../examples/lib/src/examples/charts/line/line_series.dart` |
| Area layered with line | `../../../../../examples/lib/src/examples/charts/area/area_basic.dart` |
| Cartesian interval and stacking | `../../../../../examples/lib/src/examples/charts/bar/bar_basic.dart` and `../../../../../examples/lib/src/examples/charts/bar/bar_basic_stacked.dart` |
| Polar interval and axis configuration | `../../../../../examples/lib/src/examples/components/axis/axis_polar.dart` and `../../../../../examples/lib/src/examples/charts/pie/pie_donut_text.dart` |
| Cell heatmap | `../../../../../examples/lib/src/examples/charts/heatmap/cell_heatmap.dart` |
| Box statistics | `../../../../../examples/lib/src/examples/charts/box/boxplot_1d.dart` |
| Link and point overlay | `../../../../../examples/lib/src/examples/charts/point/point_dot.dart` |
| Vector channels | `../../../../../examples/lib/src/examples/charts/vector/wind.dart` |
