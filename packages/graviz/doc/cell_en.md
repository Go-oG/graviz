# CellMark

## Purpose

`CellMark<D>` draws rectangular cells at intersections of two discrete x and y positions. It is primarily used for heatmaps, matrix charts, and waffle charts. It sets the Band spacing on both axes to 0 so adjacent cells completely fill the grid.

## Basic Usage

Encode the row and column fields to `Dim.x` and `Dim.y`, then encode a value or style to `Dim.style`. A style encoding can return a `PaintStyle` directly, or return a numeric value and map it to colors through `ScaleSpec`.

## Fields

`CellMark` has no additional unique fields. See [Common Mark Fields](common_en.md) for shared fields.

## Example: Heatmap

```dart
import 'dart:ui';

import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    CellMark<Map<String, Object>>(
      encoders: [
        xField<Map<String, Object>>('hour'),
        yField<Map<String, Object>>('day'),
        Encoder.of(
          dim: Dim.style,
          accessor: (row, _) => row['value'],
          scale: const ScaleSpec(
            domains: [0, 100],
            ranges: [Color(0xffedf8fb), Color(0xff006d2c)],
          ),
        ),
      ],
      dataProvider: ConstDataProvider([
        {'day': 'Mon', 'hour': '09:00', 'value': 18},
        {'day': 'Mon', 'hour': '12:00', 'value': 72},
        {'day': 'Tue', 'hour': '09:00', 'value': 45},
        {'day': 'Tue', 'hour': '12:00', 'value': 90},
      ]),
    ),
  ],
);
```
