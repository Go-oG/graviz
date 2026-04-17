# BoxMark

## 作用

`BoxMark<D>` 用于绘制箱线图和 K 线图。统计值应当以列表形式放在一个位置通道中，另一个位置通道用于分类或确定图形宽度。

- `BoxType.boxplot` 需要至少 5 个值，依次作为下须端点、第一四分位数、中位数、第三四分位数和上须端点；后续值会作为异常点
- `BoxType.candlestick` 需要至少 4 个值，依次作为第一须线端点、箱体第一边界、箱体第二边界和第二须线端点

## 基本使用

将分类字段编码到 x，将统计值列表编码到 y，再通过 `boxType` 选择箱线图或 K 线图。

## 字段说明

以下仅列出 `BoxMark` 特有字段。通用字段见 [Mark 公共字段](common.md)。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `boxType` | `BoxType`，默认 `candlestick` | 选择 4 值 K 线布局或 5 值箱线布局 |

## 示例：箱线图

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    BoxMark<Map<String, Object>>(
      boxType: BoxType.boxplot,
      encoders: [
        xField<Map<String, Object>>('day'),
        yField<Map<String, Object>>('values'),
      ],
      dataProvider: ConstDataProvider([
        {'day': 'Mon', 'values': [3, 5, 7, 10, 12]},
        {'day': 'Tue', 'values': [2, 4, 8, 11, 15]},
        {'day': 'Wed', 'values': [4, 6, 9, 13, 16]},
      ]),
    ),
  ],
);
```
