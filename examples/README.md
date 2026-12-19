# Graviz Examples

本项目是 Graviz 可视化组件库的 Flutter 示例应用，用于浏览图表效果、学习配置 API，以及验证交互、动画、布局和自定义绘制能力
示例导航包含 14 个一级分类，覆盖基础统计图表、地图、网络与层次结构、数学图形、算法演示和综合场景

本项目也是 Graviz 仓库中的 `examples` 工作区成员，通过相对路径依赖 `../packages/` 下的组件包。运行和开发时需要保留完整的仓库结构。

## 可以在这里找到什么

- **图表与源码对照**：选择示例即可查看渲染结果和对应的 Dart 配置，适合从已有示例开始调整数据、编码、坐标系和样式
- **分类导航与搜索**：按分类、分组和示例三级组织，搜索框可以匹配分类名、分组名或示例标题
- **响应式浏览**：宽屏下并排展示图表和源码，并支持拖拽调整宽度；较窄屏幕通过“查看源码 / 查看图表”切换
- **多种实现方式**：既有直接使用 `ChartOption` 的图表，也有带控制面板、播放状态和自定义组件的 Widget 示例
- **可维护的示例资源**：一个示例对应一个 Dart 文件，本地缩略图按相同的相对路径存放，源码展示内容由脚本生成

源码面板使用 `val_highlight_flutter` 的只读 `CodeView`，支持 Dart 语法高亮、行号、选择复制和双向滚动，长源码按可见行加载。它会优先提取图表配置或构建函数；阅读完整实现、公共辅助代码和数据定义时，可以直接打开对应的源文件。

## 快速开始

### 环境与依赖

仓库的工作区配置要求 Dart `>=3.11.0 <4.0.0`，Melos bootstrap 的 Flutter 约束为 `>=3.41.0`。请使用同时满足这些约束的 Flutter SDK，并按运行目标安装对应平台的开发工具。

在仓库根目录，也就是本目录的上一级，安装工作区依赖：

```sh
flutter pub get
```

### 运行应用

进入 `examples` 目录，以 Chrome 为例启动：

```sh
cd examples
flutter run -d chrome -t lib/app.dart
```

应用入口是 [`lib/app.dart`](lib/app.dart)。后续命令如未特别说明，均在 `examples` 目录执行。

也可以先查看本机可用设备，再选择运行目标：

```sh
flutter devices
flutter run -t lib/app.dart
```

### 运行各包的单文件示例

每个包的 `example/main.dart` 都可以作为 Flutter 应用入口。使用本项目的平台配置时，在 `examples/` 目录运行以下命令，替换包名即可切换示例。

```sh
flutter run -t ../packages/graviz/example/main.dart
```

| 包内入口 | 演示内容 | 示例应用中的相关代码 |
| --- | --- | --- |
| [`graviz`](../packages/graviz/example/main.dart) | 字母频率柱形图 | [`bar_basic.dart`](lib/src/examples/charts/bar/bar_basic.dart) |
| [`graviz_constraint`](../packages/graviz_constraint/example/main.dart) | 团队环形约束布局 | [`constraint_layout.dart`](lib/src/examples/views/space/constraint_layout.dart) |
| [`graviz_geo`](../packages/graviz_geo/example/main.dart) | 球面投影与城市航线 | [`world_map.dart`](lib/src/examples/maps/world_map.dart) |
| [`graviz_graph`](../packages/graviz_graph/example/main.dart) | 蛇形网络布局 | [`snake.dart`](lib/src/examples/relationships/network/snake.dart) |
| [`graviz_lottie`](../packages/graviz_lottie/example/main.dart) | 柱形图上的 Lottie 动画标记 | [`lottie.dart`](lib/src/examples/animation/lottie/lottie.dart) |
| [`graviz_op`](../packages/graviz_op/example/main.dart) | 用 PAVA 调整重叠标签 | [`spider_label_overlap.dart`](lib/src/examples/charts/pie/spider_label_overlap.dart) |
| [`graviz_scale`](../packages/graviz_scale/example/main.dart) | 用线性和带状比例尺展示汽车指标 | [`shared.dart`](lib/src/examples/charts/parallel/shared.dart) |
| [`graviz_svg`](../packages/graviz_svg/example/main.dart) | 带 SVG 标记的折线图 | [`logo.dart`](lib/src/examples/charts/image/logo.dart) |
| [`graviz_tree`](../packages/graviz_tree/example/main.dart) | 城市交通层级树 | [`tidy_tree.dart`](lib/src/examples/relationships/tree/tidy_tree.dart) |
| [`graviz_venn`](../packages/graviz_venn/example/main.dart) | 音乐家共同听众韦恩图 | [`venn.dart`](lib/src/examples/charts/venn/venn.dart) |
| [`graviz_word_cloud`](../packages/graviz_word_cloud/example/main.dart) | 按字形避让的词云 | [`word_cloud_canvas.dart`](lib/src/examples/charts/text/word_cloud_canvas.dart) |

