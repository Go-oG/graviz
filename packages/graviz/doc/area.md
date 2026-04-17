# AreaMark

## 作用

`AreaMark<D>` 把同一系列中的数据点连接成面积。它常用于展示随时间变化的数量、多个系列的堆叠面积，以及带上下边界的区间面积。

通常至少需要 `Dim.x` 和 `Dim.y` 编码。添加 `Dim.series` 或能够形成系列的样式编码后，每个系列会生成独立面积。

## 基本使用

为数据提供 x、y 编码并创建 `AreaMark`。当 y 编码返回两个值时，可以表达上下边界；配合 `StackMarkTransform` 可以生成堆叠面积。

## 字段说明

以下仅列出 `AreaMark` 特有字段。通用字段以及路径 Mark 公共字段见 [Mark 公共字段](common.md)。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `baseline` | `AreaBaseline`，默认 `zero` | 面积下边界的基线策略；`zero` 使用比例尺中的数值 0，`normalizedZero` 直接使用归一化坐标 0 |

## 示例：基础面积图

```dart
import 'package:graviz/graviz.dart';

final data = ConstDataProvider<Map<String, Object>>([
  {'month': 'Jan', 'value': 12},
  {'month': 'Feb', 'value': 18},
  {'month': 'Mar', 'value': 15},
]);

final option = ChartOption(
  marks: [
    AreaMark<Map<String, Object>>(
      encoders: [
        ...xyFields<Map<String, Object>>('month', 'value'),
        Encoder.valueOf(dim: Dim.opacity, value: 0.35),
      ],
      dataProvider: data,
    ),
  ],
);
```

## 示例：百分比堆叠面积图

```dart
final data = <Map<String, Object>>[
  {'year': 2024, 'category': 'A', 'value': 12},
  {'year': 2024, 'category': 'B', 'value': 8},
  {'year': 2025, 'category': 'A', 'value': 15},
  {'year': 2025, 'category': 'B', 'value': 10},
];

final stackedArea = AreaMark<Map<String, Object>>(
  encoders: [
    xField<Map<String, Object>>('year'),
    yField<Map<String, Object>>('value'),
    seriesField<Map<String, Object>>('category'),
  ],
  dataProvider: ConstDataProvider(data),
  transforms: [
    StackMarkTransform(),
    NormalizeMarkTransform(),
  ],
);
```
