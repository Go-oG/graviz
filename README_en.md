<p align="center">
  <a href="docs/graviz.png"><img src="docs/graviz.svg" width="108" alt="Graviz Logo"></a>
</p>

<h1 align="center">Graviz · Declarative charts for Flutter</h1>

<p align="center"><a href="README.md">简体中文</a> · <b>English</b></p>

<p align="center">Build interactive charts, dashboards and data visualizations with a grammar of graphics.</p>

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="packages/graviz/README_en.md">User guide</a> ·
  <a href="examples/lib/src/examples/index.dart">Example catalog</a> ·
  <a href="packages/graviz/README_en.md#chartoption">Configuration</a> ·
  <a href="https://github.com/Go-oG/graviz/issues">Report an issue</a>
</p>

<p align="center">
  <a href="#dependencies"><img src="https://img.shields.io/badge/Flutter-3.50-027DFD?logo=flutter&amp;logoColor=white" alt="Example SDK Flutter 3.50"></a>
  <a href="#dependencies"><img src="https://img.shields.io/badge/Dart-3.14-0175C2?logo=dart&amp;logoColor=white" alt="Example SDK Dart 3.14"></a>
  <a href="packages/graviz/LICENSE"><img src="https://img.shields.io/badge/License-BSD--3--Clause-239B87" alt="BSD-3-Clause"></a>
</p>

