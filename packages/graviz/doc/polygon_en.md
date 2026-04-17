# PolygonMark

## Purpose

`PolygonMark<D>` draws one polygon for each data item. The x and y encodings each return a list of vertex coordinates, and the two lists are paired by index to form the polygon. It is suitable for two-dimensional bins, contour regions, map cells, and custom polygons.

## Basic Usage

Have the x encoding return the x values of all vertices and the y encoding return the corresponding y values. The two lists should have the same length and contain enough vertices to form a valid polygon.

## Fields

`PolygonMark` has no additional unique fields. See [Common Mark Fields](common_en.md) for shared fields.

## Example: Triangular Region

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    PolygonMark<Map<String, Object>>(
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (row, _) => row['xs']),
        Encoder.of(dim: Dim.y, accessor: (row, _) => row['ys']),
      ],
      dataProvider: ConstDataProvider([
        {
          'xs': [0, 2, 1],
          'ys': [0, 0, 2],
        },
      ]),
    ),
  ],
);
```
