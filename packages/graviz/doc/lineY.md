# LineYMark

## 作用

`LineYMark<D>` 在指定 y 位置绘制贯穿绘图区的水平参考线。它常用于零线、目标值、平均值和上下限，不需要 x 编码。

如果 y 使用 Band 比例尺，`bandOffset` 可以在当前 Band 内调整参考线位置。

## 基本使用

每条数据只需编码 `Dim.y`。一个数据值生成一条横线；固定参考线可以使用仅含一个值的数据源。

## 字段说明

`LineYMark` 没有额外的特有字段。通用字段、直接定位字段以及参考线 Mark 公共字段见 [Mark 公共字段](common.md)。

## 示例：零线

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    LineYMark<num>(
      encoders: [
        Encoder.of(dim: Dim.y, accessor: (value, _) => value),
      ],
      dataProvider: ConstDataProvider([0]),
      dash: const [3, 3],
    ),
  ],
);
```
