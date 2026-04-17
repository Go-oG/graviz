# RangeXMark

## Purpose

`RangeXMark<D>` draws a region from an x range that spans the plot area vertically. It is equivalent to a `RangeMark` with `extendY: true`, and is suitable for time windows, x-axis threshold bands, and event-phase backgrounds.

## Basic Usage

The x encoding returns `[start, end]`; no y encoding is needed. Each data item generates one vertical region.

## Fields

`RangeXMark` has no additional unique fields. See [Common Mark Fields](common_en.md) for shared fields and common Range Mark fields.

## Example: Time Windows

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    RangeXMark<Map<String, Object>>(
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (row, _) => row['period']),
      ],
      dataProvider: ConstDataProvider([
        {
          'period': [DateTime.utc(2025, 1), DateTime.utc(2025, 3)],
        },
        {
          'period': [DateTime.utc(2025, 7), DateTime.utc(2025, 8)],
        },
      ]),
    ),
  ],
);
```
