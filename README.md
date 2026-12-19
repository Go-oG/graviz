<p align="center">
  <a href="docs/graviz.png"><img src="docs/graviz.svg" width="108" alt="Graviz Logo"></a>
</p>

<h1 align="center">Graviz · 为 Flutter 设计的声明式图表库</h1>

<p align="center"><b>简体中文</b> · <a href="README_en.md">English</a></p>

<p align="center">用图形语法描述数据，构建交互式图表、数据看板和可视化应用。</p>

<p align="center">
  <a href="#快速开始">快速开始</a> ·
  <a href="packages/graviz/README_zh.md">使用文档</a> ·
  <a href="examples/README.md#示例分类">示例索引</a> ·
  <a href="packages/graviz/README_zh.md#chartoption">配置参考</a> ·
  <a href="https://github.com/Go-oG/graviz/issues">问题反馈</a>
</p>

<p align="center">
  <a href="#依赖配置"><img src="https://img.shields.io/badge/Flutter-3.50-027DFD?logo=flutter&amp;logoColor=white" alt="示例环境 Flutter 3.50"></a>
  <a href="#依赖配置"><img src="https://img.shields.io/badge/Dart-3.14-0175C2?logo=dart&amp;logoColor=white" alt="示例环境 Dart 3.14"></a>
  <a href="packages/graviz/LICENSE"><img src="https://img.shields.io/badge/License-BSD--3--Clause-239B87" alt="BSD-3-Clause"></a>
</p>

