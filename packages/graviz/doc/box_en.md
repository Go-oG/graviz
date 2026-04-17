# BoxMark

## Purpose

`BoxMark<D>` draws box plots and candlestick charts. Statistical values should be supplied as a list on one position channel, while the other position channel provides the category or determines the shape width.

- `BoxType.boxplot` requires at least five values, interpreted in order as the lower whisker endpoint, first quartile, median, third quartile, and upper whisker endpoint; any additional values are treated as outliers
- `BoxType.candlestick` requires at least four values, interpreted in order as the first whisker endpoint, first box boundary, second box boundary, and second whisker endpoint

## Basic Usage

Encode the category field on x and the list of statistical values on y, then use `boxType` to select a box plot or candlestick chart.

## Fields

Only fields unique to `BoxMark` are listed below. See [Common Mark Fields](common_en.md) for shared fields.

| Field | Type and Default | Description |
| --- | --- | --- |
| `boxType` | `BoxType`, defaults to `candlestick` | Selects a four-value candlestick layout or a five-value box-plot layout |

## Example: Box Plot

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    BoxMark<Map<String, Object>>(
      boxType: BoxType.boxplot,
      encoders: [
        xField<Map<String, Object>>('day'),
        yField<Map<String, Object>>('values'),
      ],
      dataProvider: ConstDataProvider([
        {'day': 'Mon', 'values': [3, 5, 7, 10, 12]},
        {'day': 'Tue', 'values': [2, 4, 8, 11, 15]},
        {'day': 'Wed', 'values': [4, 6, 9, 13, 16]},
      ]),
    ),
  ],
);
```
