# RangeMark

## 作用

`RangeMark<D>` 根据 x、y 的范围绘制矩形区域，常用于高亮时间段、阈值区间、置信区域和图表背景分区。

x、y 编码通常返回两个值。`extendX` 或 `extendY` 可以让区域在对应方向铺满整个绘图区。

## 基本使用

为每条数据提供 `[start, end]` 形式的 x、y 编码。只需要一个方向的区间时，将另一个方向设置为铺满。

## 字段说明

以下仅列出 `RangeMark` 特有字段。通用字段以及范围 Mark 公共字段见 [Mark 公共字段](common.md)。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `extendX` | `bool`，默认 `false` | 是否忽略 x 编码并横向铺满绘图区 |
| `extendY` | `bool`，默认 `false` | 是否忽略 y 编码并纵向铺满绘图区 |

## 示例：高亮矩形区域

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    RangeMark<Map<String, Object>>(
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (row, _) => row['x']),
        Encoder.of(dim: Dim.y, accessor: (row, _) => row['y']),
      ],
      dataProvider: ConstDataProvider([
        {
          'x': [20, 40],
          'y': [60, 90],
        },
      ]),
      cornerRadius: 4,
    ),
  ],
);
```

## 示例：纵向铺满的时间区间

```dart
final eventRange = RangeMark<Map<String, Object>>(
  extendY: true,
  encoders: [
    Encoder.of(dim: Dim.x, accessor: (row, _) => row['period']),
  ],
  dataProvider: ConstDataProvider([
    {
      'period': [DateTime.utc(2025, 1), DateTime.utc(2025, 3)],
    },
  ]),
);
```
