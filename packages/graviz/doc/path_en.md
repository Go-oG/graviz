# PathMark

## Purpose

`PathMark<D>` connects data points from the same series in their original data-source order. It is the base implementation of `LineMark` and `AreaMark`, and is suitable for trajectories, contours, and custom paths whose points are already ordered.

If domain data should be sorted automatically by x or y, use `LineMark` in most cases. Use `PathMark` directly only when the input order itself has geometric meaning.

## Basic Usage

Provide x and y encodings together with a data source. `lineStyle` controls whether the line is straight or curved, `closed` controls whether the path closes, and `connectNull` controls whether it crosses null values.

## Fields

`PathMark` has no additional unique fields. See [Common Mark Fields](common_en.md) for shared fields and common Path Mark fields.

## Example: Drawing a Closed Path in Input Order

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    PathMark<Map<String, num>>(
      encoders: [
        xField<Map<String, num>>('x'),
        yField<Map<String, num>>('y'),
      ],
      dataProvider: ConstDataProvider([
        {'x': 0, 'y': 0},
        {'x': 2, 'y': 3},
        {'x': 4, 'y': 0},
      ]),
      closed: true,
    ),
  ],
);
```