### 单独运行 MotionLayout

在「视图与布局 → 容器布局」中选择「MotionLayout 过渡动画」。横排和竖排之间的过渡定义了 50% 关键帧，点击该按钮可以停在中间帧。切换到环形时使用场景的默认过渡。要查看六种布局及 Graviz 图形联动，选择同组的「约束布局与关键帧」。

```sh
flutter run -t lib/src/examples/views/space/motion_layout.dart
flutter test test/motion_layout_example_test.dart
```

## 示例分类

示例实现位于 [`lib/src/examples/`](lib/src/examples/)，一级目录对应导航分类。关系与层次使用 `relationships/`，视图与布局使用 `views/`，动画与叙事使用 `animation/`。缩略图在 `assets/previews/` 下镜像对应的示例路径。

| 导航分类 | 内容 | 代表示例 |
| --- | --- | --- |
| 基础图表 | 条形图、折线图、散点图、时间轴与区间、色块与热力图等图表及其变体 | [列车运行时距图](lib/src/examples/charts/line/train_schedule.dart) |
| 数据分析 | 分箱、聚合与回归分析 | [数据分箱](lib/src/examples/analysis/bin/bin_x.dart) |
| 关系与层次 | 网络布局、弦图与流向、树布局、矩形树图与火焰图、圆形打包、旭日图 | [树布局对比](lib/src/examples/relationships/tree/tree_layouts.dart) |
| 地理可视化 | 地图投影、分级设色、气泡地图、六边形分箱和等值线 | [世界分级设色地图](lib/src/examples/maps/choropleth_world.dart) |
| 数据标注 | 文本、参考线、连接线、区间与图形标注 | [均值线标注](lib/src/examples/annotations/line/histogram_mean_line.dart) |
| 视图与布局 | 单视图、容器布局、分面和重复视图 | [图表布局](lib/src/examples/views/single/chart_layout.dart) · [约束布局与关键帧](lib/src/examples/views/space/constraint_layout.dart) · [MotionLayout 过渡动画](lib/src/examples/views/space/motion_layout.dart) · [矩形分面](lib/src/examples/views/facet/rect.dart) |
| 组件 | 坐标轴、标题、图例、标签、提示框、缩略轴和滚动条 | [带概览的缩略轴](lib/src/examples/components/slider/focus_context.dart) |
| 动画与叙事 | 入场过渡、分组动画、关键帧和 Lottie 动画 | [路径入场动画](lib/src/examples/animation/transition/path_in.dart) · [分面帧动画](lib/src/examples/animation/keyframe/facet_keyframe.dart) |
| 交互 | 刷选、图元高亮与选择、数形交互、事件和截图 | [图表截图](lib/src/examples/interaction/other/chart_capture.dart) |
| 算法 | 排序、图搜索、经典算法、数据结构和数值计算 | [A* 搜索](lib/src/examples/algorithms/graph/a_star.dart) |
| 趣味图表 | 极坐标时钟、行星齿轮和数学图形 | [行星齿轮传动](lib/src/examples/creative/charts/epicyclic_gearing.dart) |
| 场景 | 实时监控、天气、星空、雷达等综合场景 | [地平线图](lib/src/examples/scenes/horizon_chart.dart) |
| 性能压测 | 流式更新与图表渲染的性能实验室 | [性能实验室](lib/src/examples/performance/performance_lab_page.dart) |
| 风格 | 主题、图形样式、手绘风格、纹理和自定义绘制 | [深色主题](lib/src/examples/style/themes/dark.dart) |