<p align="center">
  <a href="examples/lib/src/examples/charts/bar/bar_dodged.dart"><img src="examples/assets/previews/charts/bar/bar_dodged.png" width="11%" alt="Grouped bars" title="Grouped bars · View source"></a>
  <a href="examples/lib/src/examples/charts/pie/donut.dart"><img src="examples/assets/previews/charts/pie/donut.png" width="11%" alt="Donut chart" title="Donut chart · View source"></a>
  <a href="examples/lib/src/examples/charts/line/line_series_var_color.dart"><img src="examples/assets/previews/charts/line/line_series_var_color.png" width="11%" alt="Line with variable color" title="Line with variable color · View source"></a>
  <a href="examples/lib/src/examples/charts/dual/dual_axis_multi_line_bar.dart"><img src="examples/assets/previews/charts/dual/dual_axis_multi_line_bar.png" width="11%" alt="Dual-axis line and bar chart" title="Dual-axis line and bar chart · View source"></a>
  <a href="examples/lib/src/examples/charts/rose/stacked_rose.dart"><img src="examples/assets/previews/charts/rose/stacked_rose.png" width="11%" alt="Stacked rose chart" title="Stacked rose chart · View source"></a>
  <a href="examples/lib/src/examples/charts/candlestick/stock.dart"><img src="examples/assets/previews/charts/candlestick/stock.png" width="11%" alt="Candlestick chart" title="Candlestick chart · View source"></a>
  <a href="examples/lib/src/examples/charts/gauge/gauge_round.dart"><img src="examples/assets/previews/charts/gauge/gauge_round.jpg" width="11%" alt="Arc gauge" title="Arc gauge · View source"></a>
  <a href="examples/lib/src/examples/annotations/connector/revenue_flow_water_fall.dart"><img src="examples/assets/previews/annotations/connector/revenue_flow_water_fall.png" width="11%" alt="Revenue waterfall" title="Revenue waterfall · View source"></a>
  <br>
  <a href="examples/lib/src/examples/charts/line/curved.dart"><img src="examples/assets/previews/charts/line/curved.png" width="11%" alt="Smoothed line" title="Smoothed line · View source"></a>
  <a href="examples/lib/src/examples/charts/pie/pie_base.dart"><img src="examples/assets/previews/charts/pie/pie_base.png" width="11%" alt="Pie chart" title="Pie chart · View source"></a>
  <a href="examples/lib/src/examples/charts/area/area_gradient.dart"><img src="examples/assets/previews/charts/area/area_gradient.png" width="11%" alt="Gradient area chart" title="Gradient area chart · View source"></a>
  <a href="examples/lib/src/examples/charts/rose/donut_rose.dart"><img src="examples/assets/previews/charts/rose/donut_rose.png" width="11%" alt="Rose chart with an inner radius" title="Rose chart with an inner radius · View source"></a>
  <a href="examples/lib/src/examples/charts/line/line_series.dart"><img src="examples/assets/previews/charts/line/line_series.png" width="11%" alt="Multi-series line chart" title="Multi-series line chart · View source"></a>
  <a href="examples/lib/src/examples/creative/math/guilloche.dart"><img src="examples/assets/previews/creative/math/guilloche.png" width="11%" alt="Guilloché pattern" title="Guilloché pattern · View source"></a>
  <a href="examples/lib/src/examples/charts/line/line_threshold.dart"><img src="examples/assets/previews/charts/line/line_threshold.png" width="11%" alt="Line with a threshold" title="Line with a threshold · View source"></a>
  <a href="examples/lib/src/examples/creative/math/lorenz.dart"><img src="examples/assets/previews/creative/math/lorenz.png" width="11%" alt="Lorenz attractor" title="Lorenz attractor · View source"></a>
  <br>
  <a href="examples/lib/src/examples/charts/point/point_bubble.dart"><img src="examples/assets/previews/charts/point/point_bubble.png" width="11%" alt="Bubble chart" title="Bubble chart · View source"></a>
  <a href="examples/lib/src/examples/charts/box/boxplot_outlier.dart"><img src="examples/assets/previews/charts/box/boxplot_outlier.png" width="11%" alt="Box plot with outliers" title="Box plot with outliers · View source"></a>
  <a href="examples/lib/src/examples/charts/point/point_jitter_radial.dart"><img src="examples/assets/previews/charts/point/point_jitter_radial.png" width="11%" alt="Radial jitter plot" title="Radial jitter plot · View source"></a>
  <a href="examples/lib/src/examples/charts/violin/violin.dart"><img src="examples/assets/previews/charts/violin/violin.png" width="11%" alt="Violin plot" title="Violin plot · View source"></a>
  <a href="examples/lib/src/examples/analysis/bin/bin_x_color.dart"><img src="examples/assets/previews/analysis/bin/bin_x_color.png" width="11%" alt="Grouped histogram" title="Grouped histogram · View source"></a>
  <a href="examples/lib/src/examples/charts/venn/venn.dart"><img src="examples/assets/previews/charts/venn/venn.png" width="11%" alt="Venn diagram" title="Venn diagram · View source"></a>
  <a href="examples/lib/src/examples/charts/point/point_matrix.dart"><img src="examples/assets/previews/charts/point/point_matrix.png" width="11%" alt="Brushable scatterplot matrix" title="Brushable scatterplot matrix · View source"></a>
  <a href="examples/lib/src/examples/charts/heatmap/heatmap_density.dart"><img src="examples/assets/previews/charts/heatmap/heatmap_density.jpg" width="11%" alt="Density heatmap" title="Density heatmap · View source"></a>
  <br>
  <a href="examples/lib/src/examples/charts/funnel/funnel_corner.dart"><img src="examples/assets/previews/charts/funnel/funnel_corner.png" width="11%" alt="Rounded funnel" title="Rounded funnel · View source"></a>
  <a href="examples/lib/src/examples/charts/radar/radar.dart"><img src="examples/assets/previews/charts/radar/radar.png" width="11%" alt="Radar chart" title="Radar chart · View source"></a>
  <a href="examples/lib/src/examples/charts/bar/bar_marimekko.dart"><img src="examples/assets/previews/charts/bar/bar_marimekko.png" width="11%" alt="Marimekko chart" title="Marimekko chart · View source"></a>
  <a href="examples/lib/src/examples/charts/liquid/liquid_pin.dart"><img src="examples/assets/previews/charts/liquid/liquid_pin.png" width="11%" alt="Liquid fill gauge" title="Liquid fill gauge · View source"></a>
  <a href="examples/lib/src/examples/charts/beeswarm/base.dart"><img src="examples/assets/previews/charts/beeswarm/base.png" width="11%" alt="Beeswarm plot" title="Beeswarm plot · View source"></a>
  <a href="examples/lib/src/examples/charts/radial/bar_radial.dart"><img src="examples/assets/previews/charts/radial/bar_radial.jpg" width="11%" alt="Radial bars" title="Radial bars · View source"></a>
  <a href="examples/lib/src/examples/style/pattern/custom_pattern_with_canvas.dart"><img src="examples/assets/previews/style/pattern/custom_pattern_with_canvas.png" width="11%" alt="Custom fill pattern" title="Custom fill pattern · View source"></a>
  <a href="examples/lib/src/examples/charts/timeline/historical_range_bar.dart"><img src="examples/assets/previews/charts/timeline/historical_range_bar.png" width="11%" alt="Historical range chart" title="Historical range chart · View source"></a>
  <br>
  <a href="examples/lib/src/examples/analysis/group/bar_stacked_diverging.dart"><img src="examples/assets/previews/analysis/group/bar_stacked_diverging.jpg" width="11%" alt="Diverging stacked bars" title="Diverging stacked bars · View source"></a>
  <a href="examples/lib/src/examples/views/facet/rect_pie.dart"><img src="examples/assets/previews/views/facet/rect_pie.png" width="11%" alt="Calendar of pie charts" title="Calendar of pie charts · View source"></a>
  <a href="examples/lib/src/examples/charts/parallel/vertical.dart"><img src="examples/assets/previews/charts/parallel/vertical.png" width="11%" alt="Parallel coordinates" title="Parallel coordinates · View source"></a>
  <a href="examples/lib/src/examples/charts/area/streamgraph_transitions.dart"><img src="examples/assets/previews/charts/area/streamgraph_transitions.png" width="11%" alt="Animated streamgraph" title="Animated streamgraph · View source"></a>
  <a href="examples/lib/src/examples/relationships/treemap/philosophy_treemap.dart"><img src="examples/assets/previews/relationships/treemap/philosophy_treemap.jpg" width="11%" alt="Treemap of schools of philosophy" title="Treemap of schools of philosophy · View source"></a>
  <a href="examples/lib/src/examples/style/rough/interval.dart"><img src="examples/assets/previews/style/rough/interval.png" width="11%" alt="Hand-drawn bars" title="Hand-drawn bars · View source"></a>
  <a href="examples/lib/src/examples/charts/line/line_var_size.dart"><img src="examples/assets/previews/charts/line/line_var_size.png" width="11%" alt="Variable-width line" title="Variable-width line · View source"></a>
  <a href="examples/lib/src/examples/charts/bullet/multi_bullet.dart"><img src="examples/assets/previews/charts/bullet/multi_bullet.png" width="11%" alt="Bullet charts" title="Bullet charts · View source"></a>
  <br>
  <a href="examples/lib/src/examples/relationships/flow/chord_diagram.dart"><img src="examples/assets/previews/relationships/flow/chord_diagram.png" width="11%" alt="Phone brand switching chord diagram" title="Phone brand switching chord diagram · View source"></a>
  <a href="examples/lib/src/examples/relationships/flow/sankey.dart"><img src="examples/assets/previews/relationships/flow/sankey.png" width="11%" alt="Energy flow Sankey diagram" title="Energy flow Sankey diagram · View source"></a>
  <a href="examples/lib/src/examples/relationships/sunburst/sunburst.dart"><img src="examples/assets/previews/relationships/sunburst/sunburst.png" width="11%" alt="Sunburst" title="Sunburst · View source"></a>
  <a href="examples/lib/src/examples/relationships/tree/tidy_tree.dart"><img src="examples/assets/previews/relationships/tree/tidy_tree.png" width="11%" alt="Tidy tree" title="Tidy tree · View source"></a>
  <a href="examples/lib/src/examples/relationships/network/force/disjoint_force_directed_graph.dart"><img src="examples/assets/previews/relationships/network/force/disjoint_force_directed_graph.png" width="11%" alt="Disconnected force-directed graph" title="Disconnected force-directed graph · View source"></a>
  <a href="examples/lib/src/examples/relationships/treemap/partition_chart.dart"><img src="examples/assets/previews/relationships/treemap/partition_chart.png" width="11%" alt="Flame chart" title="Flame chart · View source"></a>
  <a href="examples/lib/src/examples/relationships/packing/bubble_chart.dart"><img src="examples/assets/previews/relationships/packing/bubble_chart.png" width="11%" alt="Circle packing" title="Circle packing · View source"></a>
  <a href="examples/lib/src/examples/relationships/network/dagre.dart"><img src="examples/assets/previews/relationships/network/dagre.png" width="11%" alt="Layered Dagre graph" title="Layered Dagre graph · View source"></a>
  <br>
  <a href="examples/lib/src/examples/maps/choropleth_world.dart"><img src="examples/assets/previews/maps/choropleth_world.png" width="11%" alt="World choropleth" title="World choropleth · View source"></a>
  <a href="examples/lib/src/examples/maps/london_tube_lines.dart"><img src="examples/assets/previews/maps/london_tube_lines.jpg" width="11%" alt="London Underground" title="London Underground · View source"></a>
  <a href="examples/lib/src/examples/maps/geotiff_contours.dart"><img src="examples/assets/previews/maps/geotiff_contours.png" width="11%" alt="Global temperature contours" title="Global temperature contours · View source"></a>
  <a href="examples/lib/src/examples/maps/hexbin_map.dart"><img src="examples/assets/previews/maps/hexbin_map.png" width="11%" alt="Hexbin map" title="Hexbin map · View source"></a>
  <a href="examples/lib/src/examples/maps/flights_airports.dart"><img src="examples/assets/previews/maps/flights_airports.jpg" width="11%" alt="Airport routes" title="Airport routes · View source"></a>
  <a href="examples/lib/src/examples/maps/projection_comparison.dart"><img src="examples/assets/previews/maps/projection_comparison.jpg" width="11%" alt="Map projection comparison" title="Map projection comparison · View source"></a>
  <a href="examples/lib/src/examples/charts/voronoi/voronoi.dart"><img src="examples/assets/previews/charts/voronoi/voronoi.jpg" width="11%" alt="Voronoi diagram" title="Voronoi diagram · View source"></a>
  <a href="examples/lib/src/examples/charts/text/word_cloud.dart"><img src="examples/assets/previews/charts/text/word_cloud.png" width="11%" alt="Word cloud" title="Word cloud · View source"></a>
