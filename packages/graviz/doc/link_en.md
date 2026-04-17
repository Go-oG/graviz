# LinkMark

## Purpose

`LinkMark<D>` draws a connection from a source to a target for each data item. It supports straight lines, arcs, smooth curves, and `vhv` orthogonal paths, and can draw an arrow at the target. It is suitable for relationship graphs, flow diagrams, and directional connections between data points.

The x and y encodings typically return two values representing the source and target. When only one value is returned, the source and target are identical on that axis.

## Basic Usage

Encode `[start, end]` on x and y, and select the path form through `shapeType`. Enable `arrow` when direction needs to be shown.

## Fields

Only fields unique to `LinkMark` are listed below. See [Common Mark Fields](common_en.md) for shared fields and common directional-marker fields.

| Field | Type and Default | Description |
| --- | --- | --- |
| `cornerRatio` | `double`, defaults to `1 / 3` | Position ratio of the middle segment in a `vhv` path; also controls the intermediate arc radius in polar coordinates |
| `shapeType` | `ShapeType`, defaults to `NamedShapeType('link')` | Path form; supported names include `link`, `arc`, `smooth`, and `vhv` |

## Example: Smooth Connection with an Arrow

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    LinkMark<Map<String, Object>>(
      arrow: true,
      arrowSize: Num.fixed(6),
      shapeType: const NamedShapeType('smooth'),
      encoders: [
        Encoder.of(
          dim: Dim.x,
          accessor: (row, _) => [row['x0'], row['x1']],
        ),
        Encoder.of(
          dim: Dim.y,
          accessor: (row, _) => [row['y0'], row['y1']],
        ),
      ],
      dataProvider: ConstDataProvider([
        {'x0': 10, 'y0': 20, 'x1': 80, 'y1': 65},
        {'x0': 20, 'y0': 75, 'x1': 90, 'y1': 30},
      ]),
    ),
  ],
);
```
