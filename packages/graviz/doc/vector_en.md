# VectorMark

## Purpose

`VectorMark<D>` draws a line segment with a length and direction centered at x and y, and can add an arrow at its endpoint. It is suitable for visualizing vector fields, wind fields, velocity directions, and forces.

Direction is measured in degrees: 0 degrees points right and 90 degrees points up. Length is read from `VectorMark.sizeDim` first, then falls back to `Dim.width` and `Dim.height` in that order when the channel is absent.

## Basic Usage

Provide x, y, rotation-angle, and length encodings. Use `VectorMark.rotateDim` for the rotation channel and `VectorMark.sizeDim` for the length channel.

## Fields

`VectorMark` has no additional unique fields. See [Common Mark Fields](common_en.md) for shared fields and common directional-marker fields.

## Example: Simple Vector Field

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    VectorMark<Map<String, num>>(
      encoders: [
        xField<Map<String, num>>('x'),
        yField<Map<String, num>>('y'),
        Encoder.of(
          dim: VectorMark.rotateDim,
          accessor: (row, _) => row['angle'],
        ),
        Encoder.of(
          dim: VectorMark.sizeDim,
          accessor: (row, _) => row['speed'],
          scale: const ScaleSpec(ranges: [12, 36]),
        ),
      ],
      dataProvider: ConstDataProvider([
        {'x': 0, 'y': 0, 'angle': 15, 'speed': 4},
        {'x': 1, 'y': 1, 'angle': 80, 'speed': 8},
        {'x': 2, 'y': 0, 'angle': 145, 'speed': 6},
      ]),
      arrowSize: const Num.fixed(6),
    ),
  ],
);
```
