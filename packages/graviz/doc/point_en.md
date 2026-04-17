# PointMark

## Purpose

`PointMark<D>` draws an independent Shape at the x and y position of each data item. It is the foundational Mark for scatter plots, bubble charts, data nodes, and image markers.

In addition to position, commonly used encodings include `Dim.width`, `Dim.height`, `Dim.shape`, `Dim.style`, `Dim.opacity`, and `Dim.rotate`.

## Basic Usage

Provide x and y encodings for the data. Use width and height to control size, shape to select a circle, rectangle, image, or another Shape, and style to control fill and outline.

## Fields

`PointMark` has no additional unique fields. See [Common Mark Fields](common_en.md) for shared fields.

## Example: Bubble Chart

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    PointMark<Map<String, Object>>(
      encoders: [
        xField<Map<String, Object>>('height'),
        yField<Map<String, Object>>('weight'),
        Encoder.of(
          dim: Dim.width,
          accessor: (row, _) => row['age'],
          scale: const ScaleSpec(ranges: [6, 24]),
        ),
        Encoder.of(
          dim: Dim.height,
          accessor: (row, _) => row['age'],
          scale: const ScaleSpec(ranges: [6, 24]),
        ),
        Encoder.valueOf(dim: Dim.shape, value: ShapeType.circle),
      ],
      dataProvider: ConstDataProvider([
        {'height': 165, 'weight': 55, 'age': 22},
        {'height': 178, 'weight': 72, 'age': 35},
        {'height': 185, 'weight': 80, 'age': 48},
      ]),
    ),
  ],
);
```