<p align="center">
  <a href="examples/lib/src/examples/charts/bar/bar_dodged.dart"><img src="examples/assets/previews/charts/bar/bar_dodged.png" width="11%" alt="分组条形图" title="分组条形图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/pie/donut.dart"><img src="examples/assets/previews/charts/pie/donut.png" width="11%" alt="环形图" title="环形图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/line/line_series_var_color.dart"><img src="examples/assets/previews/charts/line/line_series_var_color.png" width="11%" alt="颜色编码折线图" title="颜色编码折线图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/dual/dual_axis_multi_line_bar.dart"><img src="examples/assets/previews/charts/dual/dual_axis_multi_line_bar.png" width="11%" alt="双轴折线柱状组合图" title="双轴折线柱状组合图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/rose/stacked_rose.dart"><img src="examples/assets/previews/charts/rose/stacked_rose.png" width="11%" alt="堆叠玫瑰图" title="堆叠玫瑰图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/candlestick/stock.dart"><img src="examples/assets/previews/charts/candlestick/stock.png" width="11%" alt="股票 K 线图" title="股票 K 线图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/gauge/gauge_round.dart"><img src="examples/assets/previews/charts/gauge/gauge_round.jpg" width="11%" alt="圆弧仪表盘" title="圆弧仪表盘 · 查看源码"></a>
  <a href="examples/lib/src/examples/annotations/connector/revenue_flow_water_fall.dart"><img src="examples/assets/previews/annotations/connector/revenue_flow_water_fall.png" width="11%" alt="收入瀑布图" title="收入瀑布图 · 查看源码"></a>
  <br>
  <a href="examples/lib/src/examples/charts/line/curved.dart"><img src="examples/assets/previews/charts/line/curved.png" width="11%" alt="平滑折线图" title="平滑折线图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/pie/pie_base.dart"><img src="examples/assets/previews/charts/pie/pie_base.png" width="11%" alt="基础饼图" title="基础饼图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/area/area_gradient.dart"><img src="examples/assets/previews/charts/area/area_gradient.png" width="11%" alt="渐变面积图" title="渐变面积图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/rose/donut_rose.dart"><img src="examples/assets/previews/charts/rose/donut_rose.png" width="11%" alt="南丁格尔玫瑰环图" title="南丁格尔玫瑰环图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/line/line_series.dart"><img src="examples/assets/previews/charts/line/line_series.png" width="11%" alt="多系列折线图" title="多系列折线图 · 查看源码"></a>
  <a href="examples/lib/src/examples/creative/math/guilloche.dart"><img src="examples/assets/previews/creative/math/guilloche.png" width="11%" alt="Guilloché 防伪纹" title="Guilloché 防伪纹 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/line/line_threshold.dart"><img src="examples/assets/previews/charts/line/line_threshold.png" width="11%" alt="阈值折线图" title="阈值折线图 · 查看源码"></a>
  <a href="examples/lib/src/examples/creative/math/lorenz.dart"><img src="examples/assets/previews/creative/math/lorenz.png" width="11%" alt="洛伦兹吸引子" title="洛伦兹吸引子 · 查看源码"></a>
  <br>
  <a href="examples/lib/src/examples/charts/point/point_bubble.dart"><img src="examples/assets/previews/charts/point/point_bubble.png" width="11%" alt="气泡图" title="气泡图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/box/boxplot_outlier.dart"><img src="examples/assets/previews/charts/box/boxplot_outlier.png" width="11%" alt="带异常点的箱线图" title="带异常点的箱线图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/point/point_jitter_radial.dart"><img src="examples/assets/previews/charts/point/point_jitter_radial.png" width="11%" alt="径向扰动散点图" title="径向扰动散点图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/violin/violin.dart"><img src="examples/assets/previews/charts/violin/violin.png" width="11%" alt="小提琴图" title="小提琴图 · 查看源码"></a>
  <a href="examples/lib/src/examples/analysis/bin/bin_x_color.dart"><img src="examples/assets/previews/analysis/bin/bin_x_color.png" width="11%" alt="分组直方图" title="分组直方图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/venn/venn.dart"><img src="examples/assets/previews/charts/venn/venn.png" width="11%" alt="韦恩图" title="韦恩图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/point/point_matrix.dart"><img src="examples/assets/previews/charts/point/point_matrix.png" width="11%" alt="可刷选散点矩阵" title="可刷选散点矩阵 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/heatmap/heatmap_density.dart"><img src="examples/assets/previews/charts/heatmap/heatmap_density.jpg" width="11%" alt="散点密度热力图" title="散点密度热力图 · 查看源码"></a>
  <br>
  <a href="examples/lib/src/examples/charts/funnel/funnel_corner.dart"><img src="examples/assets/previews/charts/funnel/funnel_corner.png" width="11%" alt="圆角漏斗图" title="圆角漏斗图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/radar/radar.dart"><img src="examples/assets/previews/charts/radar/radar.png" width="11%" alt="雷达图" title="雷达图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/bar/bar_marimekko.dart"><img src="examples/assets/previews/charts/bar/bar_marimekko.png" width="11%" alt="马赛克图" title="马赛克图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/liquid/liquid_pin.dart"><img src="examples/assets/previews/charts/liquid/liquid_pin.png" width="11%" alt="水滴形水波图" title="水滴形水波图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/beeswarm/base.dart"><img src="examples/assets/previews/charts/beeswarm/base.png" width="11%" alt="蜂群图" title="蜂群图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/radial/bar_radial.dart"><img src="examples/assets/previews/charts/radial/bar_radial.jpg" width="11%" alt="径向条形图" title="径向条形图 · 查看源码"></a>
  <a href="examples/lib/src/examples/style/pattern/custom_pattern_with_canvas.dart"><img src="examples/assets/previews/style/pattern/custom_pattern_with_canvas.png" width="11%" alt="自定义纹理图" title="自定义纹理图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/timeline/historical_range_bar.dart"><img src="examples/assets/previews/charts/timeline/historical_range_bar.png" width="11%" alt="历史时间区间图" title="历史时间区间图 · 查看源码"></a>
  <br>
  <a href="examples/lib/src/examples/analysis/group/bar_stacked_diverging.dart"><img src="examples/assets/previews/analysis/group/bar_stacked_diverging.jpg" width="11%" alt="发散堆叠条形图" title="发散堆叠条形图 · 查看源码"></a>
  <a href="examples/lib/src/examples/views/facet/rect_pie.dart"><img src="examples/assets/previews/views/facet/rect_pie.png" width="11%" alt="日历分面饼图" title="日历分面饼图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/parallel/vertical.dart"><img src="examples/assets/previews/charts/parallel/vertical.png" width="11%" alt="平行坐标图" title="平行坐标图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/area/streamgraph_transitions.dart"><img src="examples/assets/previews/charts/area/streamgraph_transitions.png" width="11%" alt="河流图过渡动画" title="河流图过渡动画 · 查看源码"></a>
  <a href="examples/lib/src/examples/relationships/treemap/philosophy_treemap.dart"><img src="examples/assets/previews/relationships/treemap/philosophy_treemap.jpg" width="11%" alt="哲学学派矩形树图" title="哲学学派矩形树图 · 查看源码"></a>
  <a href="examples/lib/src/examples/style/rough/interval.dart"><img src="examples/assets/previews/style/rough/interval.png" width="11%" alt="手绘条形图" title="手绘条形图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/line/line_var_size.dart"><img src="examples/assets/previews/charts/line/line_var_size.png" width="11%" alt="变宽折线图" title="变宽折线图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/bullet/multi_bullet.dart"><img src="examples/assets/previews/charts/bullet/multi_bullet.png" width="11%" alt="多组子弹图" title="多组子弹图 · 查看源码"></a>
  <br>
  <a href="examples/lib/src/examples/relationships/flow/chord_diagram.dart"><img src="examples/assets/previews/relationships/flow/chord_diagram.png" width="11%" alt="手机品牌迁移弦图" title="手机品牌迁移弦图 · 查看源码"></a>
  <a href="examples/lib/src/examples/relationships/flow/sankey.dart"><img src="examples/assets/previews/relationships/flow/sankey.png" width="11%" alt="能源流向桑基图" title="能源流向桑基图 · 查看源码"></a>
  <a href="examples/lib/src/examples/relationships/sunburst/sunburst.dart"><img src="examples/assets/previews/relationships/sunburst/sunburst.png" width="11%" alt="旭日图" title="旭日图 · 查看源码"></a>
  <a href="examples/lib/src/examples/relationships/tree/tidy_tree.dart"><img src="examples/assets/previews/relationships/tree/tidy_tree.png" width="11%" alt="整齐树布局" title="整齐树布局 · 查看源码"></a>
  <a href="examples/lib/src/examples/relationships/network/force/disjoint_force_directed_graph.dart"><img src="examples/assets/previews/relationships/network/force/disjoint_force_directed_graph.png" width="11%" alt="非连通力导向图" title="非连通力导向图 · 查看源码"></a>
  <a href="examples/lib/src/examples/relationships/treemap/partition_chart.dart"><img src="examples/assets/previews/relationships/treemap/partition_chart.png" width="11%" alt="火焰图" title="火焰图 · 查看源码"></a>
  <a href="examples/lib/src/examples/relationships/packing/bubble_chart.dart"><img src="examples/assets/previews/relationships/packing/bubble_chart.png" width="11%" alt="圆形打包图" title="圆形打包图 · 查看源码"></a>
  <a href="examples/lib/src/examples/relationships/network/dagre.dart"><img src="examples/assets/previews/relationships/network/dagre.png" width="11%" alt="Dagre 分层布局" title="Dagre 分层布局 · 查看源码"></a>
  <br>
  <a href="examples/lib/src/examples/maps/choropleth_world.dart"><img src="examples/assets/previews/maps/choropleth_world.png" width="11%" alt="世界分级设色地图" title="世界分级设色地图 · 查看源码"></a>
  <a href="examples/lib/src/examples/maps/london_tube_lines.dart"><img src="examples/assets/previews/maps/london_tube_lines.jpg" width="11%" alt="伦敦地铁图" title="伦敦地铁图 · 查看源码"></a>
  <a href="examples/lib/src/examples/maps/geotiff_contours.dart"><img src="examples/assets/previews/maps/geotiff_contours.png" width="11%" alt="全球温度等值线图" title="全球温度等值线图 · 查看源码"></a>
  <a href="examples/lib/src/examples/maps/hexbin_map.dart"><img src="examples/assets/previews/maps/hexbin_map.png" width="11%" alt="六边形分箱地图" title="六边形分箱地图 · 查看源码"></a>
  <a href="examples/lib/src/examples/maps/flights_airports.dart"><img src="examples/assets/previews/maps/flights_airports.jpg" width="11%" alt="机场航线图" title="机场航线图 · 查看源码"></a>
  <a href="examples/lib/src/examples/maps/projection_comparison.dart"><img src="examples/assets/previews/maps/projection_comparison.jpg" width="11%" alt="地图投影对比" title="地图投影对比 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/voronoi/voronoi.dart"><img src="examples/assets/previews/charts/voronoi/voronoi.jpg" width="11%" alt="沃罗诺伊图" title="沃罗诺伊图 · 查看源码"></a>
  <a href="examples/lib/src/examples/charts/text/word_cloud.dart"><img src="examples/assets/previews/charts/text/word_cloud.png" width="11%" alt="词云图" title="词云图 · 查看源码"></a>