导航中实际展示的内容和顺序由 [`buildExamples()`](lib/src/examples/index.dart) 决定。
仅创建文件不会自动将示例加入导航，还需要在相应的目录索引中注册。


## 示例的组织方式

[`lib/src/model/base.dart`](lib/src/model/base.dart) 定义了三级目录模型：

| 模型 | 职责 |
| --- | --- |
| `ExampleCatalog` | 一级分类，包含多个 `ExampleGroup` |
| `ExampleGroup` | 功能分组，保存有序的示例条目 |
| `ExampleItem` | 单个示例的标题、缩略图路径、图表配置或 Widget 构建器，以及展示源码 |

普通图表通过 `ExampleItem(..., option: ChartOption(...))` 提供配置，详情视图使用 `Chart(option)` 渲染
需要状态、控制面板或自定义页面结构时，可以使用 `ExampleItem.of(..., builder: ...)`
`ExampleItem` 也可以同时提供 `option` 和 `builder`。详情视图优先调用 `builder`，`option` 可用于保留图表配置和预览相关信息

文件遵循以下约定：

- 每个独立示例放在一个使用 `snake_case` 命名的 Dart 文件中，专属的数据和辅助实现可以留在同一文件
- `catalog.dart` 负责导入和注册示例，保持条目顺序，不承载具体示例实现
- 同一分类共用的数据、绘图方法和组件放入 `shared.dart`、`shared/` 等公共辅助文件
- `source_code.g.dart` 是生成产物，通过脚本更新
- 本地缩略图与示例使用相同的相对目录和文件名，例如 `creative/math/lissajous.dart` 对应 `assets/previews/creative/math/lissajous.png`
- `sourceCode` 的索引相对于 `lib/src/examples/`，例如 `exampleSources['creative/math/lissajous.dart']!`

## 新增或修改示例

### 1. 选择分类并实现示例

优先加入现有功能分类。下面以新增 `lib/src/examples/charts/bar/custom_bar.dart` 为例，展示一个使用本地数据的条形图：

```dart
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final customBarExample = ExampleItem(
  '自定义条形图',
  'assets/previews/charts/bar/custom_bar.png',
  sourceCode: exampleSources['charts/bar/custom_bar.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (row, _) => row['category']),
          Encoder.of(dim: Dim.y, accessor: (row, _) => row['value']),
        ],
        dataProvider: ConstDataProvider<Map<String, Object?>>([
          {'category': 'A', 'value': 28},
          {'category': 'B', 'value': 46},
          {'category': 'C', 'value': 35},
        ]),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  ),
);
```

### 2. 注册到目录

在相应的 `catalog.dart` 中导入文件，并将 `customBarExample` 加入现有 `ExampleGroup.items`。如果新建了分组，需要继续将该分组加入上一级分类；如果新建了一级分类，还需要更新 `lib/src/examples/index.dart`。

例如，在分组索引中添加：

```dart
import 'custom_bar.dart' as custom;
```

然后将 `custom.customBarExample` 放到该分组的示例列表中。

### 3. 更新资源和源码索引

准备与示例路径对应的本地缩略图，或使用下文的截图脚本生成。新增资源目录时，需要同步在 `pubspec.yaml` 的 `flutter.assets` 中声明；仅增加已有资源目录下的图片时，无需新增目录声明。

添加 `sourceCode` 引用后，先生成源码索引，再启动应用或运行依赖这些条目的测试：

```sh
dart tool/generate_example_sources.dart
```

脚本会扫描源码索引引用、读取相应文件、移除展示内容中的源码索引自引用，并格式化后写入 `lib/src/examples/source_code.g.dart`。修改已有示例的实现后，也需要重新执行该命令，否则源码面板仍会显示上次生成的内容。

### 4. 检查示例

```sh
flutter test tool/generate_example_previews.dart \
  --plain-name '所有已注册示例均提供预览图与可展示源码'
flutter analyze
```

同时在应用中检查图表、交互、窄屏布局和源码面板。包含定时器、异步任务或可释放数据源的 Widget 示例，应在对应生命周期中完成资源清理。

## 缩略图与截图维护

缩略图用于导航中的示例预览。`imgPath` 支持本地资源路径和远程图片地址；本地图片统一放在 `assets/previews/` 下，直接按功能目录分类。

