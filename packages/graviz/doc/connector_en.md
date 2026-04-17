# ConnectorMark

## Purpose

`ConnectorMark<D>` draws orthogonal polyline connectors between a set of source and target points, and can draw a triangular marker at the target. It is suitable for waterfall chart connectors, data annotation leader lines, and other scenarios requiring a polyline path with endpoint offsets.

Both x and y encodings can return two values representing the source and target. When only one value is returned, the source and target are identical on that axis.

## Basic Usage

Provide x and y encodings in `[start, end]` form for each data item. Use `connectLength1` to control the length of the first segment and the offset fields to avoid overlapping the connected shapes.

## Fields

Only fields unique to `ConnectorMark` are listed below. See [Common Mark Fields](common_en.md) for shared fields.

| Field | Type and Default | Description |
| --- | --- | --- |
| `endMarker` | `bool`, defaults to `true` | Whether to draw a triangular marker at the target |
| `connectLength1` | `double`, defaults to `0` | Length in pixels of the first orthogonal segment extending from the source |
| `offsetX` | `double`, defaults to `0` | Fallback x offset shared by the source and target |
| `offsetY` | `double`, defaults to `0` | Fallback y offset shared by the source and target |
| `sourceOffsetX` | `double?` | Source x offset; uses `offsetX` when omitted |
| `sourceOffsetY` | `double?` | Source y offset; uses `offsetY` when omitted |
| `targetOffsetX` | `double?` | Target x offset; uses `offsetX` when omitted |
| `targetOffsetY` | `double?` | Target y offset; uses `offsetY` when omitted |

## Example: Waterfall Chart Connector

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    ConnectorMark<Map<String, Object>>(
      encoders: [
        Encoder.of(
          dim: Dim.x,
          accessor: (row, _) => [row['from'], row['to']],
        ),
        Encoder.of(
          dim: Dim.y,
          accessor: (row, _) => [row['start'], row['end']],
        ),
      ],
      dataProvider: ConstDataProvider([
        {'from': 'Revenue', 'to': 'Profit', 'start': 720, 'end': 600},
      ]),
      connectLength1: 16,
      endMarker: false,
    ),
  ],
);
```
