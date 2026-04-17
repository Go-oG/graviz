# LineYMark

## Purpose

`LineYMark<D>` draws a horizontal reference line across the plot area at a specified y position. It is commonly used for zero lines, target values, averages, and upper or lower limits, and requires no x encoding.

When y uses a Band scale, `bandOffset` can adjust the position of the reference line within the current Band.

## Basic Usage

Each data item only needs a `Dim.y` encoding. One data value generates one horizontal line. A fixed reference line can use a data source containing a single value.

## Fields

`LineYMark` has no additional unique fields. See [Common Mark Fields](common_en.md) for shared fields, direct position fields, and common reference-line Mark fields.

## Example: Zero Line

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    LineYMark<num>(
      encoders: [
        Encoder.of(dim: Dim.y, accessor: (value, _) => value),
      ],
      dataProvider: ConstDataProvider([0]),
      dash: const [3, 3],
    ),
  ],
);
```
