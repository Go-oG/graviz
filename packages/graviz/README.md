# Graviz

**Graviz** 是一个基于 **Grammar of Graphics（图形语法）** 的 Flutter 图表库，提供声明式、可组合、可扩展的数据可视化能力

受 [AntV G2](https://g2.antv.vision/) 启发，Graviz 将图表拆分为数据源、编码器、比例尺、几何标记、坐标系、交互和动画等独立模块，开发者可以通过 `ChartOption` 组合这些模块完成图表配置。

---

## 特性

- **声明式配置**：通过 `ChartOption` 配置 Mark、Coord、Interaction、Legend、Tooltip 和动画
- **丰富的数据源**：支持常量、CSV、JSON、HTTP 和自定义转换数据源
- **图形语法**：数据编码与图形绘制分离，支持 Scale 和多种数据/标记变换
- **多种几何标记**：折线、面积、柱/条、散点、多边形、路径、文本、箱线/K 线、连接线、向量、密度等
- **多种坐标系**：笛卡尔、极坐标、Theta、雷达、螺旋、平行、日历和自定义坐标系
- **交互体系**：元素高亮/选中、Tooltip、框选、图例筛选/高亮、平移、缩放、鱼眼等
- **事件与动作**：支持生命周期、元素、图例、过滤、坐标指示器等事件监听
- **响应式数据更新**：`DataProvider` 和 `DataBucket` 支持批处理、合并提交和增量更新
- **动画与主题**：提供入场/更新/退场动画，以及 light/dark 主题和常见视觉样式
- **组合布局**：支持图层、弹性布局、矩形/圆形分面和重复矩阵

---

## 安装

```yaml
dependencies:
  graviz:
    git:
      url: https://github.com/Go-oG/graviz.git
      path: packages/graviz
```

---

## 快速开始

```dart
import 'package:flutter/material.dart' hide Align, Tooltip;
import 'package:graviz/graviz.dart';

class SalesChart extends StatefulWidget {
  const SalesChart({super.key});

  @override
  State<SalesChart> createState() => _SalesChartState();
}

class _SalesChartState extends State<SalesChart> {
  // ChartOption 内部挂载着运行时的数据源与渲染状态，必须缓存复用；
  // 在 build() 中新建会让父级每次 setState 都销毁并重建整张图表。
  late final ChartOption option = _buildOption();

  ChartOption _buildOption() {
    final rows = <Map<String, Object?>>[
      {'month': '一月', 'value': 120},
      {'month': '二月', 'value': 200},
      {'month': '三月', 'value': 150},
      {'month': '四月', 'value': 280},
      {'month': '五月', 'value': 180},
      {'month': '六月', 'value': 240},
    ];

    return ChartOption(
      marks: [
        IntervalMark<Map<String, Object?>>(
          encoders: [
            xField('month'),
            yField('value'),
          ],
          dataProvider: DataProvider.of(rows),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 320,
      child: Chart(option),
    );
  }
}
```

`Chart` 需要父级提供有界尺寸。未显式传入 `coord` 时，Graviz 会根据 Mark 的 `expectedCoordType` 自动创建坐标系统；上述示例会创建默认 `Cartesian`。

> `Chart` 通过配置引用判断是否重建。可以把 `ChartOption` 保存在 `State` 或页面字段中，
> 并在图表卸载后重新使用。同一份配置在同一时间对应一张图表。数据变化时可更新
> `DataProvider`（如 `setData`）或 `ChartController`。
>
> 自定义交互可以在 `onInit` 中注册资源，通过 `addDispose` 在卸载时自动释放，并在
> `onDetach` 中取消待执行的回调和清理图表相关状态。显式调用 `dispose()` 会永久销毁交互。

> `graviz.dart` 与 Material 都包含 `Align` 和 `Tooltip` 名称。同时导入时建议使用
> `import 'package:flutter/material.dart' hide Align, Tooltip;`

---

## 图表截图

给 `Chart(option, controller: controller)` 传入一个 `ChartController`，在图表完成首次绘制后获取 PNG 字节。

```dart
final chartPng = await controller.capturePng();
final regionPng = await controller.capturePng(
  region: const Rect.fromLTWH(20, 30, 160, 100),
  pixelRatio: 2,
);
final coordPng = await controller.captureCoordPng('sales');
final plotPng = await controller.captureCoordPng('sales', plotOnly: true);
final linePng = await controller.captureMarkPng('revenue-line');
```

矩形以 `Chart` 左上角为原点，单位为逻辑像素，超出的部分会裁掉。Coord 截图默认包含坐标轴，`plotOnly` 使用当前绘图区。Mark 导出与同一绘图区对齐，保留当前缩放、平移和数据标签。默认背景透明，可以用 `backgroundColor` 指定背景色。ID 使用运行时 Coord 或 Mark 的 ID。关键帧过渡期间可以截整图和区域，单独导出 Mark 需等过渡结束。

## ChartOption

`ChartOption` 是图表配置入口，当前构造函数包含以下配置：

```dart
final option = ChartOption(
  // 必填：至少一个 Mark
  marks: [/* Mark */],

  // 可选：一个或多个坐标系
  coord: [Cartesian()],

  // 可选：组合布局，默认由 coord 创建 SpaceLayer
  composition: null,

  // 可选：标题
  title: const ChartTitle(
    show: true,
    text: '销售趋势',
    subText: '2026 年上半年',
  ),

  // 可选：图例
  legend: const Legend(),

  // 可选：Tooltip，默认为 const Tooltip()
  toolTip: const Tooltip(),

  // 可选：全局或 Mark 动画
  animation: const AnimationSpec(),

  // 可选：手势配置
  gestureConfig: const GestureConfig(),

  // 可选：图表内边距
  padding: const EdgeInsets.all(12),

  // 可选：主题，默认为 ChartTheme.light
  theme: ChartTheme.light,

  // 可选：交互；未指定时默认使用 ElementHighlight()
  interactions: [ElementHighlight(), TooltipInteraction()],

  // 可选：额外 ShapeBuilder
  shapeBuilders: const [],

  // 可选：高级渲染配置
  advanceConfig: const AdvanceConfig(),
);
```

常用默认值：

| 配置 | 默认行为 |
|---|---|
| `coord` | 根据每个 Mark 的 `expectedCoordType` 自动创建 |
| `interactions` | `[ElementHighlight()]` |
| `toolTip` | `const Tooltip()` |
| `theme` | `ChartTheme.light` |
| `composition` | 按 `coord` 创建默认 `SpaceLayer` |
| `padding` | `EdgeInsets.zero` |

`Chart` 支持传入外部 `ChartController`：

```dart
final controller = ChartController();

Chart(
  option,
  controller: controller,
);

// 外部创建的 controller 由调用方负责释放
controller.dispose();
```

不传入 `controller` 时，`Chart` 会自行创建和释放内部控制器

---

## 数据源

`DataProvider<D>` 是数据源基类，数据源本身也是可监听的数据容器

### 常量数据

```dart
final rows = <Map<String, Object?>>[
  {'category': 'A', 'value': 28},
  {'category': 'B', 'value': 42},
];

final provider = DataProvider.of(rows);

// 等价写法
final provider2 = ConstDataProvider<Map<String, Object?>>(rows);
```

如果数据需要稳定 ID 来减少动画错配，可以传入 `idGetter`：

```dart
final provider = DataProvider.of(
  rows,
  idGetter: (row) => row['id']! as String,
);
```

### CSV、JSON 和 HTTP

```dart
final csvProvider = csvData(csvText);

final jsonProvider = jsonData(jsonText);

final httpProvider = HttpDataProvider(
  url: 'https://example.com/data.csv',
  header: const {'Authorization': 'Bearer token'},
  useJson: false,
  delimiter: ',',
);
```

对应的快捷函数：

```dart
final csvProvider = csvData(csvText);
final jsonProvider = jsonData(jsonText);
final urlProvider = urlData('https://example.com/data.csv');
```

### 转换数据源

`DataProvider` 的 `transform` 接收 `DataTransform<D>`：

```dart
final provider = ConstDataProvider<Map<String, Object?>>(
  rows,
  transform: [
    FilterTransform((row) => (row['value'] as num) > 0),
    SortTransform((a, b) => (a['value'] as num).compareTo(b['value'] as num)),
  ],
);
```

还可以通过 `TransformDataProvider` 将上游数据源转换成其他数据类型：

```dart
final provider = TransformDataProvider<Map<String, Object?>, double>(
  source: source,
  converter: (rows) => rows.map((row) => row['value']! as double).toList(),
);
```

### 动态更新

```dart
final provider = DataProvider.of(initialRows, idGetter: (row) => row['id']! as String);

// 全量替换
provider.setData(nextRows);

// 单条更新或删除
provider.setAt(0, nextRow);
provider.removeAt(0);
provider.clear();
```

---

## Encoder 与 Dim

Encoder 负责从原始数据中提取编码值

### 常用字段编码器

```dart
IntervalMark<Map<String, Object?>>(
  encoders: [
    xField('month'),
    yField('value'),
    styleField('category'),
  ],
  dataProvider: provider,
);
```

当前常用辅助函数：

| 函数 | 作用 |
|---|---|
| `xField(field)` | 将字段编码到 `Dim.x` |
| `yField(field)` | 将字段编码到 `Dim.y` |
| `xyFields(x, y)` | 同时创建 x/y 位置编码 |
| `styleField(field)` | 编码为填充/描边等视觉样式 |
| `colorField(field)` | 使用颜色插值的 style 编码 |
| `seriesField(field)` | 将字段编码为系列 |
| `fieldEncoder(...)` | 创建任意维度字段编码 |
| `fieldsEncoder(...)` | 将多个字段编码为数组值 |

### 通用 Encoder

对于强类型数据，可以直接使用 `Encoder.of`：

```dart
class Sale {
  final String month;
  final double value;

  const Sale(this.month, this.value);
}

final mark = IntervalMark<Sale>(
  dataProvider: DataProvider.of([Sale('Jan', 120), Sale('Feb', 180)]),
  encoders: [
    Encoder.of(
      dim: Dim.x,
      fieldName: 'month',
      accessor: (sale, index) => sale.month,
    ),
    Encoder.of(
      dim: Dim.y,
      fieldName: 'value',
      accessor: (sale, index) => sale.value,
    ),
  ],
);
```

常量编码使用 `Encoder.valueOf`：

```dart
Encoder.valueOf(
  dim: Dim.style,
  value: const PaintStyle.stroke(
    strokeColor: Colors.blue,
    strokeWidth: 2,
  ),
)
```

### Dim

常用维度包括：

| Dim | 用途 |
|---|---|
| `Dim.x`, `Dim.y` | 横纵位置通道 |
| `Dim.x0`, `Dim.x1`, `Dim.y0`, `Dim.y1` | 区间位置 |
| `Dim.width`, `Dim.height` | 节点尺寸 |
| `Dim.minWidth`, `Dim.maxWidth`, `Dim.minHeight`, `Dim.maxHeight` | 尺寸约束 |
| `Dim.style` | 样式；`Dim.color` 是 `Dim.style` 的别名 |
| `Dim.opacity` | 透明度 |
| `Dim.rotate` | 旋转角度 |
| `Dim.shape` | 图形形状 |
| `Dim.series` | 系列分组 |
| `Dim.group` | 普通分组 |
| `Dim.label` | 标签数据 |
| `Dim.index` | 数据索引 |
| `Dim.animationKey` | 稳定的动画匹配键 |

在极坐标相关场景中：

- `Dim.angle` 是 `Dim.x` 的别名
- `Dim.radius` 是 `Dim.y` 的别名

### ScaleSpec

通过 `ScaleSpec` 控制比例尺：

```dart
xField(
  'category',
  scale: const ScaleSpec(
    innerPadding: 0.2,
    outerPadding: 0.05,
  ),
)

yField(
  'value',
  scale: const ScaleSpec(
    type: ScaleType.log,
    base: 10,
    nice: true,
    splitCount: 5,
  ),
)
```

位置 Scale 中常用配置包括：

- `type`
- `domains`
- `ranges`
- `outerPadding`
- `innerPadding`
- `start0`
- `nice`
- `splitCount`
- `base`
- `timeUnit`
- `colorInterpolator`
- `paletteOffset`
- `sortDomain`
- `reverseDomain`

---

## Mark

Mark 定义数据如何映射为图形，大多数 Mark 通过 `encoders` 和 `dataProvider`
定义；`AggregateMark` 等特殊 Mark 会使用自己的聚合参数

### 常用 Mark

| Mark | 典型用途 | 常用编码 |
|---|---|---|
| `LineMark<D>` | 折线图 | x、y、style/series |
| `AreaMark<D>` | 面积图 | x、y、style/series |
| `IntervalMark<D>` | 柱状图、条形图、饼图 | x、y、style/series |
| `PointMark<D>` | 散点图 | x、y、size、style/series |
| `BoxMark<D>` | 箱线图、K 线图 | x、y、区间字段、style |
| `PolygonMark<D>` | 多边形、热力区域 | x、y、style |
| `CellMark<D>` | 单元格/热力图 | x、y、style |
| `RangeMark<D>` | 区间图 | x/y 区间、style |
| `RangeXMark<D>` | X 方向区间 | x0、x1、y |
| `RangeYMark<D>` | Y 方向区间 | x、y0、y1 |
| `PathMark<D>` | 自定义路径 | x/y、series/style |
| `TextMark<D>` | 文本标注 | x、y、label、style |
| `LinkMark<D>` | 点与点连接 | x/y 起止位置、style |
| `ConnectorMark<D>` | 连接器 | x、y、连接样式 |
| `VectorMark<D>` | 方向/向量 | x、y、rotate、size |
| `DensityMark` | KDE 密度图 | x、y、density |
| `AggregateMark<D>` | 自定义聚合布局 | 由 `AggregateLayout` 决定 |

### 通用 Mark 配置

```dart
LineMark<Map<String, Object?>>(
  encoders: [
    xField('date'),
    yField('price'),
    seriesField('product'),
    styleField('product'),
  ],
  dataProvider: provider,

  // 数据或标记变换
  transforms: [
    const MaybeKeyTransform(),
    const SortXMarkTransform(),
  ],

  // 路径几何类型，不是描边颜色
  lineStyle: const NormalLineStyle(),

  // 虚线：交替表示实线/空白长度
  dash: const [4, 2],

  // 动画
  animation: const AnimationSpec(
    enter: AnimData(
      animation: GrowInYAnimation(),
      duration: Duration(milliseconds: 500),
    ),
  ),

  // 标签
  label: DataLabel.of(dim: Dim.y),

  // 数据点拖出坐标系时是否裁剪
  clip: true,

  // 是否启用 Tile 缓存
  tileCache: true,
);
```

`lineStyle` 用于控制路径生成方式，例如：

- `NormalLineStyle`
- `StepLineStyle.after()`
- `StepLineStyle.before()`
- `StepLineStyle.center()`
- `MonotoneCurve(smooth: 0.25)`

颜色、描边宽度、阴影等视觉属性应通过 `Dim.style` 编码或主题解析

### 数据变换

`DataProvider.transform` 接收 `DataTransform<D>`：

| Transform | 作用 |
|---|---|
| `FilterTransform` | 按条件过滤 |
| `SortTransform` | 排序 |
| `MapTransform` | 行映射 |
| `RenameTransform` | 字段重命名 |
| `PickTransform` | 保留指定字段 |
| `SubSetTransform` | 按包含式索引区间截取 |
| `SliceTransform` | 截取前 N 条 |
| `ReverseTransform` | 反转数据 |
| `AggregateTransform` | 聚合统计 |
| `PercentTransform` | 按维度计算百分比 |
| `ProportionTransform` | 计算行数占比 |
| `FoldTransform` | 宽表转长表 |
| `FillRowTransform` | 补齐缺失行 |
| `ImputeTransform` | 缺失值填充 |
| `HistogramBinTransform` | 数值分箱 |
| `QuantileBinTransform` | 分位数分箱 |
| `HexagonBinTransform` | 六边形分箱 |
| `RectangleBinTransform` | 矩形分箱 |
| `RegressionTransform` | 回归曲线 |
| `SampleTransform` | LTTB/Min/Max/Median 等采样 |

### 标记变换

`Mark.transforms` 接收 `MarkTransform`：

| Transform | 作用 |
|---|---|
| `StackMarkTransform` | 正负值堆叠 |
| `DodgeTransform` | 分组并列，支持跨 Mark 并列 |
| `SortXMarkTransform` | 按指定通道重排或调整 domain |
| `SortYMarkTransform` | Y 方向排序 |
| `SortColorMarkTransform` | 颜色 domain 排序 |
| `GroupXTransform` / `GroupYTransform` / `GroupColorTransform` | 分组 |
| `BinXTransform` / `BinTransform` | 二维或一维分箱 |
| `NormalizeMarkTransform` | 按 max/mean/median/sum/deviation 等归一化 |
| `JitterXTransform` / `JitterYTransform` / `JitterXYTransform` | 抖动 |
| `SymmetryTransform` | 分组对称布局 |
| `DiffYTransform` | 计算差值区间 |
| `FlexTransform` | 弹性带宽 |
| `SampleMarkTransform` | Mark 阶段采样 |
| `StackEnterTransform` | 分组入场动画时序 |
| `SubSetMarkTransform` | 截取行 |
| `FilterMarkTransform` | 过滤行 |
| `MapMarkTransform` | 映射行 |

示例：

```dart
IntervalMark<Map<String, Object?>>(
  encoders: [
    xField('month'),
    yField('value'),
    styleField('category'),
  ],
  dataProvider: provider,
  transforms: [
    const DodgeTransform(),
    const SortXMarkTransform(),
  ],
);
```

---

## Coord

`ChartOption.coord` 接收 `List<Coord>`。没有显式传入时，会按照 Mark 的 `expectedCoordType` 自动创建

### Cartesian

```dart
Cartesian(
  transposed: false,
  containLabel: false,
  syncAxisTicks: false,
  padding: const EdgeInsets.all(16),
  flingBehavior: FlingBehavior.fling,

  // 坐标变换，不是旧版 actions
  transform: const [
    FlipXTransform(),
    // RotateTransform(Angle.degrees(10)),
    // FisheyeTransform(...),
  ],

  axisStyles: const [
    AxisSpec.ofX(title: AxisTitle('月份')),
    AxisSpec.ofY(title: AxisTitle('销量')),
  ],
);
```

常用变换：

- `FlipXTransform`
- `FlipYTransform`
- `FlipBothTransform`
- `RotateTransform`
- `FisheyeTransform`
- `FlipContinuousVisualYTransform`

### Polar、Theta、Radar 和 Helix

```dart
// 极坐标
Polar(
  centerX: const Num.percent(0.5),
  centerY: const Num.percent(0.5),
  innerRadius: Num.zero,
  outerRadius: const Num.percent(0.9),
  startAngle: const Angle.degrees(-90),
  sweepAngle: Angle.full,
  transposed: false,
);

// 饼图/环图常用
Theta(
  innerRadius: const Num.percent(0.6),
  outerRadius: const Num.percent(0.9),
);

// 雷达图
Radar(
  axes: const [
    RadarAxis.field('speed', name: '速度'),
    RadarAxis.field('power', name: '力量'),
    RadarAxis.field('skill', name: '技巧'),
  ],
);

// 螺旋坐标
Helix(
  thickness: 0.1,
  centerBand: true,
  samplesPerTurn: 96,
);
```

### Parallel、Calendar 和 CustomCoord

```dart
Parallel();

Calendar(
  range: Pair(DateTime(2026, 1, 1), DateTime(2026, 12, 31)),
  axis: AxisDir.horizontal,
  sunFirst: true,
  cellSize: const [20, 20],
);

CustomCoord();
```

`CustomCoord` 不执行普通位置缩放，适合配合自定义布局

---

## Interaction

常用内置交互：

| 类 | 触发方式 | 功能 |
|---|---|---|
| `ElementHighlight` | hover | 高亮命中元素 |
| `ElementHighlightByX` | hover | 按 X 分组高亮 |
| `ElementHighlightByColor` | hover | 按颜色/系列高亮 |
| `ElementSelect` | tap | 元素选中，可切换 |
| `ElementSelectByX` | tap | 按 X 分组选中 |
| `ElementSelectByColor` | tap | 按颜色/系列选中 |
| `TooltipInteraction` | hover/tap | 显示 Tooltip，可锁定、共享、显示十字线 |
| `CoordPanInteraction` | drag | 平移坐标视口，支持惯性 |
| `CoordZoomInteraction` | zoom | 缩放坐标视口 |
| `LegendFilter` | hover/click | 图例筛选 |
| `LegendHighlight` | hover/click | 图例联动高亮 |
| `BrushFilterInteraction` | drag | 框选过滤 |
| `BrushHighlightInteraction` | drag | 框选高亮 |
| `BrushAxisHighlightInteraction` | drag | 坐标轴范围高亮 |
| `FisheyeInteraction` | hover | 鱼眼放大 |
| `AxisIndicatorInteraction` | hover/tap/drag | 坐标轴指示器 |

组合示例：

```dart
ChartOption(
  marks: marks,
  interactions: [
    ElementHighlight(),
    ElementSelect(multiSelect: true),
    TooltipInteraction(
      shared: true,
      clickLock: true,
      crosshairs: true,
    ),
    CoordPanInteraction(
      enableXDrag: true,
      enableYDrag: false,
      xFling: true,
    ),
    CoordZoomInteraction(
      enableX: true,
      enableY: false,
    ),
    BrushFilterInteraction(
      brush: Brush(mode: BrushMode.x),
    ),
    LegendFilter(
      mode: LegendFilterMode.multiple,
    ),
  ],
);
```

`BrushFilterInteraction` 和 `BrushHighlightInteraction` 必须传入 `brush`。

---

## Legend

离散图例：

```dart
const Legend(
  type: LegendType.discrete,
  position: Position.top,
  align: Align.start,
  layout: LegendLayout.wrap,
  title: DefaultLegendTitle(text: '产品'),
  valueFun: _legendValueOf,
  valueFormatter: _formatLegendValue,
  itemBuilder: DefaultLegendItemBuilder(
    iconSize: Size(10, 10),
  ),
);
```

`LegendItem` 表示一个系列，`valueFun` 接收 `SeriesKey`：

```dart
final totals = <Object, int>{
  'A': 120,
  'B': 80,
};

Object? _legendValueOf(SeriesKey key) => totals[key.value];

String _formatLegendValue(Object? value) => '$value units';
```

分页图例：

```dart
const Legend(
  layout: LegendLayout.paged,
  pageSize: 4,
);
```

连续图例：

```dart
const Legend(
  type: LegendType.continuous,
  continuous: ContinuousLegendSpec(
    dim: Dim.style,
    size: Size(160, 12),
    sampleCount: 32,
  ),
);
```

固定范围和渐变：

```dart
const Legend(
  type: LegendType.continuous,
  continuous: ContinuousLegendSpec(
    range: LegendRange(
      min: 0,
      max: 100,
      gradient: LinearGradient(
        colors: [Colors.blue, Colors.red],
      ),
    ),
  ),
);
```
---

## Tooltip

全局 Tooltip：

```dart
ChartOption(
  marks: marks,
  toolTip: const Tooltip(
    title: '销售信息',
    confine: true,
    item: FieldTooltipItemSpec(
      titleDim: Dim.x,
      valueDim: Dim.y,
    ),
  ),
  interactions: [
    TooltipInteraction(
      shared: true,
      crosshairs: true,
    ),
  ],
);
```

单 Mark Tooltip 可以在 Mark 上配置：

```dart
IntervalMark<Map<String, Object?>>(
  encoders: encoders,
  dataProvider: provider,
  tooltip: const Tooltip(
    item: FieldTooltipItemSpec(
      titleDim: Dim.x,
      valueDim: Dim.y,
    ),
  ),
);
```
---

## 动画

全局动画：

```dart
ChartOption(
  marks: marks,
  animation: const AnimationSpec(
    enter: AnimData(
      animation: GrowInYAnimation(),
      duration: Duration(milliseconds: 600),
      curve: Curves.easeOut,
    ),
    update: AnimData(
      animation: MorphAnimation(),
      duration: Duration(milliseconds: 300),
    ),
    exit: AnimData(
      animation: FadeOutAnimation(),
      duration: Duration(milliseconds: 300),
    ),
  ),
);
```

关闭动画：

```dart
AnimationSpec.none
```

单 Mark 动画：

```dart
IntervalMark<Map<String, Object?>>(
  encoders: encoders,
  dataProvider: provider,
  animation: const AnimationSpec(
    enter: AnimData(animation: GrowInYAnimation()),
  ),
);
```
---

## 主题与样式

使用内置主题：

```dart
ChartOption(
  marks: marks,
  theme: ChartTheme.light,
);

ChartOption(
  marks: marks,
  theme: ChartTheme.dark,
);
```

基于现有主题覆盖部分配置：

```dart
final theme = ChartTheme.light.copyWith(
  palette: const [
    Color(0xFF3366CC),
    Color(0xFFFF6600),
    Color(0xFF109618),
  ],
  background: const Color(0xFFFFFFFF),
  plotBackground: const Color(0xFFFAFAFA),
  tooltipBackground: const Color(0xFFFFFFFF),
);
```

运行时切换主题需要通过 `ChartController`：

```dart
final controller = ChartController();

Chart(option, controller: controller);

controller.setTheme(ChartTheme.dark);
```
---

## 事件与生命周期

常用事件：

| 事件 | 说明 |
|---|---|
| `LifecycleEvent` | `beforeLayout`、`afterLayout`、`beforeRender`、`afterRender`、`mount`、`dispose` |
| `ElementGestureEvent` | tap、doubleTap、hover、longPress、drag 等元素手势 |
| `ElementEvent` | 程序触发的元素状态变化 |
| `LegendHoverEvent` | 图例项 hover/leave |
| `LegendItemClickEvent` | 图例项点击 |
| `LegendSelectChangedEvent` | 图例选中状态变化 |
| `BrushEvent` | 框选开始、更新、结束、清除 |
| `TooltipEvent` | Tooltip 显示、移动、隐藏、锁定 |
| `SetFilterEvent` | 设置运行时过滤条件 |
| `ToggleFilter` | 切换过滤条件 |
| `ClearFilter` | 清除过滤条件 |
| `DrillDownEvent` / `DrillUpEvent` | 下钻/上卷事件 |
| `AxisEvent` | 坐标轴相关事件 |

通过 `ChartController` 监听：

```dart
late final ChartController controller = ChartController();
EventSubscription? subscription;

final option = ChartOption(
  marks: marks,
  interactions: [
    // ElementGestureEvent 由 ElementListenerInteraction 派发
    ElementListenerInteraction(
      events: [TriggerEvent.tap, TriggerEvent.doubleTap],
    ),
  ],
);

@override
void initState() {
  super.initState();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    subscription = controller.listenerEvent<ElementGestureEvent>((event) {
      final elements = event.elementList;
      final gestureType = event.event.type;

      // 处理元素点击、悬停等事件
      debugPrint('gesture=$gestureType elements=${elements.length}');
    });
  });
}

@override
void dispose() {
  subscription?.dispose();
  controller.dispose();
  super.dispose();
}
```
---

## 组合布局

`ChartOption.composition` 支持图层、弹性布局和分面：

```dart
final option = ChartOption(
  marks: marks,
  coord: [Cartesian(id: 'grid')],
  composition: Composition.spaceLayer(
    children: [
      LayerItem(
        child: CoordComposition('grid'),
        width: const SizeParams.match(),
        height: const SizeParams.match(),
      ),
    ],
  ),
);
```

内置组合：

- `SpaceLayer`
- `SpaceFlex`
- `FacetRect`
- `FacetCircle`
- `RepeatMatrix`

也可以使用静态工厂：

```dart
Composition.spaceLayer(children: children);
Composition.spaceFlex(children: children);
Composition.facetRect(coord: const ['grid'], fieldX: const CompositionField('category'));
Composition.facetCircle(field: const CompositionField('category'), coord: const ['polar']);
Composition.repeatMatrix(xFields: xFields, yFields: yFields, marks: marks);
```

---

## 相关链接

- [AntV G2](https://g2.antv.vision/)
- [项目仓库](https://github.com/Go-oG/graviz)

---

## License

[BSD-3-Clause](LICENSE)
