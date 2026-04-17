# RectMark

## Purpose

`RectMark<D>` is a low-level rectangular Mark. Its pixel or percentage boundaries can be specified directly through x, x1, y, and y1, or derived from two values in each position encoding. It is suitable for custom background blocks, fixed layout elements, and binned data that already contains complete ranges.

If rectangle dimensions come from categorical Bands and adjacent cells should fill the grid, prefer `CellMark`. Use `IntervalMark` for conventional column or bar charts.

## Basic Usage

- Fixed rectangle: use `RectMark.of`
- Data-driven rectangle: provide `dataProvider` and have the x and y encodings each return two boundary values
- Mixed mode: supply some boundaries directly with `xGetter` and related fields, and read the remaining boundaries from encodings

## Fields

Only fields unique to `RectMark` are listed below. See [Common Mark Fields](common_en.md) for shared fields and direct position fields.

| Field | Type and Default | Description |
| --- | --- | --- |
| `x1Getter` | `Num Function(D, int)?` | Directly obtains the second x boundary of the rectangle |
| `y1Getter` | `Num Function(D, int)?` | Directly obtains the second y boundary of the rectangle |

## Example: Fixed Percentage-Based Rectangle

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    RectMark.of(
      x: const Num.percent(0.1),
      x1: const Num.percent(0.4),
      y: const Num.percent(0.2),
      y1: const Num.percent(0.6),
    ),
  ],
);
```

## Example: Data-Driven Rectangle

```dart
final ranges = RectMark<Map<String, Object>>(
  encoders: [
    Encoder.of(dim: Dim.x, accessor: (row, _) => row['x']),
    Encoder.of(dim: Dim.y, accessor: (row, _) => row['y']),
  ],
  dataProvider: ConstDataProvider([
    {
      'x': [10, 30],
      'y': [20, 50],
    },
  ]),
);
```