</p>
<p align="center"><sub>点击图表查看 Dart 源码 · <a href="examples/lib/src/examples">浏览全部示例</a></sub></p>

Graviz 的设计受 [AntV G2](https://github.com/antvis/G2) 启发。把数据字段映射到位置、颜色和大小后，可以用不同的图形回答不同的问题。例如，同一组降雨量数据，用分组柱状图比较两座城市同月的差异，用折线图观察各自的变化趋势。

## 特性

- **声明式配置**　用 `ChartOption` 描述图表，像其他 Flutter Widget 一样把 `Chart` 放进页面。常用图表可根据图形标记自动选择坐标系。
- **图形组合**　在同一坐标系中叠加[折线和散点](examples/lib/src/examples/charts/line/base.dart)，或用[分面](examples/lib/src/examples/views/facet/rect.dart)将不同类别拆成一组小图。
- **数据与变换**　从 Dart 集合、CSV、JSON 或 HTTP 加载数据。通过[分箱](examples/lib/src/examples/analysis/bin/bin_x.dart)、聚合和堆叠展示分布与构成，也可以[动态更新数据](packages/graviz/README_zh.md#动态更新)。
- **交互与动画**　支持提示框、图例筛选、[框选](examples/lib/src/examples/interaction/brush/brush.dart)、平移和缩放。可为图形设置入场、更新和退场动画，或用[关键帧](examples/lib/src/examples/animation/keyframe/facet_keyframe.dart)串联多个视图。
- **样式与导出**　切换[深色主题](examples/lib/src/examples/style/themes/dark.dart)，自定义图形、标签和纹理。通过 `ChartController` 将[整张图或指定区域导出为 PNG](examples/lib/src/examples/interaction/other/chart_capture.dart)。

## 快速开始

### 运行示例应用

推荐使用 Flutter 3.50 和 Dart 3.14。以下命令会在 Chrome 中打开[示例应用](examples/lib/app.dart)，可按分类搜索图表并查看源码。

```sh
git clone https://github.com/Go-oG/graviz.git
cd graviz
flutter pub get
cd examples
flutter run -d chrome -t lib/app.dart
```

其他设备可用 `flutter devices` 查看，启动时将 `chrome` 换成相应的设备 ID。示例依赖工作区中的本地包和资源，请保留完整仓库。

### 比较两座城市的降雨量

伦敦和柏林在哪个月的降雨量相差最大？在 `examples/lib/` 下新建 `rainfall.dart`，放入以下代码。在 `examples/` 目录执行 `flutter run -d chrome -t lib/rainfall.dart`。

```dart
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const months = ['Jan.', 'Feb.', 'Mar.', 'Apr.', 'May', 'Jun.', 'Jul.', 'Aug.'];
  const rainfall = {
    'London': [18.9, 28.8, 39.3, 81.4, 47, 20.3, 24, 35.6],
    'Berlin': [12.4, 23.2, 34.5, 99.7, 52.6, 35.5, 37.4, 42.4],
  };

  // 每行记录一座城市在一个月的降雨量
  final rows = <Map<String, Object>>[
    for (final city in rainfall.entries)
      for (final (i, month) in months.indexed)
        {'城市': city.key, '月份': month, '月均降雨量': city.value[i]},
  ];

  final option = ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        dataProvider: ConstDataProvider(rows),
        encoders: [
          xField('月份'),
          yField('月均降雨量'),
          styleField('城市'),
        ],
        transforms: [DodgeTransform()],
      ),
    ],
    legend: const Legend(),
    interactions: [ElementHighlight(), TooltipInteraction(shared: true, showOnTap: true)],
  );

  final chart = SizedBox(height: 360, child: Chart(option));
  runApp(MaterialApp(home: Scaffold(body: Center(child: chart))));
}
```

<p align="center">
  <a href="examples/lib/src/examples/charts/bar/bar_basic_grouped.dart"><img src="examples/assets/previews/charts/bar/bar_basic_grouped.png" width="560" alt="伦敦与柏林一月至八月的月均降雨量分组柱状图"></a>
</p>

每行数据代表一座城市的一个月。`xField` 决定月份，`yField` 决定柱高，`styleField` 用颜色区分城市。`DodgeTransform` 把同月的两根柱子并排放置。悬停或点按柱子就能同时查看两座城市的数值。**4 月的差距最大**，柏林为 99.7，伦敦为 81.4，相差 18.3。

- 要看[各自的趋势](examples/lib/src/examples/charts/line/line_series.dart)，把 `IntervalMark` 换成 `LineMark`，移除 `transforms`，在 `encoders` 中增加 `seriesField('城市')`。
- 要看[堆叠效果](examples/lib/src/examples/charts/bar/bar_basic_stacked.dart)，保留 `IntervalMark`，将 `DodgeTransform()` 换成 `StackMarkTransform()`。

## 依赖配置

[各包](packages/)声明的最低版本为 Flutter 3.41 和 Dart 3.11，Dart 版本须低于 4.0。示例应用的其他依赖可能要求更高的 SDK 版本。

- **运行仓库源码**　在根目录执行一次 `flutter pub get`。Pub 工作区会解析本地模块，[示例应用](examples/pubspec.yaml)已声明所用的包及资源。
- **接入已有应用**　按[核心包安装说明](packages/graviz/README_zh.md#安装)添加依赖，再按需选用下表中的包。本文档中的 `^0.0.1` 来自仓库的版本声明，使用托管源时需确认相应版本及其依赖可用。上面的示例还直接导入了 `material_ui`，请同时添加 `material_ui: ^1.11.0`。
- **排查版本冲突**　如果依赖解析提示 `equatable` 2.x 与 3.x 冲突，请对照[示例应用的版本覆盖](examples/pubspec.yaml)。当前工作区使用 `equatable: ^2.0.8` 兼容 `d_util`，在其他项目中覆盖版本前请检查依赖兼容性。

## 模块指南

| 包 | 用途 |
| --- | --- |
| [graviz](packages/graviz/README_zh.md) | 定义图表、数据源、编码、坐标系、交互和动画 |
| [graviz_geo](packages/graviz_geo/README_zh.md) | 读取 GeoJSON 和 TopoJSON，投影并叠加地图图层 |
| [graviz_graph](packages/graviz_graph/README_zh.md) | 绘制力导向图、分层网络、桑基图和弦图 |
| [graviz_tree](packages/graviz_tree/README_zh.md) | 展示树、矩形树图、旭日图、火焰图和圆形打包，支持折叠与下钻 |
| [graviz_constraint](packages/graviz_constraint/README_zh.md) | 用约束定位图元和 Flutter 组件，在布局之间播放关键帧动画 |
| [graviz_venn](packages/graviz_venn/README_zh.md) | 根据集合和交集大小计算韦恩图区域与标签位置 |
| [graviz_word_cloud](packages/graviz_word_cloud/README_zh.md) | 按权重排列词语，用遮罩控制词云轮廓 |
| [graviz_svg](packages/graviz_svg/README_zh.md) | 将 SVG 字符串、资源或字节绘制为图元 |
| [graviz_lottie](packages/graviz_lottie/README_zh.md) | 在数据点上播放 Lottie 动画 |
| [graviz_scale](packages/graviz_scale/README_zh.md) | 把数值、时间和分类映射到位置或颜色，计算可见刻度 |
| [graviz_op](packages/graviz_op/README_zh.md) | 用保序回归、模拟退火或遗传算法优化布局 |

## 参与贡献

- [提交问题或建议](https://github.com/Go-oG/graviz/issues)时，请附上 Flutter 版本、运行平台、最小复现代码和预期效果。
- [添加图表示例](examples/README.md#新增或修改示例)时，请注册示例、更新缩略图和源码索引，再提交 [Pull Request](https://github.com/Go-oG/graviz/pulls)。

## 许可证

[`packages/`](packages/) 下的所有包均采用 [BSD-3-Clause](packages/graviz/LICENSE) 许可证。各包的版权声明见对应目录中的 `LICENSE`。第三方代码和示例资源的许可信息见各自目录。
