# ShapeMark

## 作用

`ShapeMark<D>` 在指定位置绘制任意 `ShapeType`，既可作为数据驱动标记，也可用 `ShapeMark.of` 放置单个固定图形。它适合图表注释、徽章、图标和不需要 `PointMark` 自动尺寸语义的自定义 Shape。

## 基本使用

- 固定图形：使用 `ShapeMark.of` 指定 Shape 和直接坐标
- 数据驱动图形：用 x、y 编码确定位置，用 `Dim.shape` 编码或 `shapes` 列表确定 Shape
- `xGetter`、`yGetter` 的优先级高于位置编码

## 字段说明

以下仅列出 `ShapeMark` 特有字段。通用字段以及直接定位字段见 [Mark 公共字段](common.md)。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `shapes` | `List<ShapeType>`，默认空 | 按数据索引提供默认 Shape；未命中时回退为矩形 |

## 示例：固定星形注释

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    ShapeMark.of(
      shape: ShapeType.star,
      x: const Num.percent(0.5),
      y: const Num.percent(0.3),
      encoders: [
        Encoder.valueOf(dim: Dim.width, value: 24),
        Encoder.valueOf(dim: Dim.height, value: 24),
      ],
    ),
  ],
);
```
