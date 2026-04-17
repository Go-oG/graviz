# LineMark

## 作用

`LineMark<D>` 把同一系列中的数据点连接为折线或曲线，用于趋势、时间序列和多系列对比。与按输入顺序连接的 `PathMark` 相比，`LineMark` 会根据位置值排序节点，更适合常规数据图表。

通常至少需要 `Dim.x` 和 `Dim.y` 编码。`Dim.series`、`Dim.style` 或 `seriesSpecDims` 可以将数据拆成多条线。

## 基本使用

提供 x、y 编码和数据源即可。通过 `lineStyle` 选择直线、阶梯线或平滑曲线，通过 `connectNull` 决定是否跨过空值。

## 字段说明

以下仅列出 `LineMark` 特有字段。通用字段以及路径 Mark 公共字段见 [Mark 公共字段](common.md)。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `compareByX` | `bool?` | 排序轴；`true` 按 x，`false` 按 y，为空时根据数据类型自动判断 |

## 示例：多系列折线图

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    LineMark<Map<String, Object>>(
      encoders: [
        xField<Map<String, Object>>('month'),
        yField<Map<String, Object>>('value'),
        seriesField<Map<String, Object>>('city'),
      ],
      dataProvider: ConstDataProvider([
        {'month': 'Jan', 'city': 'Tokyo', 'value': 7.0},
        {'month': 'Feb', 'city': 'Tokyo', 'value': 6.9},
        {'month': 'Jan', 'city': 'London', 'value': 3.9},
        {'month': 'Feb', 'city': 'London', 'value': 4.2},
      ]),
      lineStyle: MonotoneXCurve(smooth: 0.4),
    ),
  ],
);
```
