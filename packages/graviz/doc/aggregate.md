# AggregateMark

## 作用

`AggregateMark<D>` 是面向自定义聚合布局的高级 Mark。它先通过 `AggregateLayout<D>` 把原始数据聚合为若干 `AggregateSets<D>`，再由布局对象为每组数据构建一个 `Shape`。它适合 Delaunay 三角网、Voronoi 单元等“多条输入数据生成一个图形”的场景。

该 Mark 使用自定义坐标系。布局产生的 `AggregateValue.offset` 会直接用于构建图形，通常应当是绘图区中的像素坐标，而不是仍需比例尺映射的业务值。

## 基本使用

1. 用 `datas` 提供原始数据
2. 实现或使用一个 `AggregateLayout<D>` 完成分组和图形构建
3. 用 `idFun` 为每个聚合结果生成稳定 ID
4. 将 `AggregateMark` 放入 `ChartOption.marks`

## 字段说明

以下仅列出 `AggregateMark` 特有字段。通用字段见 [Mark 公共字段](common.md)。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `datas` | `DataProvider<D>`，必填 | 聚合前的原始数据源 |
| `layout` | `AggregateLayout<D>`，必填 | 定义数据如何聚合，以及每个聚合结果如何转换成 `Shape` |
| `idFun` | `String Function(List<D>)`，必填 | 根据聚合组中的原始数据生成稳定 ID，用于数据更新和图形复用 |

## 示例：Delaunay 三角网

`DelaunayLayout` 是库中已有的 `AggregateLayout` 实现。以下坐标按像素解释：

```dart
import 'dart:ui';

import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    AggregateMark<Offset>(
      datas: ConstDataProvider(const [
        Offset(40, 40),
        Offset(180, 60),
        Offset(90, 180),
        Offset(220, 200),
      ]),
      layout: DelaunayLayout<Offset>(
        xFun: (point) => point.dx,
        yFun: (point) => point.dy,
      ),
      idFun: (points) => points
          .map((point) => '${point.dx}:${point.dy}')
          .join('|'),
    ),
  ],
);
```
