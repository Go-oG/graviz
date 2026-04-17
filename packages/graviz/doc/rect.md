# RectMark

## 作用

`RectMark<D>` 是低层矩形 Mark，可以通过 x、x1、y、y1 直接指定像素或百分比边界，也可以从位置编码中的两个值推导边界。它适合自定义背景块、固定布局元素以及分箱后已经具有完整范围的数据。

如果矩形尺寸来自分类 Band，并希望相邻单元铺满网格，应优先使用 `CellMark`；常规柱状图应使用 `IntervalMark`。

## 基本使用

- 固定矩形：使用 `RectMark.of`
- 数据驱动矩形：传入 `dataProvider`，并让 x、y 编码各返回两个边界值
- 混合模式：用 `xGetter` 等直接提供部分边界，其余边界从编码读取

## 字段说明

以下仅列出 `RectMark` 特有字段。通用字段以及直接定位字段见 [Mark 公共字段](common.md)。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `x1Getter` | `Num Function(D, int)?` | 直接获取矩形第二条 x 边界 |
| `y1Getter` | `Num Function(D, int)?` | 直接获取矩形第二条 y 边界 |

## 示例：固定百分比矩形

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    RectMark.of(
      x: const Num.percent(0.1),
      x1: const Num.percent(0.4),
      y: const Num.percent(0.2),
      y1: const Num.percent(0.6),
    ),
  ],
);
```

## 示例：数据驱动矩形

```dart
final ranges = RectMark<Map<String, Object>>(
  encoders: [
    Encoder.of(dim: Dim.x, accessor: (row, _) => row['x']),
    Encoder.of(dim: Dim.y, accessor: (row, _) => row['y']),
  ],
  dataProvider: ConstDataProvider([
    {
      'x': [10, 30],
      'y': [20, 50],
    },
  ]),
);
```
