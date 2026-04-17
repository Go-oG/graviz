# LineXMark

## Purpose

`LineXMark<D>` draws a vertical reference line across the plot area at a specified x position. It is suitable for threshold lines, event timelines, mean lines, and interval boundaries, and requires no y encoding.

When x uses a Band scale, `bandOffset` can move the reference line within the current Band.

## Basic Usage

Each data item only needs a `Dim.x` encoding. One data value generates one vertical line. To draw a fixed constant line, use a `ConstDataProvider` containing a single value.

## Fields

`LineXMark` has no additional unique fields. See [Common Mark Fields](common_en.md) for shared fields, direct position fields, and common reference-line Mark fields.

## Example: Fixed Event Line

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    LineXMark<num>(
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (value, _) => value),
      ],
      dataProvider: ConstDataProvider([2020]),
      dash: const [4, 2],
    ),
  ],
);
```
