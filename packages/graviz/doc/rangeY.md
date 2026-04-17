# RangeYMark

## 作用

`RangeYMark<D>` 根据 y 范围绘制横向铺满绘图区的区域。它等价于固定 `extendX: true` 的 `RangeMark`，适合安全区间、目标带和 y 轴阈值背景。

## 基本使用

y 编码返回 `[start, end]`，无需提供 x 编码。每条数据生成一个横向区域。

## 字段说明

`RangeYMark` 没有额外的特有字段。通用字段以及范围 Mark 公共字段见 [Mark 公共字段](common.md)。

## 示例：目标值区间

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    RangeYMark<List<num>>(
      encoders: [
        Encoder.of(dim: Dim.y, accessor: (range, _) => range),
      ],
      dataProvider: ConstDataProvider([
        [60, 80],
      ]),
      cornerRadius: 3,
    ),
  ],
);
```
