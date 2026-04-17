# TextMark

## Purpose

`TextMark<D>` draws text at specified positions and can be used for data labels, peak annotations, explanatory text, and fixed titles. Text content is provided by a `Dim.label` encoding. Positions can come from x and y encodings, or be specified directly through Getters or `TextMark.of`.

## Basic Usage

- Data-driven text: encode x, y, and `Dim.label`
- Fixed text: use `TextMark.of`
- Use `align` and `offset` to adjust text relative to its anchor, and `style` to set fonts and decorations

## Fields

Only fields unique to `TextMark` are listed below. See [Common Mark Fields](common_en.md) for shared fields and direct position fields.

| Field | Type and Default | Description |
| --- | --- | --- |
| `style` | `LabelStyle Function(D, int)?` | Returns font, rotation, decoration, line count, and other styles for each text item |
| `maxWidth` | `double?` | Default maximum text width; the data's width or maxWidth encoding can override it |
| `maxHeight` | `double?` | Default maximum text height; the data's height or maxHeight encoding can override it |
| `align` | `Alignment Function(D, int)?` | Text alignment relative to the anchor, defaults to `Alignment.topLeft` |
| `offset` | `Offset Function(D, int)?` | Pixel offset of the text anchor, defaults to `Offset.zero` |

## Example: Fixed Text

```dart
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    TextMark.of(
      text: 'Target value',
      x: const Num.percent(0.75),
      y: const Num.percent(0.2),
      align: Alignment.center,
    ),
  ],
);
```

## Example: Data-Driven Labels

```dart
final labels = TextMark<Map<String, Object>>(
  encoders: [
    xField<Map<String, Object>>('month'),
    yField<Map<String, Object>>('value'),
    Encoder.of(
      dim: Dim.label,
      accessor: (row, _) => '${row['value']}',
    ),
  ],
  dataProvider: ConstDataProvider([
    {'month': 'Jan', 'value': 18},
    {'month': 'Feb', 'value': 24},
  ]),
  align: (_, _) => Alignment.bottomCenter,
  offset: (_, _) => const Offset(0, -8),
);
```
