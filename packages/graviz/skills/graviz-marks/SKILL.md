---
name: graviz-marks
description: Use when creating, reviewing, or debugging Graviz charts that choose or combine core marks, extension-package marks, encoders, data providers, coordinates, layouts, transforms, or shape builders.
---

# Graviz mark development

Use this skill for chart work involving `ChartOption.marks`, `Mark`, `Encoder`, `DataProvider`, coordinates, mark transforms, mark layouts, or extension packages in the Graviz workspace.

## Design priority

When creating a chart, follow this order of preference.

1. Start with existing Graviz components and marks, composing marks, transforms, coordinates, labels, interactions, and shape specifications in one `ChartOption`.
2. Reuse an existing extension-package mark or layout when it already models the requested geometry or data structure.
3. Add a custom `ShapeBuilder`, `ShapeSpec`, or `MarkLayout` only when the existing primitives cannot express the geometry. Preserve Graviz's `Mark`, encoder, runtime, interaction, animation, and data-provider contracts in that extension.
4. Create a new Mark class only after checking the core marks and the sibling packages listed in [extension-packages.md](references/extension-packages.md).

Keep a supported package mark as the entry point for its native geometry. Use a custom renderer when the package exposes it as the intended entry point, such as the standalone `WordCloud` engine or SVG/Lottie `ShapeSpec` integration.

## Discovery workflow

- Read the relevant Mark, layout, transform, or shape-builder implementation before proposing an API call. The implementation defines required channels, generated ranges, coordinate expectations, and lifecycle behavior.
- Search the sibling package README, public export file, tests, and the repository examples before designing a new combination. The examples module is at `../../../../examples` relative to this skill directory and at `../../examples` from the `packages/graviz` package directory.
- Classify the requested chart by its data structure before choosing geometry. Use ordinary rows for core marks, graph vertices and edges for `graviz_graph`, tree nodes for `graviz_tree`, GeoJSON or TopoJSON features for `graviz_geo`, constraint data for `graviz_constraint`, and package-specific models for Venn and word-cloud layouts.
- Check whether a package is actually a dependency of the consuming package. Add the package import and dependency only when the requested chart needs it.
- Keep `ChartOption` stable in a widget. Cache it in state or another long-lived owner and update its provider or controller when data changes.

## Core mark workflow

- Treat the data flow as `DataProvider` → `DataFrame`/`Datum` → encoders and scales → transforms → mark layout → `LayoutAttr.toShape` → `Shape`.
- Start an ordinary positional mark with the channels required by its layout, usually `Dim.x` and `Dim.y`. Add `Dim.series`, `Dim.style`, `Dim.shape`, `Dim.width`, `Dim.height`, `Dim.opacity`, `Dim.rotate`, `Dim.label`, or `Dim.of(...)` only when the mark or its label/layout logic reads them.
- Use `xField`, `yField`, `xyFields`, `styleField`, `colorField`, and `seriesField` for map-shaped rows. Use `Encoder.of` for computed values, ranges, lists, package-specific objects, or non-map models. Use `Encoder.valueOf` for constants.
- Keep the generic type of `Mark<D>`, `Encoder<D>`, and `DataProvider<D>` aligned. The accessor receives the original row and its index. Verify the actual runtime row type before casting.
- Use the same field accessors and compatible scale specs for layered marks that share an axis. Use `scaleId` when shared scale identity must be explicit. Use separate coordinates and matching `coordId` values when layers need independent axes or coordinate behavior.
- Use `StackMarkTransform` for accumulated ranges, `DodgeTransform` for side-by-side grouped intervals, and group/reducer/bin/sample/normalize transforms only after reading the transform's output dimensions.
- Specify `coord` or `coordId` when the chart requires a particular coordinate. Automatic coordinates use a mark's `expectedCoordType`, but an explicit `coordId` must resolve to an existing coordinate.
- For polar, theta, radar, and custom coordinates, inspect the coordinate view and the selected mark layout together. Logical x/y channels can map to screen axes, angle, radius, or package-specific geometry.

## Extension-package routing

Read [references/extension-packages.md](references/extension-packages.md) when the request involves a sibling package. The short routing rules are:

- `graviz_graph` uses `GraphMark` with a `GraphLayout` and `GraphDataProvider`. Use `CustomCoord` and package interactions for graph layouts such as force, Sankey, chord, dagre, radial, and MDS.
- `graviz_tree` uses `TreeMark` or `TreeMapMark` with a `TreeDataProvider` and a tree or partition layout. Use the package's tree interactions and preserve node identity through the provider's `idGetter`.
- `graviz_geo` uses `GeoMark` for GeoJSON/TopoJSON. Use a shared `CustomCoord.id` for map layers that must share projection and fitting, and use `zIndex`, `fitFeatures`, layer styles, and Geo encoders instead of converting features into ordinary x/y rows.
- `graviz_constraint` supplies `ConstraintLayout` to core `PointMark`/`RectMark` and `GraphConstraintLayout` to `GraphMark`. Let the existing mark own shape, style, labels, animation, and interaction behavior.
- `graviz_venn` exposes `vennMark`, a `ShapeMark<VennData>` with `VennMarkLayout`. Let the layout own region positions and shapes. Add style, label, tooltip, and state encoders without overriding its generated positional or shape channels.
- `graviz_word_cloud` publicly exposes the standalone `WordCloud` layout engine. The repository also contains a `WordCloudLayout` graph integration, so verify its public export before using it. Choose the entry point that matches the requested output and reuse the package's placement engine.
- `graviz_svg` and `graviz_lottie` provide `ShapeSpec`/shape-builder integration. Prefer them with an existing `PointMark`, `ShapeMark`, or another suitable core mark when the request is to render an asset inside chart geometry.
- `graviz_scale` supplies scale types, domains, ranges, ticks, and interpolation used by Graviz encoders. Reuse its `ScaleSpec` behavior instead of implementing local scale math.

## Validation

- Validate the normal entry point that creates `ChartOption`, then run the Dart analyzer and the closest example or test when available.
- Prefer examples under `../../../../examples/lib/src/examples`. Useful starting points include `charts/point/point_basic.dart`, `charts/line/line_series.dart`, `charts/area/area_basic.dart`, `charts/bar/bar_basic_stacked.dart`, `charts/pie/pie_donut_text.dart`, `charts/heatmap/heatmap.dart`, `relationships/flow/sankey.dart`, `relationships/tree/tree.dart`, `relationships/treemap/treemap.dart`, `maps/bubble_map.dart`, and `animation/lottie/lottie.dart`.
- If a mark is missing, clipped, or misplaced, inspect the data provider, raw encoder values, transformed `Datum` channels, inferred scales, selected coordinate, layout attributes, and clipping bounds in that order.
- Treat null, `NaN`, infinite, empty, or incomplete positional values as layout failures. Many layouts call `element.clearAttr()` without a drawing exception.

## References

- Read [references/mark-usage.md](references/mark-usage.md) for the core data flow, channel semantics, and mark-specific requirements.
- Read [references/mark-selection.md](references/mark-selection.md) when choosing a core mark or composing marks and transforms.
- Read [references/extension-packages.md](references/extension-packages.md) when a sibling package, package-specific data model, or package layout is involved.
- Read [references/troubleshooting.md](references/troubleshooting.md) when a mark is absent, clipped, misplaced, incorrectly grouped, or behaves differently in a non-Cartesian coordinate.
