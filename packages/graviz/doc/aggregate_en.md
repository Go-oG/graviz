# AggregateMark

## Purpose

`AggregateMark<D>` is an advanced Mark for custom aggregate layouts. It first aggregates the raw data into multiple `AggregateSets<D>` through `AggregateLayout<D>`, then asks the layout object to build a `Shape` for each group. It is suitable for scenarios where multiple input data items produce a single shape, such as Delaunay triangulations and Voronoi cells.

This Mark uses a custom coordinate system. The `AggregateValue.offset` produced by the layout is used directly to build the shape. It should generally contain pixel coordinates within the plot area rather than domain values that still need to be mapped through a scale.

## Basic Usage

1. Provide the raw data through `datas`
2. Implement or use an `AggregateLayout<D>` to group the data and build shapes
3. Use `idFun` to generate a stable ID for each aggregate result
4. Add the `AggregateMark` to `ChartOption.marks`

## Fields

Only fields unique to `AggregateMark` are listed below. See [Common Mark Fields](common_en.md) for shared fields.

| Field | Type and Default | Description |
| --- | --- | --- |
| `datas` | `DataProvider<D>`, required | Raw data source before aggregation |
| `layout` | `AggregateLayout<D>`, required | Defines how data is aggregated and how each aggregate result is converted into a `Shape` |
| `idFun` | `String Function(List<D>)`, required | Generates a stable ID from the raw data in an aggregate group for data updates and shape reuse |

## Example: Delaunay Triangulation

`DelaunayLayout` is a built-in `AggregateLayout` implementation. The coordinates below are interpreted as pixels:

```dart
import 'dart:ui';

import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    AggregateMark<Offset>(
      datas: ConstDataProvider(const [
        Offset(40, 40),
        Offset(180, 60),
        Offset(90, 180),
        Offset(220, 200),
      ]),
      layout: DelaunayLayout<Offset>(
        xFun: (point) => point.dx,
        yFun: (point) => point.dy,
      ),
      idFun: (points) => points
          .map((point) => '${point.dx}:${point.dy}')
          .join('|'),
    ),
  ],
);
```
