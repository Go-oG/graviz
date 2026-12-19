# Graviz

**简体中文** · [English](README.md) · [Graviz](../../README.md) · [公开 API](lib/graviz.dart)

Graviz 是基于图形语法的 Flutter 图表库，设计受 [AntV G2](https://github.com/antvis/G2) 启发。用数据源提供记录，用编码器把字段映射到位置、颜色和大小，再选择柱、线、点等标记。把这些配置组合成 `ChartOption`，交给 `Chart` 渲染。

[快速开始](#快速开始) · [配置](#chartoption) · [数据更新](#动态更新) · [标记](#mark) · [坐标系](#coord) · [交互](#interaction) · [图例](#legend) · [示例目录](../../examples/README.md#示例分类)

<p align="center">
  <a href="../../examples/lib/src/examples/charts/area/area_gradient.dart"><img src="../../examples/assets/previews/charts/area/area_gradient.png" width="31%" alt="渐变面积图" title="渐变面积图 · 查看源码"></a>
  <a href="../../examples/lib/src/examples/charts/pie/donut.dart"><img src="../../examples/assets/previews/charts/pie/donut.png" width="31%" alt="环形图" title="环形图 · 查看源码"></a>
  <a href="../../examples/lib/src/examples/charts/point/point_bubble.dart"><img src="../../examples/assets/previews/charts/point/point_bubble.png" width="31%" alt="气泡图" title="气泡图 · 查看源码"></a>
</p>

## 安装

将下列依赖合并到应用的 `pubspec.yaml`，再运行 `flutter pub get`。SDK 要求和本地开发步骤见[工作区说明](../../README.md#依赖配置)。

```yaml
dependencies:
  graviz: ^0.0.1
  material_ui: ^1.11.0
```

示例通过 `material_ui` 构建页面。只导入 Graviz 时，应用只需直接声明 `graviz`。在仓库中试用时，[示例应用](../../examples/pubspec.yaml)已经声明了这两个依赖。若 `equatable` 版本冲突，请参照[依赖配置](../../README.md#依赖配置)。

## 快速开始

把代码放入 Flutter 应用的 `lib/main.dart` 并运行 `flutter run`。如果使用本仓库，可保存为 `examples/lib/sales.dart`，在 `examples/` 目录运行 `flutter run -t lib/sales.dart`。

```dart
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart' hide Align, Tooltip;

void main() => runApp(const MaterialApp(home: Scaffold(body: SalesChart())));

class SalesChart extends StatefulWidget {
  const SalesChart({super.key});

  @override
  State<SalesChart> createState() => _SalesChartState();
}

class _SalesChartState extends State<SalesChart> {
  final sales = DataProvider.of<Map<String, Object>>(
    [
      {'month': 'Jan', 'units': 120},
      {'month': 'Feb', 'units': 200},
      {'month': 'Mar', 'units': 150},
    ],
    idGetter: (row) => row['month']! as String,
  );

  late final option = ChartOption.single(
    mark: IntervalMark<Map<String, Object>>(
      dataProvider: sales,
      encoders: [xField('month'), yField('units')],
      label: DataLabel.of(dim: Dim.y),
    ),
    title: const ChartTitle(show: true, text: '月销量'),
    interactions: [ElementHighlight(), TooltipInteraction(showOnTap: true)],
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: Chart(option)),
        TextButton(
          onPressed: () => sales.setAt(2, {'month': 'Mar', 'units': 240}),
          child: const Text('更新三月销量'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    sales.dispose();
    super.dispose();
  }
}
```

点按“更新三月销量”，第三根柱子会从 150 变成 240。示例用 `month` 作为稳定 ID，图表可以在数据更新时匹配同一个月。若有多个系列，请使用能唯一标识一行的键，例如月份和产品 ID 的组合。

- 确保 `Chart` 的宽高有界。在 `Column` 中可用 `Expanded` 分配剩余高度，在滚动列表中可用 `SizedBox(height: 320, child: Chart(option))`。
- 将 `ChartOption` 保存在 `State` 中，避免父组件重建时反复替换配置。同一份配置一次只挂载到一张图表。更新数据时保留配置和数据源。
- `Align` 和 `Tooltip` 与 Material 中的名称重叠。可像上例一样隐藏冲突名称，或为导入添加前缀。

后续片段沿用上面的导入。接收 `Mark` 的函数均以新建的标记为例，使用时选择所需的配置组合。

## ChartOption

[构造函数](lib/src/chart.dart)的 `marks` 是必填列表。单个主标记及其叠加层可用 `ChartOption.single(mark: ..., overlays: [...])`。网络图等自己计算像素位置的布局可用 `ChartOption.custom(marks: [...])`。

```dart
ChartOption salesOption(Mark mark) => ChartOption(
  marks: [mark],
  coord: [Cartesian(id: 'sales')],
  title: const ChartTitle(show: true, text: '销量', subText: 'Q1'),
  legend: const Legend(),
  toolTip: const Tooltip(confine: true),
  animation: const AnimationSpec(),
  gestureConfig: const GestureConfig(enableDoubleTap: true),
  padding: const EdgeInsets.all(12),
  theme: ChartTheme.light,
  interactions: [ElementHighlight(), TooltipInteraction(), LegendFilter()],
  advanceConfig: const EngineConfig(maxCacheMarkTiles: 128),
);
```

| 配置 | 默认行为和使用建议 |
| --- | --- |
| `coord` · `composition` | 根据 `expectedCoordType` 补全坐标系，再用 `SpaceLayer` 叠放。日历需要显式日期范围。共享自定义坐标系时给每个标记指定相同的 `coordId` |
| `title` · `legend` | 默认不显示。标题需要 `show: true`。图例可根据样式编码生成系列 |
| `toolTip` · `interactions` | 默认使用 `const Tooltip()` 和 `[TooltipInteraction()]`。显式交互列表会替换默认列表，空列表关闭内置交互 |
| `gestureConfig` | 默认允许滚动和缩放。双击和长按需分别开启 `enableDoubleTap`、`enableLongPress` |
| `padding` · `theme` | 图表外层默认无内边距，主题为 `ChartTheme.light`。绘图区内边距由坐标系控制 |
| `animation` | 作为标记未指定动画时的后备配置。部分标记有自己的默认动画 |
| `shapeBuilders` · `advanceConfig` | 补充图形构造器，用 `EngineConfig` 管理瓦片缓存和绘制统计 |

## 数据源

`DataProvider.of(rows)` 创建 `ConstDataProvider`。这类数据源用列表初始化，仍能接收后续更新。多个标记可共享同一数据源，例如[折线和散点](../../examples/lib/src/examples/charts/line/base.dart)。

### CSV、JSON 和 HTTP

`csvData` 和 `jsonData` 读取字符串。`urlData(url)` 或 `HttpDataProvider.map(url: url)` 自动识别 JSON 和 CSV，输出 `Map<String, Object?>` 行。可通过 `useJson` 指定格式，通过 `delimiter` 指定分隔符，用 `header` 传入请求头。

```dart
import 'dart:convert';
import 'package:graviz/graviz.dart';

final csvSource = csvData('month,units\nJan,120\nFeb,200');
final jsonSource = jsonData('[{"month":"Jan","units":120}]');

HttpDataProvider<int> loadScores(String url) => HttpDataProvider<int>(
  url: url,
  converter: (body) => (jsonDecode(body) as List).cast<int>(),
  transform: [FilterTransform((score) => score >= 60)],
);
```

`loadScores` 期望接口返回整数数组，例如 `[55, 75, 90]`。`converter` 接收完整的解码正文，同步或异步返回列表。空正文产生空列表。转换后的 `transform` 会保留 75 和 90。

### 过滤、排序和派生数据

数据源的 `transform` 按声明顺序处理输入。用 `TransformDataProvider<S, D>` 可以订阅上游并转换行类型。下面先筛掉负价并升序排列，再把整型和浮点价格统一为 `double`。

```dart
final source = ConstDataProvider<Map<String, Object?>>(
  [
    {'price': 12},
    {'price': -1},
    {'price': 8.5},
  ],
  transform: [
    FilterTransform((row) => (row['price'] as num) > 0),
    SortTransform((a, b) => (a['price'] as num).compareTo(b['price'] as num)),
  ],
);

final prices = TransformDataProvider<Map<String, Object?>, double>(
  source: source,
  converter: (rows) => [
    for (final row in rows) (row['price'] as num).toDouble(),
  ],
);
```

图表自动初始化数据源。独立使用时，在异步函数中执行 `await prices.init()`，此时 `prices.value` 为 `[8.5, 12.0]`。

### 动态更新

在数据源初始化完成后调用 `setData(nextRows)` 整体替换，或用 `add`、`setAt`、`removeAt` 和 `clear` 修改记录。下面的函数接收快速开始中的 `sales`，将第三个月的修正和第四个月的新增合并提交。

```dart
void appendApril(DataProvider<Map<String, Object>> sales) {
  sales.batch(() {
    sales.setAt(2, {'month': 'Mar', 'units': 240});
    sales.add({'month': 'Apr', 'units': 180});
  });
}
```

`DataProvider` 继承 [DataBucket](lib/src/helper/data_bucket.dart)。`events` 提供单次变更，`commits` 提供合并后的提交。`mergeDuration` 默认为零，通常在下一个微任务提交。直接修改原始列表无法通知图表。`setData` 接收替换后的行，需要时先自行转换数据。

## Encoder 与 Dim

Map 行可用 [字段编码器](lib/src/defaults/encoder.dart)。例如 `encoders: [...xyFields('month', 'units'), styleField('product')]` 同时映射横轴、纵轴和系列样式。`xyFields`、`sizeValue` 等返回列表，放入 `encoders` 时需要展开。

| 编码方式 | 用途 |
| --- | --- |
| `xField` · `yField` · `xyFields` | 位置。区间端点可用 `Dim.x0`、`Dim.x1`、`Dim.y0`、`Dim.y1` |
| `styleField` · `colorField` | 样式与颜色插值。`Dim.color` 是 `Dim.style` 的别名 |
| `seriesField` · `Dim.group` | 区分折线等连续系列，或指定普通分组 |
| `fieldEncoder` · `fieldsEncoder` | 为任意通道读取单字段或多字段数组 |
| `Dim.width` · `Dim.height` | 尺寸。上下限用 `minWidth`、`maxWidth`、`minHeight`、`maxHeight` 对应的维度 |
| `Dim.shape` · `Dim.opacity` · `Dim.rotate` | 形状、透明度和旋转 |
| `Dim.label` · `Dim.index` · `Dim.animationKey` | 标签值、行索引、动画匹配键 |

强类型对象用 `Encoder.of`，回调接收对象和行号。也可以使用 `xOf`、`yOf` 等简写。

```dart
class Sale {
  final String month;
  final double value;

  const Sale(this.month, this.value);
}

final typedBars = IntervalMark<Sale>(
  dataProvider: DataProvider.of(const [Sale('Jan', 120), Sale('Feb', 180)]),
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

常量编码器给所有记录相同的值。下面的 `blue` 可用于 `LineMark<Sale>` 的 `encoders`，`stepped` 可传给 `lineStyle`。

```dart
const stepped = StepLineStyle.after();
const fixedStyle = PaintStyle.stroke(
  strokeColor: Color(0xff2468d6),
  strokeWidth: 2,
);
final blue = Encoder<Sale>.valueOf(dim: Dim.style, value: fixedStyle);
```

### ScaleSpec

比例尺把输入域映射到输出范围。下面设置分类带间距，并用对数轴比较正数。对数域不能跨越零，因此关闭 `start0`。

```dart
final logPoints = PointMark<Map<String, Object>>(
  dataProvider: ConstDataProvider([
    {'category': 'A', 'value': 10},
    {'category': 'B', 'value': 1000},
  ]),
  encoders: [
    xField('category', scale: const ScaleSpec(innerPadding: 0.2, outerPadding: 0.05)),
    yField('value', scale: const ScaleSpec(
      type: ScaleType.log,
      start0: false,
      base: 10,
      splitCount: 5,
    )),
  ],
);
```

- 用 `type`、`domains`、`ranges` 指定类型、输入域和输出范围。`independent: true` 可让位置编码器使用独立的比例尺，参见[双轴图](../../examples/lib/src/examples/charts/dual/dual_axis_multi_line_bar.dart)。
- `innerPadding` 设置带间距，`outerPadding` 设置两端留白。用 `sortDomain` 开启排序后，`reverseDomain` 可反转顺序。
- `nice` 调整连续轴端点，`splitCount` 是期望分段数。`tickMethod`、`interval`、`minInterval`、`maxInterval`、`timeUnit` 和 `base` 可进一步控制刻度或映射。
- `colorInterpolator`、`paletteOffset` 和 `stops` 用于插值和分段。需要单独映射或反查数据时，参见 [graviz_scale](../graviz_scale/README_zh.md)。

## Mark

多数标记接收 `dataProvider` 和 `encoders`。可在一个坐标系中组合多个标记，或通过 `coordId` 分配到不同视图。

| 标记 | 适用场景与示例 |
| --- | --- |
| `IntervalMark` | [柱、条、扇区](../../examples/lib/src/examples/charts/bar/bar_basic_grouped.dart) |
| `LineMark` · `AreaMark` | [趋势、堆叠面积](../../examples/lib/src/examples/charts/area/area_gradient.dart) |
| `PointMark` | [散点与气泡](../../examples/lib/src/examples/charts/point/point_bubble.dart) |
| `BoxMark` | [箱线图、K 线图](../../examples/lib/src/examples/charts/box/boxplot_outlier.dart) |
| `CellMark` · `PolygonMark` · `DensityMark` | [单元格、多边形、密度](../../examples/lib/src/examples/charts/heatmap/heatmap_density.dart) |
| `RangeMark` · `RangeXMark` · `RangeYMark` | 区间与参考带 |
| `LineXMark` · `LineYMark` | [参考线](../../examples/lib/src/examples/annotations/line/histogram_mean_line.dart) |
| `RectMark` · `PathMark` · `ShapeMark` | [矩形、路径或自定义图形](../../examples/lib/src/examples/charts/venn/venn.dart) |
| `TextMark` · `LinkMark` · `ConnectorMark` · `VectorMark` | [标注、连接与方向](../../examples/lib/src/examples/annotations/connector/revenue_flow_water_fall.dart) |
| `AggregateMark` | 通过 `AggregateLayout` 定义聚合几何 |

下面的数据源应包含 `date`、`price` 和 `product`。`seriesField` 将不同产品拆成独立折线，`styleField` 决定各自的样式。

```dart
LineMark<Map<String, Object?>> priceLine(DataProvider<Map<String, Object?>> provider) =>
    LineMark<Map<String, Object?>>(
      id: 'price',
      dataProvider: provider,
      encoders: [
        xField('date'),
        yField('price'),
        seriesField('product'),
        styleField('product'),
      ],
      transforms: const [MaybeKeyTransform(), SortXMarkTransform(by: Dim.x)],
      lineStyle: const MonotoneXCurve(smooth: 0.25),
      dash: const [4, 2],
      label: DataLabel.of(dim: Dim.y),
      clip: true,
      tileCache: true,
    );
```

`lineStyle` 控制连线路径。可选 `NormalLineStyle`、`StepLineStyle.before()`、`StepLineStyle.center()`、`StepLineStyle.after()` 或 `MonotoneXCurve`。`dash` 交替指定实线和间隔长度，颜色、描边宽度等由样式编码或主题决定。

### 数据变换

如果要在读取时改变原始记录，把 `DataTransform<D>` 放在 `DataProvider.transform` 中。多个共享数据源的标记使用同一份结果。

| 变换 | 用途 |
| --- | --- |
| `FilterTransform` · `SortTransform` · `ReverseTransform` | 筛选、排序和反转 |
| `MapTransform` · `PickTransform` · `RenameTransform` | 改写行、保留或重命名字段 |
| `SubSetTransform` · `SliceTransform` | 按索引截取（正的结束索引包含在内）或取前 N 行 |
| `AggregateTransform` · `PercentTransform` · `ProportionTransform` | 聚合、按值计算百分比或按行数计算占比 |
| `FoldTransform` · `FillRowTransform` · `ImputeTransform` | 宽表转长表、补行和填充缺失值 |
| `HistogramBinTransform` · `QuantileBinTransform` | 按数值区间或分位数分箱 |
| `HexagonBinTransform` · `RectangleBinTransform` | 六边形或矩形分箱 |
| `RegressionTransform` · `SampleTransform` | 拟合回归曲线或采样 |

### 标记变换

如果只想调整一个图层的表现，把 `MarkTransform` 放在该标记的 `transforms` 中。例如，同一份数据加 `DodgeTransform()` 得到[分组柱状图](../../examples/lib/src/examples/charts/bar/bar_basic_grouped.dart)，换成 `StackMarkTransform()` 得到[堆叠柱状图](../../examples/lib/src/examples/charts/bar/bar_basic_stacked.dart)。

| 变换 | 用途 |
| --- | --- |
| `DodgeTransform` · `StackMarkTransform` | 将分组并排放置，或分别堆叠正负值 |
| `SortXMarkTransform` · `SortYMarkTransform` · `SortColorMarkTransform` | 按通道排序或调整取值顺序 |
| `GroupXTransform` · `GroupYTransform` · `GroupColorTransform` | 按指定通道分组 |
| `BinXTransform` · `BinTransform` | 一维或二维分箱 |
| `NormalizeMarkTransform` · `DiffYTransform` | 归一化或计算差值区间 |
| `JitterXTransform` · `JitterYTransform` · `JitterXYTransform` | 对重叠的点做位置扰动 |
| `SymmetryTransform` · `FlexTransform` | 对称布局或弹性带宽 |
| `SampleMarkTransform` · `SubSetMarkTransform` · `FilterMarkTransform` · `MapMarkTransform` | 在标记阶段采样、截取、过滤或映射 |
| `StackEnterTransform` | 按组安排入场动画 |

## Coord

`IntervalMark`、`PointMark` 和 `LineMark` 等常用标记默认使用 `Cartesian`。将下例的 `axes` 放入 `ChartOption(coord: [axes], marks: ...)`。`FlipXTransform` 会反转横轴。需要水平条形图时使用 `transposed: true`。

```dart
final axes = Cartesian(
  id: 'sales',
  padding: const EdgeInsets.all(16),
  transform: const [FlipXTransform()],
  axisStyles: const [
    AxisSpec.ofX(title: AxisTitle('月份')),
    AxisSpec.ofY(title: AxisTitle('销量')),
  ],
);
```

`Cartesian.noAxes` 可隐藏坐标轴，`containLabel` 控制标签布局，`syncAxisTicks` 可对齐连续轴的刻度位置。`transform` 还可使用 `FlipYTransform`、`FlipBothTransform`、`RotateTransform` 和 `FisheyeTransform`。

```dart
final polar = Polar(
  innerRadius: Num.zero,
  outerRadius: const Num.percent(0.9),
  startAngle: const Angle.degrees(-90),
  sweepAngle: Angle.full,
);
final donut = Theta(innerRadius: const Num.percent(0.6));
final radar = Radar(
  axes: const [
    RadarAxis.field('speed', name: '速度'),
    RadarAxis.field('power', name: '力量'),
    RadarAxis.field('skill', name: '技巧'),
  ],
);
final spiral = Helix(thickness: 0.1, centerBand: true, samplesPerTurn: 96);
final calendar = Calendar(
  range: Pair(DateTime(2026, 1, 1), DateTime(2026, 12, 31)),
  axis: AxisDir.horizontal,
  sunFirst: true,
  cellSize: const [20, 20],
);
```

- `Polar` 将角度和半径分别映射到 `Dim.angle` 和 `Dim.r`，它们是 `Dim.x`、`Dim.y` 的别名。饼图和环形图可用 [Theta](../../examples/lib/src/examples/charts/pie/donut.dart)。
- [Radar](../../examples/lib/src/examples/charts/radar/radar.dart) 和 [Parallel](../../examples/lib/src/examples/charts/parallel/vertical.dart) 适合多维比较。`Helix` 沿螺旋排列，`Calendar` 需要明确的日期范围。
- `CustomCoord` 适用于布局自行确定位置的场景。自己传入的 `coordId` 必须匹配已声明的坐标系 ID。多个地图图层共享视口的示例见 [graviz_geo](../graviz_geo/README_zh.md)。

## Interaction

将需要的交互放入 `ChartOption.interactions`。如果希望保留提示框，列表中也要有 `TooltipInteraction()`。

| 交互 | 用途与示例 |
| --- | --- |
| `ElementHighlight` · `ElementSelect` | [悬停高亮，点按选择。按横轴或颜色联动用 `ElementHighlightByX`、`ElementSelectByX`、`ElementHighlightByColor`、`ElementSelectByColor`](../../examples/lib/src/examples/interaction/element/select.dart) |
| `TooltipInteraction` · `AxisIndicatorInteraction` | [显示提示框和轴指示器](../../examples/lib/src/examples/components/tooltip/tooltip_crosshairs.dart) |
| `CoordPanInteraction` · `CoordZoomInteraction` · `ViewportAutoFitInteraction` | [平移、缩放和适配可见数据](../../examples/lib/src/examples/components/axis/axis_zoom.dart) |
| `ElementHoverScale` · `FisheyeInteraction` | [放大元素或指针周边区域](../../examples/lib/src/examples/interaction/other/fisheye.dart) |
| `PointDragEditInteraction` | [拖动数据点并提交编辑](../../examples/lib/src/examples/interaction/data/line_element_point_move.dart) |
| `LegendFilter` · `LegendHighlight` | [通过图例筛选或高亮系列](../../examples/lib/src/examples/interaction/component/legend.dart) |
| `BrushInteraction` · `BrushFilterInteraction` · `BrushHighlightInteraction` · `BrushAxisHighlightInteraction` | [读取选区、筛选、高亮或联动轴范围](../../examples/lib/src/examples/interaction/brush/brush.dart) |

### Tooltip

注意参数名的大小写。图表级别使用 `toolTip`，单个标记使用 `tooltip`。`Tooltip` 定义内容与显示方式，`TooltipInteraction` 决定如何触发和定位。

```dart
ChartOption withTooltip(Mark line) => ChartOption(
  marks: [line],
  toolTip: const Tooltip(
    confine: true,
    item: FieldTooltipItemSpec(titleDim: Dim.x, valueDim: Dim.y),
  ),
  interactions: [
    TooltipInteraction(
      marks: [line],
      shared: true,
      showOnTap: true,
      crosshair: Crosshair.x,
      initialTarget: TooltipTarget.index(0, mark: line),
      activeMarker: true,
      markerRadius: 4,
      onChange: (event) => debugPrint('${event.items.length}'),
      onHide: (event) => debugPrint(event.tooltipId),
    ),
  ],
);

bool showMarch(ChartController controller) => controller.showTooltip(
  TooltipTarget.where((datum) => datum.rowDimData(Dim.x) == 'Mar'),
);
```

- `shared: true` 默认按 X 值聚合条目。用 `groupKey` 自定义分组，`marks` 和 `markFilter` 限制候选图层，`markerStyleBuilder` 设置每一项的圆点样式。`anchor` 只改变菜单位置。
- `TooltipTarget.index` 使用从零开始的原始行号，`where` 取首个匹配行，`TooltipTarget.position(const Offset(120, 80))` 使用画布局部逻辑像素。初始目标会等待异步数据。把同一个控制器传给 `Chart` 和 `showMarch`，未命中时返回 `false`。
- `showOnTap` 允许点击后继续跟随悬停。`clickLock` 可以锁定显示。`controller.hideTooltip()` 同时取消锁定并关闭指示线。参见[自动定位示例](../../examples/lib/src/examples/interaction/event/auto_tooltip.dart)。

### 缩放与自适应范围

将 `navigation` 作为交互列表。图表就绪后，按钮可以调用 `zoom.zoomTo(10)` 或 `zoom.resetZoom()`。

```dart
final zoom = CoordZoomInteraction(
  maxZoom: 100,
  onZoomChange: (change) => debugPrint('${change.factor}×  ${change.interval}'),
);

final navigation = [
  zoom,
  CoordPanInteraction(),
  ViewportAutoFitInteraction(source: AxisDim.x, target: AxisDim.y, padding: 0.08),
];
```

`onZoomChange` 在绘制后返回坐标系、视觉轴、实际倍率和刻度间隔。时间间隔为 `Duration`，数值间隔为 `num`，刻度不足时为 `null`。

`ViewportAutoFitInteraction` 根据笛卡尔坐标系中可见的 X 范围重算 Y 轴。共享轴合并可见值，独立轴分别计算。滑块、缩放和平移共用视口。可用 `coord`、`marks` 限定图层，用 `minPadding` 按数据单位设定最小留白。`filterOutside: true` 使折线和面积止于选区内的数据点。`useViewport: true` 通过缩放视口保留固定比例尺的刻度。恢复全图或禁用交互会还原原始范围。

### 刷选和跨视图联动

```dart
BrushHighlightInteraction linkedBrush(Mark mark) => BrushHighlightInteraction(
  brush: const Brush(strategy: BrushHitStrategy.center),
  linkCoords: true,
  keyOf: (datum) => datum.rowData.index,
  onBrushEnd: (selection) {
    final rows = selection.datums.map((d) => d.origin);
    final range = selection.rangeOf(mark, AxisDim.y);
    debugPrint('$rows  $range');
  },
  onBrushRemove: () => debugPrint('已清空'),
);
```

将 `linkedBrush(mark)` 加到交互列表。`onBrushStart`、`onBrushUpdate`、`onBrushEnd` 接收含 `elements`、`datums`、`domainX` 和 `domainY` 的 `BrushSelection`。`rangeOf` 按图层反算数据范围。上例用行号关联视图，数据顺序不同的视图应改用稳定的业务 ID。

只取结果用 `BrushInteraction`。`BrushFilterInteraction` 会处理转置和轴方向。可调用 `removeBrush()` 清空选区，或用 `moveToSelection(..., notifyEvent: false)` 静默同步。

### 悬停、筛选与编辑

```dart
final hover = ElementHoverScale(
  groupBy: (datum) => datum.rowDimData(Dim.style),
  transformOrigin: (element) => element.boundary.asRect.bottomCenter,
);
final filter = LegendFilter(mode: LegendFilterMode.relayout);
final fisheye = FisheyeInteraction(forceLayout: true);
```

- 同组元素可一起缩放，扇区默认围绕圆心缩放。自定义布局需根据鱼眼焦点重算尺寸时，可启用 `forceLayout`。
- `LegendFilter` 默认多选，`visibility` 与 `multiple` 等价。`relayout` 会在堆叠和归一化之前筛选，保留完整图例和配色。用 `initialSelection` 按系列显示名称指定初始选择。
- `PointDragEditInteraction(marks: [line], axis: AxisDim.y, autoHandles: true)` 可在悬停时显示拖拽手柄。`initialHandle` 选择初始行，`keepHandles` 让手柄保持可见。`handleSize` 和 `handleStyle` 设置直径和样式，显式 `handles` 图层优先。

## Legend

离散图例的 `valueFun` 通过 `SeriesKey` 读取附加值，`valueFormatter` 负责显示。把 `products` 传给 `ChartOption.legend`。

```dart
final totals = <Object, int>{
  'A': 120,
  'B': 80,
};

Object? _legendValueOf(SeriesKey key) => totals[key.value];

String _formatLegendValue(Object? value) => '$value 件';

const products = Legend(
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

系列较多时，使用 `const Legend(layout: LegendLayout.paged, pageSize: 4, initialPage: 2)`。页码从零开始，超过总页数时会显示最后一页。

下面的连续图例在左侧显示色带。拖动上下两个手柄可直接筛选连续的 `Dim.style`，也可指定 `Dim.y` 等连续维度。无需额外配置 `LegendFilter`。

```dart
const handle = ContinuousLegendHandle(
  size: Size(22, 8),
  decoration: BoxDecoration(
    color: Color(0xFF334155),
    borderRadius: BorderRadius.all(Radius.circular(4)),
  ),
);

const legend = Legend(
  type: LegendType.continuous,
  position: Position.left,
  direction: AxisDir.vertical,
  continuous: ContinuousLegendSpec(
    dim: Dim.style,
    filterable: true,
    filterOnDrag: true,
    size: Size(12, 180),
    startHandle: handle,
    endHandle: handle,
    inactiveColor: Color(0xB3FFFFFF),
    borderRadius: BorderRadius.all(Radius.circular(6)),
    ticks: [0, 25, 50, 75, 100],
    tickColor: Color(0x80FFFFFF),
    tickWidth: 1,
    labelGap: 4,
    labelStyle: LabelStyle(textStyle: TextStyle(fontSize: 12, color: Color(0xFF334155))),
  ),
);
```

- 默认拖动时预览，松手才筛选。`filterOnDrag: true` 会实时更新。把两端拖回原位即可清除筛选。
- `startHandle` 和 `endHandle` 分别控制下限和上限。用 `ContinuousLegendHandle(draggable: false)` 固定某一端。
- 默认横向尺寸为 `Size(160, 12)`，竖向为 `Size(12, 160)`。未指定刻度时显示当前上下限。要固定范围和渐变，可配置 `LegendRange`。

```dart
const temperature = Legend(
  type: LegendType.continuous,
  continuous: ContinuousLegendSpec(
    range: LegendRange(
      min: 0,
      max: 100,
      gradient: LinearGradient(colors: [Colors.blue, Colors.red]),
    ),
  ),
);
```

## 动画

```dart
const motion = AnimationSpec(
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
);
```

将 `motion` 传给标记的 `animation`。标记的设置优先于 `ChartOption.animation`，要使用图表级动画，可将标记的 `animation` 设为 `null`。使用 `AnimationSpec.none` 关闭该标记的过渡。多视图叙事可参考[关键帧示例](../../examples/lib/src/examples/animation/keyframe/facet_keyframe.dart)。

## 主题与样式

`ChartTheme.light` 和 `ChartTheme.dark` 提供内置主题。可用 `copyWith` 调整调色板和背景。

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

将 `theme` 传给 `ChartOption`。图表挂载后，也可以调用 `controller.setTheme(ChartTheme.dark)` 切换主题。

## 事件与生命周期

`Chart` 会自行管理内部控制器。需要监听事件、定位提示框或导出图片时，可传入外部 `ChartController`。下面的组件在首帧后订阅元素手势，卸载时释放订阅和外部控制器。`ElementListenerInteraction` 负责派发 `ElementGestureEvent`。

```dart
class ChartPanel extends StatefulWidget {
  final Mark mark;

  ChartPanel({required this.mark}) : super(key: ObjectKey(mark));

  @override
  State<ChartPanel> createState() => _ChartPanelState();
}

class _ChartPanelState extends State<ChartPanel> {
  final controller = ChartController();
  EventSubscription? subscription;
  late final option = ChartOption.single(
    mark: widget.mark,
    gestureConfig: const GestureConfig(enableDoubleTap: true),
    interactions: [
      ElementListenerInteraction(events: [TriggerEvent.tap, TriggerEvent.doubleTap]),
      TooltipInteraction(),
    ],
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      subscription = controller.listenerEvent<ElementGestureEvent>((event) {
        debugPrint('${event.event.type} ${event.elementList.length}');
      });
    });
  }

  @override
  Widget build(BuildContext context) => Chart(option, controller: controller);

  @override
  void dispose() {
    subscription?.dispose();
    controller.dispose();
    super.dispose();
  }
}
```

| 事件 | 触发时机 |
| --- | --- |
| `LifecycleEvent` | 挂载、布局和绘制前后、销毁 |
| `ElementGestureEvent` · `ElementEvent` | 元素手势和程序触发的状态变化 |
| `LegendHoverEvent` · `LegendItemClickEvent` · `LegendSelectChangedEvent` | 图例悬停、点击和选择变化 |
| `BrushEvent` · `TooltipEvent` | 刷选变化及提示框的显示、移动、隐藏与锁定 |
| `SetFilterEvent` · `ToggleFilter` · `ClearFilter` | 设置、切换和清除运行时过滤 |
| `DrillDownEvent` · `DrillUpEvent` · `AxisEvent` | 下钻、上卷和坐标轴事件 |

自定义交互可以在 `onInit` 注册资源，用 `addDispose` 绑定到当前挂载周期，在 `onDetach` 取消待执行回调。显式调用交互的 `dispose()` 后无法再复用该实例。

图表完成首次绘制后，可以通过 `capturePng`、`captureCoordPng` 和 `captureMarkPng` 导出 PNG。选区以图表左上角为原点，坐标单位为逻辑像素。[导出示例](../../examples/lib/src/examples/interaction/other/chart_capture.dart)展示了整图、局部区域、坐标系与指定图层的用法。

## 组合布局

对含 `category` 字段的数据，下面的配置把不同类别拆成并排的小图。`coord` 使用已声明坐标系的 ID。

```dart
ChartOption byCategory(Mark mark) => ChartOption(
  marks: [mark],
  coord: [Cartesian(id: 'grid')],
  composition: Composition.facetRect(
    coord: const ['grid'],
    fieldX: const CompositionField('category'),
    gap: 12,
  ),
);
```

| 工厂方法 | 生成布局 | 适用场景 |
| --- | --- | --- |
| `Composition.spaceLayer` | `SpaceLayer` | 用 `LayerItem` 叠放多个 `CoordComposition` |
| `Composition.spaceFlex` | `SpaceFlex` | 用 `FlexItem` 和 `gap` 安排多视图的方向与间距 |
| `Composition.facetRect` · `Composition.facetCircle` | `FacetRect` · `FacetCircle` | 按字段做[矩形分面](../../examples/lib/src/examples/views/facet/rect.dart)或圆形分面 |
| `Composition.repeatMatrix` | `RepeatMatrix` | 对 `xFields` 和 `yFields` 交叉组合，生成[散点矩阵](../../examples/lib/src/examples/charts/point/point_matrix.dart) |

需要地图、网络、树图或自定义图形时，参见[全部模块](../../README.md#模块指南)。

## 许可证

[BSD-3-Clause](LICENSE)
