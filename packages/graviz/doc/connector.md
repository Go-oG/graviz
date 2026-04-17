# ConnectorMark

## 作用

`ConnectorMark<D>` 在一组起点和终点之间绘制正交折线连接器，并可在终点绘制三角标记。它适合瀑布图连接线、数据标注引导线等需要折线路径和端点偏移的场景。

x、y 编码都可以返回两个值，分别表示起点和终点。只返回一个值时，该轴的起点和终点相同。

## 基本使用

为每条数据提供 `[start, end]` 形式的 x、y 编码。用 `connectLength1` 控制第一段折线长度，用偏移字段避开被连接的图形。

## 字段说明

以下仅列出 `ConnectorMark` 特有字段。通用字段见 [Mark 公共字段](common.md)。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `endMarker` | `bool`，默认 `true` | 是否在终点绘制三角标记 |
| `connectLength1` | `double`，默认 `0` | 从起点伸出的第一段正交线长度，单位为像素 |
| `offsetX` | `double`，默认 `0` | 起点和终点共用的 x 偏移后备值 |
| `offsetY` | `double`，默认 `0` | 起点和终点共用的 y 偏移后备值 |
| `sourceOffsetX` | `double?` | 起点 x 偏移；为空时使用 `offsetX` |
| `sourceOffsetY` | `double?` | 起点 y 偏移；为空时使用 `offsetY` |
| `targetOffsetX` | `double?` | 终点 x 偏移；为空时使用 `offsetX` |
| `targetOffsetY` | `double?` | 终点 y 偏移；为空时使用 `offsetY` |

## 示例：瀑布图连接器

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