</p>
<p align="center"><sub>Select a chart to see its Dart source · <a href="examples/lib/src/examples">Browse all examples</a></sub></p>

Inspired by [AntV G2](https://github.com/antvis/G2), Graviz lets you map fields to position, color and size, then choose a mark to answer a question. With the same rainfall records, use grouped bars to compare cities in a given month or lines to follow each city over time.

## Features

- **Declarative charts** – Describe a chart with `ChartOption` and place `Chart` in the Flutter widget tree. Common marks infer their coordinate system.
- **Layers and small multiples** – Overlay [lines and points](examples/lib/src/examples/charts/line/base.dart) or split a dataset into [facets](examples/lib/src/examples/views/facet/rect.dart).
- **Data and transforms** – Load Dart collections, CSV, JSON or HTTP responses. [Bin](examples/lib/src/examples/analysis/bin/bin_x.dart), aggregate or stack values and [update data](packages/graviz/README_en.md#updating-data) while the chart is mounted.
- **Interaction and motion** – Combine tooltips, legend filters, [brushing](examples/lib/src/examples/interaction/brush/brush.dart), panning and zooming. Animate entering, changing and exiting marks or sequence views with [keyframes](examples/lib/src/examples/animation/keyframe/facet_keyframe.dart).
- **Styling and export** – Choose a [dark theme](examples/lib/src/examples/style/themes/dark.dart), customize shapes, labels and patterns, or use `ChartController` to [export a chart or region as PNG](examples/lib/src/examples/interaction/other/chart_capture.dart).

## Quick start

### Run the example gallery

Use Flutter 3.50 with Dart 3.14 to match the example environment. These commands open the [gallery](examples/lib/app.dart) in Chrome. Search by category or chart title and inspect the Dart code alongside each chart.

```sh
git clone https://github.com/Go-oG/graviz.git
cd graviz
flutter pub get
cd examples
flutter run -d chrome -t lib/app.dart
```

For other targets, run `flutter devices` and replace `chrome` with a device ID. Keep the checkout intact so the app can find its local packages and assets.

### Compare rainfall in two cities

In which month did London and Berlin differ most? Save the following code as `examples/lib/rainfall.dart`. From `examples/`, run `flutter run -d chrome -t lib/rainfall.dart`.

```dart
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const months = ['Jan.', 'Feb.', 'Mar.', 'Apr.', 'May', 'Jun.', 'Jul.', 'Aug.'];
  const rainfall = {
    'London': [18.9, 28.8, 39.3, 81.4, 47, 20.3, 24, 35.6],
    'Berlin': [12.4, 23.2, 34.5, 99.7, 52.6, 35.5, 37.4, 42.4],
  };

  final rows = <Map<String, Object>>[
    for (final city in rainfall.entries)
      for (final (i, month) in months.indexed)
        {'city': city.key, 'month': month, 'rainfall': city.value[i]},
  ];

  final option = ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        dataProvider: ConstDataProvider(rows),
        encoders: [
          xField('month'),
          yField('rainfall'),
          styleField('city'),
        ],
        transforms: [DodgeTransform()],
      ),
    ],
    legend: const Legend(),
    interactions: [ElementHighlight(), TooltipInteraction(shared: true, showOnTap: true)],
  );

  final chart = SizedBox(height: 360, child: Chart(option));
  runApp(MaterialApp(home: Scaffold(body: Center(child: chart))));
}
```

<p align="center">
  <a href="examples/lib/src/examples/charts/bar/bar_basic_grouped.dart"><img src="examples/assets/previews/charts/bar/bar_basic_grouped.png" width="560" alt="Grouped bars showing monthly rainfall in London and Berlin from January through August"></a>
</p>

Each row represents one city in one month. `xField` positions the month, `yField` sets bar height and `styleField` colors the bars by city. `DodgeTransform` places the two bars side by side. Hover over or tap a bar to see both values. **April has the largest gap** at 18.3, with 99.7 in Berlin and 81.4 in London.

- To [compare trends](examples/lib/src/examples/charts/line/line_series.dart), change `IntervalMark` to `LineMark`, remove `transforms` and add `seriesField('city')` to `encoders`.
- To [stack the bars](examples/lib/src/examples/charts/bar/bar_basic_stacked.dart), keep `IntervalMark` and replace `DodgeTransform()` with `StackMarkTransform()`.

## Dependencies

The [packages](packages/) declare Flutter 3.41 or later and Dart `>=3.11.0 <4.0.0`. Other dependencies in the example app may require a newer SDK.

- **Working from source** – Run `flutter pub get` once at the repository root. The Pub workspace resolves local packages. The [example app](examples/pubspec.yaml) declares its dependencies and assets.
- **Using an existing app** – Follow the [core installation guide](packages/graviz/README_en.md#installation), then add the packages you need below. The `^0.0.1` constraints in these guides reflect the repository manifests. Check that your package host has compatible releases and dependencies. The rainfall example also imports `material_ui` directly, so add `material_ui: ^1.11.0`.
- **Resolving version conflicts** – If resolution fails on `equatable` 2.x versus 3.x, see the [example app’s override](examples/pubspec.yaml). This workspace uses `equatable: ^2.0.8` for compatibility with `d_util`. Check your other dependencies before adopting an override.

## Package guides

| Package | Use it to |
| --- | --- |
| [graviz](packages/graviz/README_en.md) | Describe charts, data sources, encodings, coordinates, interactions and animation |
| [graviz_geo](packages/graviz_geo/README_en.md) | Project GeoJSON and TopoJSON features and combine map layers |
| [graviz_graph](packages/graviz_graph/README_en.md) | Draw force-directed and layered networks, Sankey diagrams and chord diagrams |
| [graviz_tree](packages/graviz_tree/README_en.md) | Explore hierarchies with node-link trees, treemaps, sunbursts, flame charts and circle packing |
| [graviz_constraint](packages/graviz_constraint/README_en.md) | Position marks and Flutter widgets with constraints and animate transitions between layouts |
| [graviz_venn](packages/graviz_venn/README_en.md) | Fit Venn diagrams to set sizes and overlaps and position labels |
| [graviz_word_cloud](packages/graviz_word_cloud/README_en.md) | Lay out weighted words inside a rectangle or mask |
| [graviz_svg](packages/graviz_svg/README_en.md) | Render SVG text, assets or bytes as chart symbols |
| [graviz_lottie](packages/graviz_lottie/README_en.md) | Play Lottie animations at data points |
| [graviz_scale](packages/graviz_scale/README_en.md) | Map numbers, dates and categories to positions or colors and compute visible ticks |
| [graviz_op](packages/graviz_op/README_en.md) | Optimize layouts with isotonic regression, simulated annealing or genetic algorithms |

## Contributing

- Include your Flutter version, target platform, a minimal reproduction and the expected result when [reporting an issue](https://github.com/Go-oG/graviz/issues).
- When [adding an example](examples/README.md#新增或修改示例), register it, update its thumbnail and regenerate the source index before opening a [pull request](https://github.com/Go-oG/graviz/pulls).

## License

All packages under [`packages/`](packages/) use the [BSD-3-Clause license](packages/graviz/LICENSE). Each package’s `LICENSE` file lists its copyright holders. See the respective directories for third-party notices and example asset licenses.
