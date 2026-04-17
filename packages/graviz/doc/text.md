# TextMark

## 作用

`TextMark<D>` 在指定位置绘制文本，可用于数据标签、峰值注释、说明文字和固定标题。文本内容由 `Dim.label` 编码提供，位置既可以来自 x、y 编码，也可以由 Getter 或 `TextMark.of` 直接指定。

## 基本使用

- 数据驱动文本：编码 x、y 和 `Dim.label`
- 固定文本：使用 `TextMark.of`
- 用 `align` 和 `offset` 调整文本相对于锚点的位置，用 `style` 设置字体和装饰

## 字段说明

以下仅列出 `TextMark` 特有字段。通用字段以及直接定位字段见 [Mark 公共字段](common.md)。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `style` | `LabelStyle Function(D, int)?` | 为每条文本返回字体、旋转、装饰和行数等样式 |
| `maxWidth` | `double?` | 默认最大文本宽度；数据的 width 或 maxWidth 编码可覆盖它 |
| `maxHeight` | `double?` | 默认最大文本高度；数据的 height 或 maxHeight 编码可覆盖它 |
| `align` | `Alignment Function(D, int)?` | 文本相对锚点的对齐方式，默认 `Alignment.topLeft` |
| `offset` | `Offset Function(D, int)?` | 文本锚点的像素偏移，默认 `Offset.zero` |

## 示例：固定文本

```dart
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    TextMark.of(
      text: '目标值',
      x: const Num.percent(0.75),
      y: const Num.percent(0.2),
      align: Alignment.center,
    ),
  ],
);
```

## 示例：数据驱动标签

```dart
final labels = TextMark<Map<String, Object>>(
  encoders: [
    xField<Map<String, Object>>('month'),
    yField<Map<String, Object>>('value'),
    Encoder.of(
      dim: Dim.label,
      accessor: (row, _) => '${row['value']}',
    ),
  ],
  dataProvider: ConstDataProvider([
    {'month': 'Jan', 'value': 18},
    {'month': 'Feb', 'value': 24},
  ]),
  align: (_, _) => Alignment.bottomCenter,
  offset: (_, _) => const Offset(0, -8),
);
```
