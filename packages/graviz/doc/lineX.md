# LineXMark

## 作用

`LineXMark<D>` 在指定 x 位置绘制贯穿绘图区的竖直参考线。它适合阈值线、事件时间线、均值线和区间边界，不需要 y 编码。

如果 x 使用 Band 比例尺，`bandOffset` 可以在当前 Band 内移动参考线。

## 基本使用

每条数据只需编码 `Dim.x`。一个数据值生成一条竖线；如果希望绘制固定常量线，可以用仅含一个值的 `ConstDataProvider`。

## 字段说明

`LineXMark` 没有额外的特有字段。通用字段、直接定位字段以及参考线 Mark 公共字段见 [Mark 公共字段](common.md)。

## 示例：固定事件线

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    LineXMark<num>(
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (value, _) => value),
      ],
      dataProvider: ConstDataProvider([2020]),
      dash: const [4, 2],
    ),
  ],
);
```
