# PointMark

## 作用

`PointMark<D>` 在每条数据的 x、y 位置绘制一个独立 Shape，是散点图、气泡图、数据节点和图片标记的基础 Mark。

除位置外，常用编码还包括 `Dim.width`、`Dim.height`、`Dim.shape`、`Dim.style`、`Dim.opacity` 和 `Dim.rotate`。

## 基本使用

为数据提供 x、y 编码。用 width 和 height 控制大小，用 shape 选择圆、矩形、图片或其他 Shape，用 style 控制填充和描边。

## 字段说明

`PointMark` 没有额外的特有字段。通用字段见 [Mark 公共字段](common.md)。

## 示例：气泡图

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    PointMark<Map<String, Object>>(
      encoders: [
        xField<Map<String, Object>>('height'),
        yField<Map<String, Object>>('weight'),
        Encoder.of(
          dim: Dim.width,
          accessor: (row, _) => row['age'],
          scale: const ScaleSpec(ranges: [6, 24]),
        ),
        Encoder.of(
          dim: Dim.height,
          accessor: (row, _) => row['age'],
          scale: const ScaleSpec(ranges: [6, 24]),
        ),
        Encoder.valueOf(dim: Dim.shape, value: ShapeType.circle),
      ],
      dataProvider: ConstDataProvider([
        {'height': 165, 'weight': 55, 'age': 22},
        {'height': 178, 'weight': 72, 'age': 35},
        {'height': 185, 'weight': 80, 'age': 48},
      ]),
    ),
  ],
);
```
