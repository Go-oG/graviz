# ShapeMark

## Purpose

`ShapeMark<D>` draws any `ShapeType` at a specified position. It can be used as a data-driven marker or to place a single fixed shape with `ShapeMark.of`. It is suitable for chart annotations, badges, icons, and custom Shapes that do not need the automatic sizing semantics of `PointMark`.

## Basic Usage

- Fixed shape: use `ShapeMark.of` to specify the Shape and direct coordinates
- Data-driven shapes: determine positions with x and y encodings, and determine Shapes with a `Dim.shape` encoding or the `shapes` list
- `xGetter` and `yGetter` take precedence over position encodings

## Fields

Only fields unique to `ShapeMark` are listed below. See [Common Mark Fields](common_en.md) for shared fields and direct position fields.

| Field | Type and Default | Description |
| --- | --- | --- |
| `shapes` | `List<ShapeType>`, empty by default | Supplies default Shapes by data index; falls back to a rectangle when no item matches |

## Example: Fixed Star Annotation

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    ShapeMark.of(
      shape: ShapeType.star,
      x: const Num.percent(0.5),
      y: const Num.percent(0.3),
      encoders: [
        Encoder.valueOf(dim: Dim.width, value: 24),
        Encoder.valueOf(dim: Dim.height, value: 24),
      ],
    ),
  ],
);
```
