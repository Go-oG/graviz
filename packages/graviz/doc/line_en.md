# LineMark

## Purpose

`LineMark<D>` connects data points within the same series as a polyline or curve for trends, time series, and multi-series comparisons. Unlike `PathMark`, which connects points in input order, `LineMark` sorts nodes by position values and is therefore better suited to conventional data charts.

At least `Dim.x` and `Dim.y` encodings are generally required. `Dim.series`, `Dim.style`, or `seriesSpecDims` can split the data into multiple lines.

## Basic Usage

Provide x and y encodings together with a data source. Use `lineStyle` to select a straight, stepped, or smooth line, and `connectNull` to choose whether the line crosses null values.

## Fields

Only fields unique to `LineMark` are listed below. See [Common Mark Fields](common_en.md) for shared fields and common Path Mark fields.

| Field | Type and Default | Description |
| --- | --- | --- |
| `compareByX` | `bool?` | Sorting axis; `true` sorts by x, `false` by y, and omission determines the axis automatically from the data type |

## Example: Multi-Series Line Chart

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    LineMark<Map<String, Object>>(
      encoders: [
        xField<Map<String, Object>>('month'),
        yField<Map<String, Object>>('value'),
        seriesField<Map<String, Object>>('city'),
      ],
      dataProvider: ConstDataProvider([
        {'month': 'Jan', 'city': 'Tokyo', 'value': 7.0},
        {'month': 'Feb', 'city': 'Tokyo', 'value': 6.9},
        {'month': 'Jan', 'city': 'London', 'value': 3.9},
        {'month': 'Feb', 'city': 'London', 'value': 4.2},
      ]),
      lineStyle: MonotoneXCurve(smooth: 0.4),
    ),
  ],
);
```
