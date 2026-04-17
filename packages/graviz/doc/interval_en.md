# IntervalMark

## Purpose

`IntervalMark<D>` draws x and y position intervals as rectangles, or as sectors by default in polar coordinates. It is the foundational Mark for column charts, bar charts, histograms, pie charts, donut charts, and funnel charts.

A single continuous value extends from the scale baseline to that value, while a list can specify an interval explicitly. A categorical position uses the width of its corresponding Band.

## Basic Usage

A column chart typically encodes a categorical field on x and a numeric field on y. A pie chart can use the same Interval in polar coordinates and map categories to style or series.

## Fields

Only fields unique to `IntervalMark` are listed below. See [Common Mark Fields](common_en.md) for shared fields.

| Field | Type and Default | Description |
| --- | --- | --- |
| `corner` | `Corner`, defaults to `Corner.zero` | Corner-radius configuration for a rectangle or sector |
| `padAngle` | `Angle`, defaults to `Angle.zero` | Angular spacing between polar sectors |
| `arcInPolar` | `bool`, defaults to `true` | Whether to use arc sectors in polar coordinates; rectangles are still used when `false` |

`IntervalMark.funnel` also provides the `collapseLast` field, which controls whether the final funnel segment narrows, and always uses the funnel Shape.

## Example: Column Chart

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    IntervalMark<Map<String, Object>>(
      encoders: [
        xField<Map<String, Object>>('category'),
        yField<Map<String, Object>>('value'),
      ],
      dataProvider: ConstDataProvider([
        {'category': 'A', 'value': 18},
        {'category': 'B', 'value': 31},
        {'category': 'C', 'value': 24},
      ]),
      corner: const Corner.all(4),
    ),
  ],
);
```

## Example: Funnel Chart

```dart
final funnel = IntervalMark<Map<String, Object>>.funnel(
  encoders: [
    xField<Map<String, Object>>('stage'),
    yField<Map<String, Object>>('value'),
  ],
  dataProvider: ConstDataProvider([
    {'stage': 'Visit', 'value': 100},
    {'stage': 'Trial', 'value': 62},
    {'stage': 'Paid', 'value': 28},
  ]),
  collapseLast: true,
);
```
