# LinkMark

## 作用

`LinkMark<D>` 为每条数据绘制一条从起点到终点的连接线。它支持直线、圆弧、平滑曲线和 `vhv` 正交路径，也可以在终点绘制箭头，适合关系图、迁移图和数据点间的方向连接。

x、y 编码通常返回两个值，分别表示起点和终点。只返回一个值时，该轴的起点和终点相同。

## 基本使用

将 `[start, end]` 分别编码到 x 和 y，通过 `shapeType` 选择路径形态。需要方向时启用 `arrow`。

## 字段说明

以下仅列出 `LinkMark` 特有字段。通用字段以及方向标记公共字段见 [Mark 公共字段](common.md)。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `cornerRatio` | `double`，默认 `1 / 3` | `vhv` 路径中段的位置比例；极坐标下也控制中间圆弧半径 |
| `shapeType` | `ShapeType`，默认 `NamedShapeType('link')` | 路径形态，名称支持 `link`、`arc`、`smooth`、`vhv` |

## 示例：带箭头的平滑连接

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
