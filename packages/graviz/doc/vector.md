# VectorMark

## 作用

`VectorMark<D>` 以 x、y 为中心绘制具有长度和方向的线段，并可在终点添加箭头。它适合向量场、风场、速度方向和力的可视化。

方向使用角度制：0 度指向右侧，90 度指向上方。长度优先读取 `VectorMark.sizeDim`，没有该通道时依次回退到 `Dim.width` 和 `Dim.height`。

## 基本使用

提供 x、y、旋转角度和长度编码。旋转通道使用 `VectorMark.rotateDim`，长度通道使用 `VectorMark.sizeDim`。

## 字段说明

`VectorMark` 没有额外的特有字段。通用字段以及方向标记公共字段见 [Mark 公共字段](common.md)。

## 示例：简单向量场

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    VectorMark<Map<String, num>>(
      encoders: [
        xField<Map<String, num>>('x'),
        yField<Map<String, num>>('y'),
        Encoder.of(
          dim: VectorMark.rotateDim,
          accessor: (row, _) => row['angle'],
        ),
        Encoder.of(
          dim: VectorMark.sizeDim,
          accessor: (row, _) => row['speed'],
          scale: const ScaleSpec(ranges: [12, 36]),
        ),
      ],
      dataProvider: ConstDataProvider([
        {'x': 0, 'y': 0, 'angle': 15, 'speed': 4},
        {'x': 1, 'y': 1, 'angle': 80, 'speed': 8},
        {'x': 2, 'y': 0, 'angle': 145, 'speed': 6},
      ]),
      arrowSize: const Num.fixed(6),
    ),
  ],
);
```
