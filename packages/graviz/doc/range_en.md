# RangeMark

## Purpose

`RangeMark<D>` draws rectangular regions from x and y ranges. It is commonly used to highlight time spans, threshold intervals, confidence regions, and chart background bands.

The x and y encodings typically return two values. `extendX` or `extendY` can make the region span the entire plot area in the corresponding direction.

## Basic Usage

Provide x and y encodings in `[start, end]` form for each data item. When only one direction needs an interval, configure the other direction to span the plot area.

## Fields

Only fields unique to `RangeMark` are listed below. See [Common Mark Fields](common_en.md) for shared fields and common Range Mark fields.

| Field | Type and Default | Description |
| --- | --- | --- |
| `extendX` | `bool`, defaults to `false` | Whether to ignore the x encoding and span the plot area horizontally |
| `extendY` | `bool`, defaults to `false` | Whether to ignore the y encoding and span the plot area vertically |

## Example: Highlighted Rectangular Region

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    RangeMark<Map<String, Object>>(
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (row, _) => row['x']),
        Encoder.of(dim: Dim.y, accessor: (row, _) => row['y']),
      ],
      dataProvider: ConstDataProvider([
        {
          'x': [20, 40],
          'y': [60, 90],
        },
      ]),
      cornerRadius: 4,
    ),
  ],
);
```

## Example: Time Interval Spanning Vertically

```dart
final eventRange = RangeMark<Map<String, Object>>(
  extendY: true,
  encoders: [
    Encoder.of(dim: Dim.x, accessor: (row, _) => row['period']),
  ],
  dataProvider: ConstDataProvider([
    {
      'period': [DateTime.utc(2025, 1), DateTime.utc(2025, 3)],
    },
  ]),
);
```
