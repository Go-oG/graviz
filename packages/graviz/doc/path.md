# PathMark

## 作用

`PathMark<D>` 按数据源中的原始顺序连接同一系列的数据点。它是 `LineMark` 和 `AreaMark` 的基础实现，适合轨迹、轮廓和已经预先排好顺序的自定义路径。

如果业务数据应按 x 或 y 自动排序，通常应使用 `LineMark`；只有输入顺序本身具有几何意义时才直接使用 `PathMark`。

## 基本使用

提供 x、y 编码和数据源。`lineStyle` 控制直线或曲线，`closed` 控制是否闭合，`connectNull` 控制是否跨越空值。

## 字段说明

`PathMark` 没有额外的特有字段。通用字段以及路径 Mark 公共字段见 [Mark 公共字段](common.md)。

## 示例：按输入顺序绘制闭合路径

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    PathMark<Map<String, num>>(
      encoders: [
        xField<Map<String, num>>('x'),
        yField<Map<String, num>>('y'),
      ],
      dataProvider: ConstDataProvider([
        {'x': 0, 'y': 0},
        {'x': 2, 'y': 3},
        {'x': 4, 'y': 0},
      ]),
      closed: true,
    ),
  ],
);
```
