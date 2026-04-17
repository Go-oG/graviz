# AreaMark

## Purpose

`AreaMark<D>` connects data points in the same series to form an area. It is commonly used to show quantities over time, stacked areas across multiple series, and range areas with upper and lower bounds.

At least `Dim.x` and `Dim.y` encodings are generally required. After adding `Dim.series` or a style encoding that creates series, a separate area is generated for each series.

## Basic Usage

Provide x and y encodings for the data and create an `AreaMark`. When the y encoding returns two values, it can represent lower and upper bounds. Combine it with `StackMarkTransform` to create stacked areas.

## Fields

Only fields unique to `AreaMark` are listed below. See [Common Mark Fields](common_en.md) for shared fields and common Path Mark fields.

| Field | Type and Default | Description |
| --- | --- | --- |
| `baseline` | `AreaBaseline`, defaults to `zero` | Baseline strategy for the lower boundary of the area; `zero` uses the numeric value 0 on the scale, while `normalizedZero` directly uses the normalized coordinate 0 |

## Example: Basic Area Chart

```dart
import 'package:graviz/graviz.dart';

final data = ConstDataProvider<Map<String, Object>>([
  {'month': 'Jan', 'value': 12},
  {'month': 'Feb', 'value': 18},
  {'month': 'Mar', 'value': 15},
]);

final option = ChartOption(
  marks: [
    AreaMark<Map<String, Object>>(
      encoders: [
        ...xyFields<Map<String, Object>>('month', 'value'),
        Encoder.valueOf(dim: Dim.opacity, value: 0.35),
      ],
      dataProvider: data,
    ),
  ],
);
```

## Example: Percentage Stacked Area Chart

```dart
final data = <Map<String, Object>>[
  {'year': 2024, 'category': 'A', 'value': 12},
  {'year': 2024, 'category': 'B', 'value': 8},
  {'year': 2025, 'category': 'A', 'value': 15},
  {'year': 2025, 'category': 'B', 'value': 10},
];

final stackedArea = AreaMark<Map<String, Object>>(
  encoders: [
    xField<Map<String, Object>>('year'),
    yField<Map<String, Object>>('value'),
    seriesField<Map<String, Object>>('category'),
  ],
  dataProvider: ConstDataProvider(data),
  transforms: [
    StackMarkTransform(),
    NormalizeMarkTransform(),
  ],
);
```
