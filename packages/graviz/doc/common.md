# Mark 公共字段

本文集中说明多个 Mark 共用的字段。各 Mark 文档中的“字段说明”只列出该类型特有的字段。

不同 Mark 可能会覆盖字段默认值，或在特定命名构造函数中预设部分字段。实际可用参数及默认值以对应构造函数为准。

## 基础字段

| 字段 | 类型与常用默认值 | 含义 |
| --- | --- | --- |
| `encoders` | `List<Encoder<D>>`，通常必填 | 数据到位置、系列、样式、透明度、尺寸等视觉通道的映射 |
| `dataProvider` | `DataProvider<D>`，通常必填 | Mark 使用的数据源；部分 Mark 可通过命名构造函数自动创建 |
| `transforms` | `List<MarkTransform>?` | 绘制前执行的堆叠、归一化、筛选、聚合等 Mark 变换 |
| `animation` | `AnimationSpec?` | 进入、更新和退出动画；部分 Mark 提供专用默认动画 |
| `backgroundColor` | `Color?` | Mark 视图的背景色 |
| `clip` | `bool`，默认 `true` | 是否裁剪超出绘图区的内容 |
| `coordId` | `String?` | 绑定的坐标系 ID |
| `id` | `String?` | Mark ID；为空时自动生成 |
| `label` | `DataLabel?` | 数据标签配置 |
| `tooltip` | `Tooltip?` | 提示信息配置 |
| `expectedStyleType` | `StyleType` | 默认期望的样式类型；具体默认值取决于 Mark |
| `seriesSpecDims` | `List<Dim>`，默认空 | 未显式编码 `Dim.series` 时，用于推断系列键的维度 |
| `stateResolver` | `StateResolver` | 根据普通、高亮、选中等交互状态解析样式 |

## Shape 与描边字段

以下字段由支持对应能力的 Mark 提供。

| 字段 | 类型与常用默认值 | 含义 |
| --- | --- | --- |
| `dash` | `List<double>`，默认空 | Shape 边线的虚线节奏，例如 `[4, 2]` |
| `lineStyle` | `LineStyle`，默认 `NormalLineStyle` | Shape 边线的连接、阶梯或曲线样式 |
| `shapeBuilder` | `ShapeBuilder?` | 覆盖默认 Shape 构建过程 |

## 路径 Mark 公共字段

以下字段由 `PathMark`、`LineMark` 和 `AreaMark` 共用。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `disDiff` | `double`，默认 `2` | 路径配置中的距离差参数，保留给路径绘制策略使用 |
| `shaderRectMode` | `ShaderRectMode`，默认 `plot` | 渐变着色区域的计算方式 |
| `connectNull` | `bool`，默认 `false` | 是否跨过空值继续连接 |
| `closed` | `bool?` | 是否强制闭合路径；为空时完整极坐标会自动闭合 |

## 直接定位字段

以下字段由支持直接定位的 Mark 共用，包括 `RectMark`、`ShapeMark`、`TextMark`、`LineXMark` 和 `LineYMark`。

| 字段 | 类型 | 含义 |
| --- | --- | --- |
| `xGetter` | `Num Function(D, int)?` | 直接获取 x 坐标，优先级高于 x 位置编码 |
| `yGetter` | `Num Function(D, int)?` | 直接获取 y 坐标，优先级高于 y 位置编码 |

## 范围 Mark 公共字段

以下字段由 `RangeMark`、`RangeXMark` 和 `RangeYMark` 共用。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `cornerRadius` | `double`，默认 `0` | 区域四角的圆角半径 |

## 参考线 Mark 公共字段

以下字段由 `LineXMark` 和 `LineYMark` 共用。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `bandOffset` | `double`，默认 `0` | 参考线在当前 Band 内的相对偏移；具体的零点位置由参考线方向决定 |

## 方向标记公共字段

以下字段由 `LinkMark` 和 `VectorMark` 共用。

| 字段 | 类型与默认值 | 含义 |
| --- | --- | --- |
| `arrow` | `bool` | 是否在终点绘制箭头；默认值取决于 Mark |
| `arrowSize` | `Num`，通常为 `Num.percent(0.4)` | 箭头大小，可使用固定像素或相对线段长度的比例 |
