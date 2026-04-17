# RangeYMark

## Purpose

`RangeYMark<D>` draws a region from a y range that spans the plot area horizontally. It is equivalent to a `RangeMark` with `extendX: true`, and is suitable for safe ranges, target bands, and y-axis threshold backgrounds.

## Basic Usage

The y encoding returns `[start, end]`; no x encoding is needed. Each data item generates one horizontal region.

## Fields

`RangeYMark` has no additional unique fields. See [Common Mark Fields](common_en.md) for shared fields and common Range Mark fields.

## Example: Target Value Range

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    RangeYMark<List<num>>(
      encoders: [
        Encoder.of(dim: Dim.y, accessor: (range, _) => range),
      ],
      dataProvider: ConstDataProvider([
        [60, 80],
      ]),
      cornerRadius: 3,
    ),
  ],
);
```
