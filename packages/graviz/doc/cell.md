# CellMark

## 作用

`CellMark<D>` 为 x、y 两个离散位置的交叉区域绘制矩形单元格，主要用于热力图、矩阵图和华夫饼图。它会把两个轴的 Band 间距调整为 0，使相邻单元格完整铺满网格。

## 基本使用

将行、列字段分别编码到 `Dim.x` 和 `Dim.y`，再将数值或样式编码到 `Dim.style`。样式编码可以直接返回 `PaintStyle`，也可以返回数值并通过 `ScaleSpec` 映射颜色。

## 字段说明

`CellMark` 没有额外的特有字段。通用字段见 [Mark 公共字段](common.md)。

## 示例：热力图

```dart
import 'dart:ui';

import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    CellMark<Map<String, Object>>(
      encoders: [
        xField<Map<String, Object>>('hour'),
        yField<Map<String, Object>>('day'),
        Encoder.of(
          dim: Dim.style,
          accessor: (row, _) => row['value'],
          scale: const ScaleSpec(
            domains: [0, 100],
            ranges: [Color(0xffedf8fb), Color(0xff006d2c)],
          ),
        ),
      ],
      dataProvider: ConstDataProvider([
        {'day': 'Mon', 'hour': '09:00', 'value': 18},
        {'day': 'Mon', 'hour': '12:00', 'value': 72},
        {'day': 'Tue', 'hour': '09:00', 'value': 45},
        {'day': 'Tue', 'hour': '12:00', 'value': 90},
      ]),
    ),
  ],
);
```
