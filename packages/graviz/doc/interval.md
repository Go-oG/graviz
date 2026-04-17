# IntervalMark

## 作用

`IntervalMark<D>` 把 x、y 位置区间绘制成矩形，在极坐标系中默认绘制成扇形。它是柱状图、条形图、直方图、饼图、环图和漏斗图的基础 Mark。

单个连续值会从比例尺基线延伸到该值；列表值可以显式指定区间。分类位置会使用对应 Band 的宽度。

## 基本使用

柱状图通常把分类字段编码到 x，把数值字段编码到 y。饼图可在极坐标系中使用同样的 Interval，并将分类映射到样式或系列。

## 字段说明

以下仅列出 `IntervalMark` 特有字段。通用字段见 [Mark 公共字段](common.md)。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `corner` | `Corner`，默认 `Corner.zero` | 矩形或扇形四角的圆角配置 |
| `padAngle` | `Angle`，默认 `Angle.zero` | 极坐标扇区之间的角度间隔 |
| `arcInPolar` | `bool`，默认 `true` | 在极坐标系中是否使用圆弧扇区；为 `false` 时仍使用矩形 |

`IntervalMark.funnel` 还提供 `collapseLast` 字段，用于控制漏斗最后一段是否收缩，并固定使用漏斗 Shape。

## 示例：柱状图

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    IntervalMark<Map<String, Object>>(
      encoders: [
        xField<Map<String, Object>>('category'),
        yField<Map<String, Object>>('value'),
      ],
      dataProvider: ConstDataProvider([
        {'category': 'A', 'value': 18},
        {'category': 'B', 'value': 31},
        {'category': 'C', 'value': 24},
      ]),
      corner: const Corner.all(4),
    ),
  ],
);
```

## 示例：漏斗图

```dart
final funnel = IntervalMark<Map<String, Object>>.funnel(
  encoders: [
    xField<Map<String, Object>>('stage'),
    yField<Map<String, Object>>('value'),
  ],
  dataProvider: ConstDataProvider([
    {'stage': 'Visit', 'value': 100},
    {'stage': 'Trial', 'value': 62},
    {'stage': 'Paid', 'value': 28},
  ]),
  collapseLast: true,
);
```
