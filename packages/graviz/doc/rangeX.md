# RangeXMark

## 作用

`RangeXMark<D>` 根据 x 范围绘制纵向铺满绘图区的区域。它等价于固定 `extendY: true` 的 `RangeMark`，适合时间窗口、x 轴阈值带和事件阶段背景。

## 基本使用

x 编码返回 `[start, end]`，无需提供 y 编码。每条数据生成一个纵向区域。

## 字段说明

`RangeXMark` 没有额外的特有字段。通用字段以及范围 Mark 公共字段见 [Mark 公共字段](common.md)。

## 示例：时间窗口

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    RangeXMark<Map<String, Object>>(
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (row, _) => row['period']),
      ],
      dataProvider: ConstDataProvider([
        {
          'period': [DateTime.utc(2025, 1), DateTime.utc(2025, 3)],
        },
        {
          'period': [DateTime.utc(2025, 7), DateTime.utc(2025, 8)],
        },
      ]),
    ),
  ],
);
```
