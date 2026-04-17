# Graviz Mark troubleshooting

Diagnose the data and layout stages in order. A missing shape often means the layout received no valid normalized position, so changing paint style first can hide the real cause.

## Mark does not appear

1. Confirm the `DataProvider` initializes and contains rows. For a static reproduction, replace the provider with `ConstDataProvider` and one or two known rows.
2. Confirm the mark generic type, provider type, and encoder accessor type agree.
3. Check that the mark has every positional channel required by its layout. `PointMark`, `LineMark`, `AreaMark`, `TextMark`, and most visual marks need usable x and y positions. `LineXMark` and `LineYMark` need only their selected axis.
4. Check for null, `NaN`, infinite, or empty list values. `PointLayout`, `RangeLayout`, `CellLayout`, `LinkLayout`, `ConnectorLayout`, and several specialized layouts call `clearAttr()` for invalid positions.
5. Check the selected coordinate and scale bindings. A `coordId` that does not exist throws during option completion. A missing scale binding can make the layout return without assigning attributes.
6. Check whether a transform removed or reshaped the fields before layout. Stack, group, bin, sample, normalize, and KDE transforms can change the available dimensions.

## Position, range, or orientation is wrong

- Verify the accessor returns the intended field. `fieldName` is metadata used for scale and axis labeling. It does not read data by itself.
- Inspect whether the value should be scalar, a two-value range, or a list of points. `LinkMark` and `ConnectorMark` read the first and last positional values as endpoints. `PolygonMark` uses every x/y position. `IntervalMark` computes a range from the position lists and scale type.
- Check `Cartesian.transposed` or `Polar.transposed`. The mark still encodes logical x and y, while `visualAxisOf` decides which screen axis becomes x, y, angle, or radius.
- For `LineMark`, inspect series grouping and element sorting. A missing `Dim.series` can join observations that should be separate, and an incorrect comparison dimension can reorder a path.
- For `IntervalMark`, inspect the inferred scale type and the baseline or stack transform. A category interval needs a band range, while a continuous interval needs a numeric range.

## Polar chart issues

- Read `lib/src/coord/polar/basic.dart` with the selected mark layout. `BasicPolarView` resolves a circular center and radius from the available view, then maps one visual axis to angle and one to radius.
- For radial bars and pies, use `IntervalMark` with category-like angle data and numeric radius data. Confirm the `Polar` coordinate is present and that transposition matches the intended mapping.
- A circular plot can be smaller than the rectangular view because the radius uses the shorter usable side after padding and axis title margin. Text and annotation marks still need the coordinate view bounds they are laid out in.
- If labels or annotations are cut off, inspect `coord.padding`, mark `clip`, label alignment and offset, max dimensions, and the child view bounds passed by the polar coordinate. Do not infer the issue from the circle radius alone.
- If an axis or indicator is misplaced, inspect the visual axis binding and the normalized-to-pixel conversion before changing the mark.

## Labels and text are missing or clipped

- `TextMark` needs a non-empty `Dim.label` value and a valid position. `TextMark.of` supplies the label and direct position automatically.
- A dynamic text mark can use `xFun` and `yFun`, positional encoders, or both. If a direct getter returns null, the layout falls back to the corresponding encoder.
- Check `Dim.width`, `Dim.height`, `Dim.maxWidth`, and `Dim.maxHeight` when a label is truncated. In the paragraph example, `Dim.width` provides the text width.
- Check `Alignment`, `offset`, and the mark or coordinate clipping boundary. A label can be valid while its boundary is outside the view.

## Style, size, or shape encoding has no effect

- Confirm the channel name is one the mark reads. `Dim.style`, `Dim.shape`, `Dim.opacity`, `Dim.width`, and `Dim.height` are standard visual channels. `VectorMark` additionally reads `VectorMark.rotateDim` and `VectorMark.sizeDim`.
- Use `Encoder.valueOf` for a constant `PaintStyle`, `ShapeSpec`, number, or other visual value. Use `Encoder.of` when the value changes by row.
- For color scales, verify the style encoder returns a value that the selected `ScaleSpec` can map. A raw `PaintStyle` is already a final style and does not need color interpolation.
- For point sizes, verify both position and size values are finite. A valid size alone cannot create a point when `PointLayout` cannot pick x or y.

## Grouping, stacking, and dodging errors

- Add `Dim.series` when paths, areas, intervals, or boxes need independent series. Many marks add `MaybeSeriesTransform`, but that transform only uses data available in the series channel.
- Use `StackMarkTransform` when the mark needs `x0/x1` or `y0/y1` accumulated ranges. Confirm the `channel` and `groupBy` match the encoded axis.
- Use `DodgeTransform` when categories should remain aligned but series should occupy separate band slots. Check the transform's `groupBy`, `markTypes`, and `axisIds` when multiple marks participate.
- Grouped box marks must provide enough observations for the selected `BoxType`. If the main list has fewer than the minimum count, `BoxHelper.compute` returns null and clears the element.

## Error-oriented inspection checklist

When the symptom is still unclear, inspect these values at the nearest available breakpoint or log point

1. `mark.runtimeType`, `mark.expectedCoordType`, and `mark.coordId`
2. `dataProvider.length` after initialization
3. encoder dimensions and raw accessor results
4. inferred scale type, domain, and range for x and y
5. transformed `Datum.xList`, `Datum.yList`, and the relevant visual channels
6. the selected layout's computed attribute before `toShape`
7. `clip`, coordinate padding, coordinate paint boundary, and label bounds

The closest implementation files are usually `lib/src/marks/<mark>.dart`, `lib/src/runtime/encode/encoder.dart`, `lib/src/runtime/data/frame/data_frame.dart`, and the coordinate view selected by `ChartOption`.
