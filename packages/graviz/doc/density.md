# DensityMark

## 作用

`DensityMark` 使用核密度估计（KDE）把原始样本转换为密度轮廓，并绘制为填充区域。它可以生成概率密度图，也可以按分类和系列生成小提琴图。

该 Mark 的数据类型固定为 `Map<String, Object?>`。`kdeTransform` 先生成密度字段，随后 `encoders` 应读取变换结果中的 x、y 和可选系列字段。

## 基本使用

1. 在 `kdeTransform.fields` 中指定要估计的数值字段
2. 用 `asFields` 命名输出字段
3. x、y 编码读取这些输出字段
4. 如需分组密度，设置 `groupBy` 并为系列编码保留分组字段

## 字段说明

以下仅列出 `DensityMark` 特有字段。通用字段见 [Mark 公共字段](common.md)。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `kdeTransform` | `KdeTransform`，必填 | 核函数、输入字段、带宽、分组、输出字段和采样步数等 KDE 配置 |

## KdeRegressionTransform 字段

`kdeTransform` 常用实现 `KdeRegressionTransform` 的字段如下：

| 字段 | 含义 |
| --- | --- |
| `fields` | 一个字段时估计一维概率密度，两个字段时执行核回归 |
| `method` | 核函数，默认 `KernelFuns.gaussian` |
| `bandwidth` | 核带宽；为空时自动估计 |
| `groupBy` | 分组字段，每组独立计算 KDE |
| `asFields` | 输出字段名，默认 `['x', 'y']` |
| `extent` | 采样范围；为空时使用输入值范围 |
| `steps` | 采样点数，默认 `100` |

## 示例：概率密度图

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    DensityMark(
      encoders: [
        xField<Map<String, Object?>>('value'),
        yField<Map<String, Object?>>('density'),
      ],
      dataProvider: ConstDataProvider([
        {'value': 12.0},
        {'value': 13.5},
        {'value': 15.0},
        {'value': 15.5},
        {'value': 18.0},
      ]),
      kdeTransform: const KdeRegressionTransform(
        fields: ['value'],
        asFields: ['value', 'density'],
        steps: 32,
      ),
    ),
  ],
);
```
