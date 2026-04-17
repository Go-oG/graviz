# PolygonMark

## 作用

`PolygonMark<D>` 为每条数据绘制一个多边形。x、y 编码各自返回一组顶点坐标，两个列表按索引配对组成多边形。它适合二维分箱、等值区域、地图单元和自定义多边形。

## 基本使用

让 x 编码返回所有顶点的 x 值，让 y 编码返回对应的 y 值。两个列表应具有相同长度，并至少形成一个有效多边形。

## 字段说明

`PolygonMark` 没有额外的特有字段。通用字段见 [Mark 公共字段](common.md)。

## 示例：三角形区域

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    PolygonMark<Map<String, Object>>(
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (row, _) => row['xs']),
        Encoder.of(dim: Dim.y, accessor: (row, _) => row['ys']),
      ],
      dataProvider: ConstDataProvider([
        {
          'xs': [0, 2, 1],
          'ys': [0, 0, 2],
        },
      ]),
    ),
  ],
);
```
