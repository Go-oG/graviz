# Graviz

[简体中文](README.md) · **English** · [Graviz](../../README_en.md) · [Public API](lib/graviz.dart)

Graviz is a Flutter charting library based on the grammar of graphics and inspired by [AntV G2](https://github.com/antvis/G2). Supply records through a data provider, map fields to position, color and size, then choose marks such as bars, lines or points. Combine these choices in `ChartOption` and render them with `Chart`.

[Quick start](#quick-start) · [Configuration](#chartoption) · [Data updates](#updating-data) · [Marks](#mark) · [Coordinates](#coord) · [Interactions](#interaction) · [Legends](#legend) · [Gallery](../../examples/lib/src/examples/index.dart)

<p align="center">
  <a href="../../examples/lib/src/examples/charts/area/area_gradient.dart"><img src="../../examples/assets/previews/charts/area/area_gradient.png" width="31%" alt="Gradient area chart" title="Gradient area chart · View source"></a>
  <a href="../../examples/lib/src/examples/charts/pie/donut.dart"><img src="../../examples/assets/previews/charts/pie/donut.png" width="31%" alt="Donut chart" title="Donut chart · View source"></a>
  <a href="../../examples/lib/src/examples/charts/point/point_bubble.dart"><img src="../../examples/assets/previews/charts/point/point_bubble.png" width="31%" alt="Bubble chart" title="Bubble chart · View source"></a>
</p>

## Installation

Add the packages used below to `pubspec.yaml` and run `flutter pub get`. See the [workspace guide](../../README_en.md#dependencies) for SDK requirements and local development.

```yaml
dependencies:
  graviz: ^0.0.1
  material_ui: ^1.11.0
```

The example uses `material_ui` for the page. If you only import Graviz, `graviz` is the only direct dependency you need here. The [gallery app](../../examples/pubspec.yaml) already declares both dependencies. For `equatable` version conflicts, see [Dependencies](../../README_en.md#dependencies).

## Quick start

Save this as `lib/main.dart` in a Flutter app and run `flutter run`. In this repository, you can use `examples/lib/sales.dart` and run `flutter run -t lib/sales.dart` from `examples/`.

```dart
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart' hide Align, Tooltip;

void main() => runApp(const MaterialApp(home: Scaffold(body: SalesChart())));

class SalesChart extends StatefulWidget {
  const SalesChart({super.key});

  @override
  State<SalesChart> createState() => _SalesChartState();
}

class _SalesChartState extends State<SalesChart> {
  final sales = DataProvider.of<Map<String, Object>>(
    [
      {'month': 'Jan', 'units': 120},
      {'month': 'Feb', 'units': 200},
      {'month': 'Mar', 'units': 150},
    ],
    idGetter: (row) => row['month']! as String,
  );

  late final option = ChartOption.single(
    mark: IntervalMark<Map<String, Object>>(
      dataProvider: sales,
      encoders: [xField('month'), yField('units')],
      label: DataLabel.of(dim: Dim.y),
    ),
    title: const ChartTitle(show: true, text: 'Monthly sales'),
    interactions: [ElementHighlight(), TooltipInteraction(showOnTap: true)],
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: Chart(option)),
        TextButton(
          onPressed: () => sales.setAt(2, {'month': 'Mar', 'units': 240}),
          child: const Text('Update March'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    sales.dispose();
    super.dispose();
  }
}
```

Tap **Update March** to change the third bar from 150 to 240. The stable `month` ID lets the chart match each month across updates. With multiple series, choose a key that uniquely identifies a row, such as a combination of month and product ID.

- Give `Chart` bounded width and height. Use `Expanded` for the remaining height in a `Column` or `SizedBox(height: 320, child: Chart(option))` inside a scrolling list.
- Keep `ChartOption` in `State` across parent rebuilds. Mount an option on one chart at a time. Retain the option and provider when updating records.
- `Align` and `Tooltip` also exist in Material. Hide the conflicting names as shown or prefix one of the imports.

The snippets below reuse the imports above. Functions that take a `Mark` expect a fresh mark. Choose the configuration that fits your chart.

## ChartOption

The [constructor](lib/src/chart.dart) requires a `marks` list. For a primary mark and overlays, use `ChartOption.single(mark: ..., overlays: [...])`. For layouts such as networks that compute their own pixel positions, use `ChartOption.custom(marks: [...])`.

```dart
ChartOption salesOption(Mark mark) => ChartOption(
  marks: [mark],
  coord: [Cartesian(id: 'sales')],
  title: const ChartTitle(show: true, text: 'Sales', subText: 'Q1'),
  legend: const Legend(),
  toolTip: const Tooltip(confine: true),
  animation: const AnimationSpec(),
  gestureConfig: const GestureConfig(enableDoubleTap: true),
  padding: const EdgeInsets.all(12),
  theme: ChartTheme.light,
  interactions: [ElementHighlight(), TooltipInteraction(), LegendFilter()],
  advanceConfig: const EngineConfig(maxCacheMarkTiles: 128),
);
```

| Option | Default and usage |
| --- | --- |
| `coord` · `composition` | Infer coordinates from `expectedCoordType` and layer them with `SpaceLayer`. Calendars need a date range. To share custom coordinates, give each mark the same `coordId` |
| `title` · `legend` | Both are absent by default. Set `show: true` on a title. A legend can infer series from style encodings |
| `toolTip` · `interactions` | Defaults to `const Tooltip()` and `[TooltipInteraction()]`. A supplied list replaces the default. An empty list disables built-in interactions |
| `gestureConfig` | Scrolling and zooming are enabled. Opt into double taps and long presses with `enableDoubleTap` and `enableLongPress` |
| `padding` · `theme` | Outer padding defaults to zero and the theme to `ChartTheme.light`. Coordinate systems control plot padding |
| `animation` | Fallback for marks without an animation setting. Some marks supply their own default |
| `shapeBuilders` · `advanceConfig` | Register extra shape builders and use `EngineConfig` for tile caching and draw statistics |

## Data providers

`DataProvider.of(rows)` creates a `ConstDataProvider`. A list initializes this provider and it still accepts updates. Multiple marks can share a provider, as in [lines with points](../../examples/lib/src/examples/charts/line/base.dart).

### CSV, JSON and HTTP

`csvData` and `jsonData` parse strings. `urlData(url)` and `HttpDataProvider.map(url: url)` detect JSON or CSV and produce `Map<String, Object?>` rows. Set `useJson` to choose the format, `delimiter` to change the separator and `header` to send request headers.

```dart
import 'dart:convert';
import 'package:graviz/graviz.dart';

final csvSource = csvData('month,units\nJan,120\nFeb,200');
final jsonSource = jsonData('[{"month":"Jan","units":120}]');

HttpDataProvider<int> loadScores(String url) => HttpDataProvider<int>(
  url: url,
  converter: (body) => (jsonDecode(body) as List).cast<int>(),
  transform: [FilterTransform((score) => score >= 60)],
);
```

`loadScores` expects an integer array such as `[55, 75, 90]`. The converter receives the full decoded body and returns a list synchronously or asynchronously. An empty body yields an empty list. The subsequent filter keeps 75 and 90.

### Filter, sort and derive data

A provider applies its `transform` steps in order. `TransformDataProvider<S, D>` subscribes to an upstream provider and can change row types. Here the source drops negative prices and sorts in ascending order. The converter then turns integer and floating-point prices into doubles.

```dart
final source = ConstDataProvider<Map<String, Object?>>(
  [
    {'price': 12},
    {'price': -1},
    {'price': 8.5},
  ],
  transform: [
    FilterTransform((row) => (row['price'] as num) > 0),
    SortTransform((a, b) => (a['price'] as num).compareTo(b['price'] as num)),
  ],
);

final prices = TransformDataProvider<Map<String, Object?>, double>(
  source: source,
  converter: (rows) => [
    for (final row in rows) (row['price'] as num).toDouble(),
  ],
);
```

Charts initialize providers automatically. For standalone use, call `await prices.init()` in an async function. Then `prices.value` is `[8.5, 12.0]`.

### Updating data

After initialization, replace all rows with `setData(nextRows)` or change individual records with `add`, `setAt`, `removeAt` and `clear`. Pass `sales` from the quick start to this function to correct March and append April in one commit.

```dart
void appendApril(DataProvider<Map<String, Object>> sales) {
  sales.batch(() {
    sales.setAt(2, {'month': 'Mar', 'units': 240});
    sales.add({'month': 'Apr', 'units': 180});
  });
}
```

`DataProvider` extends [DataBucket](lib/src/helper/data_bucket.dart). `events` reports individual changes and `commits` reports merged updates. The default `mergeDuration` is zero, so updates normally commit in the next microtask. Mutating the original list directly leaves the chart uninformed. Pass ready-to-use rows to `setData`, applying any necessary conversions first.

## Encoder and Dim

Use [field encoders](lib/src/defaults/encoder.dart) for maps. For example, `encoders: [...xyFields('month', 'units'), styleField('product')]` maps both axes and the series style. Spread list results such as `xyFields` and `sizeValue` into `encoders`.

| Encoding | Purpose |
| --- | --- |
| `xField` · `yField` · `xyFields` | Position. Use `Dim.x0`, `Dim.x1`, `Dim.y0` and `Dim.y1` for endpoints |
| `styleField` · `colorField` | Style and color interpolation. `Dim.color` aliases `Dim.style` |
| `seriesField` · `Dim.group` | Separate continuous series or define ordinary groups |
| `fieldEncoder` · `fieldsEncoder` | Read a field or an array of fields for any channel |
| `Dim.width` · `Dim.height` | Size. Bound it with the `minWidth`, `maxWidth`, `minHeight` and `maxHeight` dimensions |
| `Dim.shape` · `Dim.opacity` · `Dim.rotate` | Shape, opacity and rotation |
| `Dim.label` · `Dim.index` · `Dim.animationKey` | Label value, row index and animation identity |

For typed objects, `Encoder.of` passes the object and its index to an accessor. Shortcuts include `xOf` and `yOf`.

```dart
class Sale {
  final String month;
  final double value;

  const Sale(this.month, this.value);
}

final typedBars = IntervalMark<Sale>(
  dataProvider: DataProvider.of(const [Sale('Jan', 120), Sale('Feb', 180)]),
  encoders: [
    Encoder.of(
      dim: Dim.x,
      fieldName: 'month',
      accessor: (sale, index) => sale.month,
    ),
    Encoder.of(
      dim: Dim.y,
      fieldName: 'value',
      accessor: (sale, index) => sale.value,
    ),
  ],
);
```

A constant encoder gives every record the same value. Add `blue` to a `LineMark<Sale>` encoder list and use `stepped` for its `lineStyle`.

```dart
const stepped = StepLineStyle.after();
const fixedStyle = PaintStyle.stroke(
  strokeColor: Color(0xff2468d6),
  strokeWidth: 2,
);
final blue = Encoder<Sale>.valueOf(dim: Dim.style, value: fixedStyle);
```

### ScaleSpec

A scale maps an input domain to an output range. Here the category scale has padding and the value axis compares positive numbers on a log scale. Set `start0: false` because the log domain cannot include zero.

```dart
final logPoints = PointMark<Map<String, Object>>(
  dataProvider: ConstDataProvider([
    {'category': 'A', 'value': 10},
    {'category': 'B', 'value': 1000},
  ]),
  encoders: [
    xField('category', scale: const ScaleSpec(innerPadding: 0.2, outerPadding: 0.05)),
    yField('value', scale: const ScaleSpec(
      type: ScaleType.log,
      start0: false,
      base: 10,
      splitCount: 5,
    )),
  ],
);
```

- Specify `type`, `domains` and `ranges` to control the mapping. A position encoder with `independent: true` gets its own scale, as in the [dual-axis example](../../examples/lib/src/examples/charts/dual/dual_axis_multi_line_bar.dart).
- `innerPadding` separates bands and `outerPadding` leaves space at the ends. Enable `sortDomain` before using `reverseDomain`.
- `nice` adjusts continuous domain endpoints. `splitCount` requests a number of divisions. Refine ticks or mapping with `tickMethod`, `interval`, `minInterval`, `maxInterval`, `timeUnit` and `base`.
- Use `colorInterpolator`, `paletteOffset` and `stops` for interpolation and segments. See [graviz_scale](../graviz_scale/README_en.md) for standalone mapping and inversion.

## Mark

Most marks take a `dataProvider` and `encoders`. Combine marks on one coordinate system or assign them to separate views with `coordId`.

| Mark | Use case and example |
| --- | --- |
| `IntervalMark` | [Bars, columns and sectors](../../examples/lib/src/examples/charts/bar/bar_basic_grouped.dart) |
| `LineMark` · `AreaMark` | [Trends and stacked areas](../../examples/lib/src/examples/charts/area/area_gradient.dart) |
| `PointMark` | [Scatterplots and bubbles](../../examples/lib/src/examples/charts/point/point_bubble.dart) |
| `BoxMark` | [Box plots and candlesticks](../../examples/lib/src/examples/charts/box/boxplot_outlier.dart) |
| `CellMark` · `PolygonMark` · `DensityMark` | [Cells, polygons and density](../../examples/lib/src/examples/charts/heatmap/heatmap_density.dart) |
| `RangeMark` · `RangeXMark` · `RangeYMark` | Intervals and reference bands |
| `LineXMark` · `LineYMark` | [Reference lines](../../examples/lib/src/examples/annotations/line/histogram_mean_line.dart) |
| `RectMark` · `PathMark` · `ShapeMark` | [Rectangles, paths and custom shapes](../../examples/lib/src/examples/charts/venn/venn.dart) |
| `TextMark` · `LinkMark` · `ConnectorMark` · `VectorMark` | [Annotations, connections and direction](../../examples/lib/src/examples/annotations/connector/revenue_flow_water_fall.dart) |
| `AggregateMark` | Aggregate geometry defined by `AggregateLayout` |

This provider should contain `date`, `price` and `product`. `seriesField` creates a separate line per product and `styleField` sets the appearance of each one.

```dart
LineMark<Map<String, Object?>> priceLine(DataProvider<Map<String, Object?>> provider) =>
    LineMark<Map<String, Object?>>(
      id: 'price',
      dataProvider: provider,
      encoders: [
        xField('date'),
        yField('price'),
        seriesField('product'),
        styleField('product'),
      ],
      transforms: const [MaybeKeyTransform(), SortXMarkTransform(by: Dim.x)],
      lineStyle: const MonotoneXCurve(smooth: 0.25),
      dash: const [4, 2],
      label: DataLabel.of(dim: Dim.y),
      clip: true,
      tileCache: true,
    );
```

`lineStyle` controls the path. Options include `NormalLineStyle`, `StepLineStyle.before()`, `StepLineStyle.center()`, `StepLineStyle.after()` and `MonotoneXCurve`. `dash` alternates painted and blank lengths. Style encodings or the theme control color and stroke width.

### Data transforms

To change source records during loading, put `DataTransform<D>` steps in `DataProvider.transform`. All marks sharing the provider see the same result.

| Transform | Purpose |
| --- | --- |
| `FilterTransform` · `SortTransform` · `ReverseTransform` | Filter, sort and reverse rows |
| `MapTransform` · `PickTransform` · `RenameTransform` | Map rows and select or rename fields |
| `SubSetTransform` · `SliceTransform` | Select by index (inclusive positive end) or take the first N rows |
| `AggregateTransform` · `PercentTransform` · `ProportionTransform` | Aggregate values, compute percentages or compute row-count proportions |
| `FoldTransform` · `FillRowTransform` · `ImputeTransform` | Reshape wide tables, add missing rows and impute values |
| `HistogramBinTransform` · `QuantileBinTransform` | Bin by numeric intervals or quantiles |
| `HexagonBinTransform` · `RectangleBinTransform` | Build hexagonal or rectangular bins |
| `RegressionTransform` · `SampleTransform` | Fit a regression curve or sample a series |

### Mark transforms

To change a single layer, add a `MarkTransform` to its `transforms`. With the same data, `DodgeTransform()` gives [grouped bars](../../examples/lib/src/examples/charts/bar/bar_basic_grouped.dart) and `StackMarkTransform()` gives [stacked bars](../../examples/lib/src/examples/charts/bar/bar_basic_stacked.dart).

| Transform | Purpose |
| --- | --- |
| `DodgeTransform` · `StackMarkTransform` | Place groups side by side or stack positive and negative values separately |
| `SortXMarkTransform` · `SortYMarkTransform` · `SortColorMarkTransform` | Order by channel or reorder its domain |
| `GroupXTransform` · `GroupYTransform` · `GroupColorTransform` | Group by channel |
| `BinXTransform` · `BinTransform` | Bin in one or two dimensions |
| `NormalizeMarkTransform` · `DiffYTransform` | Normalize or compute difference intervals |
| `JitterXTransform` · `JitterYTransform` · `JitterXYTransform` | Jitter overlapping points |
| `SymmetryTransform` · `FlexTransform` | Center groups symmetrically or vary band widths |
| `SampleMarkTransform` · `SubSetMarkTransform` · `FilterMarkTransform` · `MapMarkTransform` | Sample, slice, filter or map at the mark stage |
| `StackEnterTransform` | Stagger entry animations by group |

## Coord

`IntervalMark`, `PointMark` and `LineMark` default to `Cartesian`. Pass the following `axes` to `ChartOption(coord: [axes], marks: ...)` to reverse the horizontal axis with `FlipXTransform`. For horizontal bars, set `transposed: true`.

```dart
final axes = Cartesian(
  id: 'sales',
  padding: const EdgeInsets.all(16),
  transform: const [FlipXTransform()],
  axisStyles: const [
    AxisSpec.ofX(title: AxisTitle('Month')),
    AxisSpec.ofY(title: AxisTitle('Units')),
  ],
);
```

`Cartesian.noAxes` hides the axes. `containLabel` affects label layout and `syncAxisTicks` aligns continuous axis ticks. Other coordinate transforms include `FlipYTransform`, `FlipBothTransform`, `RotateTransform` and `FisheyeTransform`.

```dart
final polar = Polar(
  innerRadius: Num.zero,
  outerRadius: const Num.percent(0.9),
  startAngle: const Angle.degrees(-90),
  sweepAngle: Angle.full,
);
final donut = Theta(innerRadius: const Num.percent(0.6));
final radar = Radar(
  axes: const [
    RadarAxis.field('speed', name: 'Speed'),
    RadarAxis.field('power', name: 'Power'),
    RadarAxis.field('skill', name: 'Skill'),
  ],
);
final spiral = Helix(thickness: 0.1, centerBand: true, samplesPerTurn: 96);
final calendar = Calendar(
  range: Pair(DateTime(2026, 1, 1), DateTime(2026, 12, 31)),
  axis: AxisDir.horizontal,
  sunFirst: true,
  cellSize: const [20, 20],
);
```

- `Polar` uses `Dim.angle` and `Dim.r` for angle and radius, aliases for `Dim.x` and `Dim.y`. Use [Theta](../../examples/lib/src/examples/charts/pie/donut.dart) for pies and donuts.
- [Radar](../../examples/lib/src/examples/charts/radar/radar.dart) and [Parallel](../../examples/lib/src/examples/charts/parallel/vertical.dart) compare several dimensions. `Helix` uses a spiral. `Calendar` requires an explicit date range.
- Use `CustomCoord` for layouts that calculate positions. An explicit `coordId` must match a declared coordinate system. See [graviz_geo](../graviz_geo/README_en.md) for sharing a viewport across map layers.

## Interaction

Pass interactions to `ChartOption.interactions`. Include `TooltipInteraction()` in the list to retain tooltips.

| Interaction | Use case and example |
| --- | --- |
| `ElementHighlight` · `ElementSelect` | [Hover to highlight or tap to select. Group by axis or color with `ElementHighlightByX`, `ElementSelectByX`, `ElementHighlightByColor` and `ElementSelectByColor`](../../examples/lib/src/examples/interaction/element/select.dart) |
| `TooltipInteraction` · `AxisIndicatorInteraction` | [Show tooltips and axis indicators](../../examples/lib/src/examples/components/tooltip/tooltip_crosshairs.dart) |
| `CoordPanInteraction` · `CoordZoomInteraction` · `ViewportAutoFitInteraction` | [Pan, zoom and fit visible values](../../examples/lib/src/examples/components/axis/axis_zoom.dart) |
| `ElementHoverScale` · `FisheyeInteraction` | [Magnify elements or the pointer’s neighborhood](../../examples/lib/src/examples/interaction/other/fisheye.dart) |
| `PointDragEditInteraction` | [Drag points to edit values](../../examples/lib/src/examples/interaction/data/line_element_point_move.dart) |
| `LegendFilter` · `LegendHighlight` | [Filter or highlight a series from its legend](../../examples/lib/src/examples/interaction/component/legend.dart) |
| `BrushInteraction` · `BrushFilterInteraction` · `BrushHighlightInteraction` · `BrushAxisHighlightInteraction` | [Read a selection, filter, highlight or link axis ranges](../../examples/lib/src/examples/interaction/brush/brush.dart) |

### Tooltip

Parameter names are case sensitive. Use `toolTip` on the chart and `tooltip` on a mark. `Tooltip` describes the content and presentation. `TooltipInteraction` controls triggering and targeting.

```dart
ChartOption withTooltip(Mark line) => ChartOption(
  marks: [line],
  toolTip: const Tooltip(
    confine: true,
    item: FieldTooltipItemSpec(titleDim: Dim.x, valueDim: Dim.y),
  ),
  interactions: [
    TooltipInteraction(
      marks: [line],
      shared: true,
      showOnTap: true,
      crosshair: Crosshair.x,
      initialTarget: TooltipTarget.index(0, mark: line),
      activeMarker: true,
      markerRadius: 4,
      onChange: (event) => debugPrint('${event.items.length}'),
      onHide: (event) => debugPrint(event.tooltipId),
    ),
  ],
);

bool showMarch(ChartController controller) => controller.showTooltip(
  TooltipTarget.where((datum) => datum.rowDimData(Dim.x) == 'Mar'),
);
```

- `shared: true` groups entries by X value by default. Supply `groupKey` to change grouping. Limit candidate layers with `marks` and `markFilter`. Customize each marker with `markerStyleBuilder`. `anchor` changes only the menu position.
- `TooltipTarget.index` uses a zero-based source row, `where` selects the first match and `TooltipTarget.position(const Offset(120, 80))` uses canvas-local logical pixels. The initial target waits for asynchronous data. Pass the same controller to `Chart` and `showMarch`. A miss returns `false`.
- `showOnTap` allows hover updates after a tap. `clickLock` pins the tooltip. `controller.hideTooltip()` releases the lock and hides indicators. See [automatic targeting](../../examples/lib/src/examples/interaction/event/auto_tooltip.dart).

### Zoom and fit visible data

Use `navigation` as the interaction list. After the chart is ready, call `zoom.zoomTo(10)` or `zoom.resetZoom()` from a button.

```dart
final zoom = CoordZoomInteraction(
  maxZoom: 100,
  onZoomChange: (change) => debugPrint('${change.factor}×  ${change.interval}'),
);

final navigation = [
  zoom,
  CoordPanInteraction(),
  ViewportAutoFitInteraction(source: AxisDim.x, target: AxisDim.y, padding: 0.08),
];
```

After rendering, `onZoomChange` reports the coordinate system, visual axis, actual factor and tick interval. The interval is a `Duration` for time, a `num` for numbers or `null` when there are too few ticks.

`ViewportAutoFitInteraction` recalculates a Cartesian Y axis from the visible X range. Shared axes combine visible values. Independent axes are fitted separately. Sliders, zoom and pan use the same viewport. Restrict layers with `coord` and `marks` or set `minPadding` in data units. `filterOutside: true` stops lines and areas at visible data points. `useViewport: true` zooms the viewport to retain ticks on a fixed scale. Restoring the full view or disabling the interaction restores the original range.

### Brushing across views

```dart
BrushHighlightInteraction linkedBrush(Mark mark) => BrushHighlightInteraction(
  brush: const Brush(strategy: BrushHitStrategy.center),
  linkCoords: true,
  keyOf: (datum) => datum.rowData.index,
  onBrushEnd: (selection) {
    final rows = selection.datums.map((d) => d.origin);
    final range = selection.rangeOf(mark, AxisDim.y);
    debugPrint('$rows  $range');
  },
  onBrushRemove: () => debugPrint('Cleared'),
);
```

Add `linkedBrush(mark)` to the interaction list. `onBrushStart`, `onBrushUpdate` and `onBrushEnd` receive a `BrushSelection` with `elements`, `datums`, `domainX` and `domainY`. `rangeOf` recovers the data range for a mark. This example joins views by row index. Use a stable application ID if the row orders differ.

Use `BrushInteraction` to read the result alone. `BrushFilterInteraction` handles transposition and axis direction. Call `removeBrush()` to clear or `moveToSelection(..., notifyEvent: false)` to synchronize silently.

### Hover, filtering and editing

```dart
final hover = ElementHoverScale(
  groupBy: (datum) => datum.rowDimData(Dim.style),
  transformOrigin: (element) => element.boundary.asRect.bottomCenter,
);
final filter = LegendFilter(mode: LegendFilterMode.relayout);
final fisheye = FisheyeInteraction(forceLayout: true);
```

- Group related elements to scale them together. Sectors scale around their circle center by default. Use `forceLayout` when a custom layout must recalculate sizes around the fisheye focus.
- `LegendFilter` defaults to multiple selection. `visibility` aliases `multiple`. The `relayout` mode filters before stacking and normalization while preserving the full legend and palette. Set `initialSelection` by displayed series name.
- `PointDragEditInteraction(marks: [line], axis: AxisDim.y, autoHandles: true)` shows editing handles on hover. Choose a starting row with `initialHandle` and retain handles with `keepHandles`. Set diameter and style with `handleSize` and `handleStyle`. Explicit `handles` layers take precedence.

## Legend

For a discrete legend, `valueFun` gets additional values using a `SeriesKey` and `valueFormatter` formats them. Pass `products` to `ChartOption.legend`.

```dart
final totals = <Object, int>{
  'A': 120,
  'B': 80,
};

Object? _legendValueOf(SeriesKey key) => totals[key.value];

String _formatLegendValue(Object? value) => '$value units';

const products = Legend(
  type: LegendType.discrete,
  position: Position.top,
  align: Align.start,
  layout: LegendLayout.wrap,
  title: DefaultLegendTitle(text: 'Product'),
  valueFun: _legendValueOf,
  valueFormatter: _formatLegendValue,
  itemBuilder: DefaultLegendItemBuilder(
    iconSize: Size(10, 10),
  ),
);
```

For many series, try `const Legend(layout: LegendLayout.paged, pageSize: 4, initialPage: 2)`. Pages start at zero. An index beyond the last page displays the last page.

The following vertical legend places a color ramp on the left. Drag the handles to filter the continuous `Dim.style` channel directly or set another continuous dimension such as `Dim.y`. The legend handles filtering on its own.

```dart
const handle = ContinuousLegendHandle(
  size: Size(22, 8),
  decoration: BoxDecoration(
    color: Color(0xFF334155),
    borderRadius: BorderRadius.all(Radius.circular(4)),
  ),
);

const legend = Legend(
  type: LegendType.continuous,
  position: Position.left,
  direction: AxisDir.vertical,
  continuous: ContinuousLegendSpec(
    dim: Dim.style,
    filterable: true,
    filterOnDrag: true,
    size: Size(12, 180),
    startHandle: handle,
    endHandle: handle,
    inactiveColor: Color(0xB3FFFFFF),
    borderRadius: BorderRadius.all(Radius.circular(6)),
    ticks: [0, 25, 50, 75, 100],
    tickColor: Color(0x80FFFFFF),
    tickWidth: 1,
    labelGap: 4,
    labelStyle: LabelStyle(textStyle: TextStyle(fontSize: 12, color: Color(0xFF334155))),
  ),
);
```

- By default, dragging previews a range and release applies it. `filterOnDrag: true` updates the chart continuously. Return both handles to their endpoints to clear the filter.
- `startHandle` controls the lower limit and `endHandle` the upper limit. Lock one end with `ContinuousLegendHandle(draggable: false)`.
- Default sizes are `Size(160, 12)` horizontally and `Size(12, 160)` vertically. When ticks are omitted, labels show the current limits. Supply a `LegendRange` for a fixed range and gradient.

```dart
const temperature = Legend(
  type: LegendType.continuous,
  continuous: ContinuousLegendSpec(
    range: LegendRange(
      min: 0,
      max: 100,
      gradient: LinearGradient(colors: [Colors.blue, Colors.red]),
    ),
  ),
);
```

## Animation

```dart
const motion = AnimationSpec(
  enter: AnimData(
    animation: GrowInYAnimation(),
    duration: Duration(milliseconds: 600),
    curve: Curves.easeOut,
  ),
  update: AnimData(
    animation: MorphAnimation(),
    duration: Duration(milliseconds: 300),
  ),
  exit: AnimData(
    animation: FadeOutAnimation(),
    duration: Duration(milliseconds: 300),
  ),
);
```

Pass `motion` to the mark’s `animation` parameter. Mark settings take precedence over `ChartOption.animation`. To inherit the chart setting, set the mark’s `animation` to `null`. To disable its transitions use `AnimationSpec.none`. See the [keyframe example](../../examples/lib/src/examples/animation/keyframe/facet_keyframe.dart) for sequences of views.

## Themes and styles

Built-in themes are `ChartTheme.light` and `ChartTheme.dark`. Use `copyWith` to customize the palette and backgrounds.

```dart
final theme = ChartTheme.light.copyWith(
  palette: const [
    Color(0xFF3366CC),
    Color(0xFFFF6600),
    Color(0xFF109618),
  ],
  background: const Color(0xFFFFFFFF),
  plotBackground: const Color(0xFFFAFAFA),
  tooltipBackground: const Color(0xFFFFFFFF),
);
```

Pass `theme` to `ChartOption`. After mounting, call `controller.setTheme(ChartTheme.dark)` to switch at runtime.

## Events and lifecycle

`Chart` manages its internal controller. Pass an external `ChartController` to subscribe to events, target tooltips or export images. This widget subscribes after the first frame and releases the subscription and controller on disposal. `ElementListenerInteraction` dispatches `ElementGestureEvent`.

```dart
class ChartPanel extends StatefulWidget {
  final Mark mark;

  ChartPanel({required this.mark}) : super(key: ObjectKey(mark));

  @override
  State<ChartPanel> createState() => _ChartPanelState();
}

class _ChartPanelState extends State<ChartPanel> {
  final controller = ChartController();
  EventSubscription? subscription;
  late final option = ChartOption.single(
    mark: widget.mark,
    gestureConfig: const GestureConfig(enableDoubleTap: true),
    interactions: [
      ElementListenerInteraction(events: [TriggerEvent.tap, TriggerEvent.doubleTap]),
      TooltipInteraction(),
    ],
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      subscription = controller.listenerEvent<ElementGestureEvent>((event) {
        debugPrint('${event.event.type} ${event.elementList.length}');
      });
    });
  }

  @override
  Widget build(BuildContext context) => Chart(option, controller: controller);

  @override
  void dispose() {
    subscription?.dispose();
    controller.dispose();
    super.dispose();
  }
}
```

| Event | Trigger |
| --- | --- |
| `LifecycleEvent` | Mount, before and after layout or render, disposal |
| `ElementGestureEvent` · `ElementEvent` | Gestures on elements and programmatic state changes |
| `LegendHoverEvent` · `LegendItemClickEvent` · `LegendSelectChangedEvent` | Legend hover, click and selection changes |
| `BrushEvent` · `TooltipEvent` | Brushing and tooltip display, movement, hiding or pinning |
| `SetFilterEvent` · `ToggleFilter` · `ClearFilter` | Set, toggle or clear runtime filters |
| `DrillDownEvent` · `DrillUpEvent` · `AxisEvent` | Drill down, drill up and axis events |

Custom interactions can register resources in `onInit`, bind them to the current attachment with `addDispose` and cancel pending callbacks in `onDetach`. Explicitly calling `dispose()` permanently retires the interaction.

After the first paint, export PNGs using `capturePng`, `captureCoordPng` or `captureMarkPng`. Regions use logical pixels relative to the top-left of the chart. The [capture example](../../examples/lib/src/examples/interaction/other/chart_capture.dart) covers whole charts, regions, coordinate systems and individual marks.

## Composition

For data with a `category` field, this configuration creates one panel per category. The `coord` list in the composition refers to declared coordinate IDs.

```dart
ChartOption byCategory(Mark mark) => ChartOption(
  marks: [mark],
  coord: [Cartesian(id: 'grid')],
  composition: Composition.facetRect(
    coord: const ['grid'],
    fieldX: const CompositionField('category'),
    gap: 12,
  ),
);
```

| Factory | Layout | Use case |
| --- | --- | --- |
| `Composition.spaceLayer` | `SpaceLayer` | Overlay `CoordComposition` views using `LayerItem` |
| `Composition.spaceFlex` | `SpaceFlex` | Arrange views with `FlexItem`, a direction and a `gap` |
| `Composition.facetRect` · `Composition.facetCircle` | `FacetRect` · `FacetCircle` | Split a field into [rectangular](../../examples/lib/src/examples/views/facet/rect.dart) or circular facets |
| `Composition.repeatMatrix` | `RepeatMatrix` | Cross `xFields` with `yFields` to build a [scatterplot matrix](../../examples/lib/src/examples/charts/point/point_matrix.dart) |

See the [package guides](../../README_en.md#package-guides) for maps, networks, hierarchies and custom shapes.

## License

[BSD-3-Clause](LICENSE)
