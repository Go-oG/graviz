# Graviz Mark usage reference

## Runtime model

`ChartOption` owns marks and coordinates. During chart construction it assigns each mark a coordinate through `coordId`, using an explicit coordinate when present or the mark's `expectedCoordType` when a coordinate is omitted. A normal mark follows this path

```text
DataProvider<D>
  -> DataFrame and Datum
  -> Encoder channels and inferred scales
  -> MarkTransform stages
  -> MarkLayout.layout
  -> LayoutAttr.toShape
  -> Shape
```

`Encoder.of` calls its accessor with the original row and its index. `Encoder.valueOf` produces a constant value for every row. Positional encoders use `Dim.x`, `Dim.y`, `Dim.x0`, `Dim.x1`, `Dim.y0`, and `Dim.y1`. Visual channels include `Dim.style`, `Dim.shape`, `Dim.width`, `Dim.height`, `Dim.opacity`, and `Dim.rotate`. `Dim.series` controls grouping and series identity. Custom channels use `Dim.of('channelName')` and are read only when the selected mark or a transform knows that channel.

For map rows, the helpers in `lib/src/defaults/encoder.dart` keep field access consistent

```dart
final rows = ConstDataProvider<Map<String, Object?>>([
  {'category': 'A', 'value': 12, 'group': 'one'},
  {'category': 'B', 'value': 18, 'group': 'one'},
]);

final option = ChartOption(
  marks: [
    PointMark<Map<String, Object?>>(
      encoders: [
        xField('category'),
        yField('value'),
        styleField('group'),
      ],
      dataProvider: rows,
    ),
  ],
);
```

Use `Encoder.of` when a value is calculated or has a shape that a helper cannot express

```dart
Encoder.of(
  dim: Dim.x,
  fieldName: 'range',
  accessor: (row, _) => [row['start'], row['end']],
)
```

The generic type must match across the mark, encoders, and provider. The accessor's return value still needs to match the channel and mark layout. A list on `Dim.x` or `Dim.y` means a positional range or a sequence of positions depending on the selected mark.

## Mark-specific requirements

| Mark | Geometry and required data | Implementation details |
| --- | --- | --- |
| `PointMark` | One valid x position and one valid y position per datum | Uses `PointLayout`. Size comes from `Dim.width` and `Dim.height`, shape from `Dim.shape`, and series grouping from `Dim.series`. |
| `LineMark` | Ordered x/y positions | Inherits `PathMark`. It groups by series, sorts elements, and uses `LineLayout`. Add `Dim.series` when multiple paths must stay separate. |
| `AreaMark` | Ordered x/y positions, usually one or more series | Inherits path behavior and builds stacked area groups. `StackMarkTransform` or other transforms can create the ranges used by the area. |
| `IntervalMark` | x and y values or ranges | In Cartesian coordinates the layout computes rectangular intervals. In a `BasicPolarView` it resolves one visual axis as angle and the other as radius and creates arc sectors. `StackMarkTransform` is used for stacked bars and pies. |
| `RangeMark` | Position data on the axes that define a rectangle | `extendX` or `extendY` fills the corresponding axis. `RangeXMark` extends y and `RangeYMark` extends x. The base class adds empty position encoders when a single-axis range needs the other scale binding. |
| `CellMark` | Category or band positions on x and y | The mark adjusts band scales to zero inner and outer padding, then uses the full band extent for each cell. |
| `BoxMark` | Grouped observations on one axis plus a range on the other | `BoxType.boxplot` needs at least five main values. `BoxType.candlestick` needs at least four. Equal-length x and y lists are ambiguous and are cleared. |
| `TextMark` | A label value and a valid x/y position | `TextMark.of` creates a single string datum and accepts direct `Num` positions, alignment, offset, style, and max dimensions. A dynamic `TextMark` can use `Dim.label` plus x/y encoders or `xFun` and `yFun`. |
| `RectMark` | Two x bounds and two y bounds | `RectMark.of` accepts direct `x`, `x1`, `y`, and `y1` values. A dynamic mark can use `xFun`, `x1Fun`, `yFun`, and `y1Fun`. |
| `ShapeMark` | A shape value and a valid x/y position | `ShapeMark.single` and `ShapeMark.of` create constant shape data and direct position callbacks. A dynamic mark uses `Dim.shape` and the `ShapeLayout`. |
| `PolygonMark` | Lists of x and y positions for each polygon | The layout copies every finite position into `xList` and `yList`. Empty or incomplete lists clear the element. |
| `VectorMark` | x/y center, rotation, and vector size | Rotation uses `VectorMark.rotateDim`. Size uses `VectorMark.sizeDim`, then falls back to `Dim.width` or `Dim.height`. The rotation value is interpreted in degrees. |
| `LinkMark` | Start and end positions in x and y | A list value such as `[start, end]` is read as a range. A single position is reused for both ends. `arrow`, `arrowSize`, and `cornerRatio` control the rendered link. |
| `ConnectorMark` | Start and end positions in x and y | Uses the same range interpretation as `LinkMark`, then builds orthogonal points. `offsetX`, `offsetY`, endpoint offsets, and `connectLength1` affect the connector path. |
| `DensityMark` | x/y encoders plus a `KdeTransform` source | The mark creates derived rows through KDE. The generated y values form a density shape, and `kdeTransform.densityField` or width/height supplies its thickness. |
| `LineXMark` and `LineYMark` | One position on the selected axis | The `.of` constructors use a direct position and a constant datum. The other axis spans the coordinate paint boundary. |
| `AggregateMark` | A source provider and a custom `AggregateLayout` | It aggregates source data before normal mark layout, expects `CoordType.custom`, and does not use positional encoders for the source rows. |

## Labels and annotations

Labels attached through `Mark.label` are generated from mark elements and participate in the mark's boundary and clipping rules. A separate `TextMark` is appropriate for fixed annotations or text that should be positioned independently of a mark. The examples `charts/pie/pie_donut_text.dart` and `charts/funnel/funnel_annotation.dart` show this pattern.

When a label is cut off, inspect the coordinate view size, mark `clip`, label max dimensions, alignment, offset, and the label's position before changing text style. Polar marks should be laid out against the coordinate's complete view bounds so an annotation can extend outside the circular plot area when the design requires it.

## Common transforms

- `StackMarkTransform` writes accumulated values to `x0/x1` or `y0/y1`, which interval and area layouts can consume.
- `DodgeTransform` separates series within a band and can coordinate several marks.
- `GroupTransform`, `GroupXTransform`, and `GroupYTransform` reduce rows into groups. Reducers write values to the requested `Dim`.
- `SymmetryTransform` is used by funnel-style interval charts.
- Sampling, binning, normalization, and selection transforms run before or after scale creation according to their implementation. Read the transform class before assuming which fields are available to the mark.