| 脚本 | 处理范围 | 输出方式 |
| --- | --- | --- |
| `tool/generate_example_previews.dart` | 已注册且使用本地 PNG 缩略图的非算法示例 | 使用示例的 `imgPath`，按 960 × 640 画布渲染 |
| `tool/generate_algorithm_previews.dart` | 脚本 `cases` 中列出的算法示例 | 使用示例的 `imgPath`，按 960 × 760 画布渲染，并在指定时刻暂停 |

生成或更新截图：

```sh
flutter test --update-goldens tool/generate_example_previews.dart
flutter test --update-goldens tool/generate_algorithm_previews.dart
```

只更新一个示例时，可以按测试名筛选。例如：

```sh
flutter test --update-goldens tool/generate_example_previews.dart \
  --name '^preview assets/previews/creative/math/lissajous\.png$'
```

去掉 `--update-goldens` 后，脚本会与已有图片进行比较。涉及网络数据、随机数据、异步布局或动画状态的示例，需要结合数据来源和截图时机判断差异；随机数据未固定种子时，不保证每次截图相同。

新增算法示例如果需要自动生成截图，还要在算法脚本的 `cases` 中配置示例条目与等待时间。使用远程缩略图的条目不会被普通截图脚本自动转为本地图片。

## 检查命令

检查已注册示例的本地缩略图是否进入 Flutter 资源包，以及源码面板是否有可展示的内容：

```sh
flutter test tool/generate_example_previews.dart \
  --plain-name '所有已注册示例均提供预览图与可展示源码'
```

运行常规测试与静态分析：

```sh
flutter test
flutter analyze
```

`tool/` 中的截图脚本需要显式指定文件执行，普通 `flutter test` 使用默认的 `test/` 测试目录。

## 数据、字体与来源

示例的数据来源包括 `lib/src/data/` 中的 Dart 数据、本地 `assets/data/` 文件，以及通过 `HttpDataProvider` 等方式读取的远程数据。本地缩略图可用并不代表该示例的绘图数据也已离线打包。

本地数据的来源和处理方式见各自说明：

- [地图与 GeoTIFF 数据](assets/data/geo/d3_maps/README.md)
- [六边形分箱地图数据](assets/data/geo/hexbin_map/README.md)
- [Horizon Chart 交通数据](assets/data/scene/horizon_chart/README.md)
- [树布局对比数据及许可](assets/data/treemap/tree_layouts/README.md)

应用和截图脚本使用本地 Noto Sans SC 字体以支持中文，字体许可位于 [`assets/fonts/OFL-NotoSansSC.txt`](assets/fonts/OFL-NotoSansSC.txt)。复制或重新分发示例数据、字体和派生资源时，请保留相应的来源及许可说明。

## 其他维护工具

| 工具 | 用途与使用条件 |
| --- | --- |
| `tool/generate_geotiff_contours.mjs` | 将本地 GeoTIFF 转为示例使用的等值线 GeoJSON；仅更新派生数据时需要 Node.js，依赖和命令见地图数据说明 |

这些工具不属于日常启动流程。尤其是 G2 导入工具，其输出目录与当前导航使用的 `lib/src/examples/` 不同，生成后不会自动加入现有示例导航。

## 常见问题

**启动时提示找不到 `lib/main.dart`**

本项目使用 `lib/app.dart` 作为入口，启动和构建时指定 `-t lib/app.dart`。

**本地组件包无法解析**

确认项目位于完整 Graviz 仓库中，`examples/` 与 `packages/` 同级，并已在仓库根目录安装工作区依赖。

**新增文件后导航中没有出现**

检查从示例条目、分组、分类到 `buildExamples()` 的注册链路。导航不会通过扫描文件系统自动收录示例。

**图表更新了，源码面板仍显示旧代码**

重新运行 `dart tool/generate_example_sources.dart`，再重新加载应用。

**本地缩略图显示失败**

检查 `imgPath` 与实际文件路径是否一致，以及所在目录是否已在 `pubspec.yaml` 声明。修改资源声明后重新运行应用，并执行目录与资源测试。

**远程数据或缩略图加载失败**

确认数据地址可访问。Web 运行时还需检查浏览器控制台中的跨域或网络错误；可以先选择使用本地数据的数学图形或布局示例，确认应用本身能够正常渲染。
