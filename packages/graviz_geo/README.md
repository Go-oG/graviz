# graviz_geo

**简体中文** · [English](README_en.md) · [Graviz](../../README.md) · [公开 API](lib/graviz_geo.dart)

用 `GeoMark` 在 Flutter 画布上绘制 GeoJSON 和 TopoJSON。通过共享坐标系叠加底图、边界、路线和数据点。可从[世界分级设色地图](../../examples/lib/src/examples/maps/choropleth_world.dart)、[气泡地图](../../examples/lib/src/examples/maps/bubble_map.dart)和[投影对比](../../examples/lib/src/examples/maps/projection_comparison.dart)开始。

<p align="center">
  <a href="../../examples/lib/src/examples/maps/choropleth_world.dart"><img src="../../examples/assets/previews/maps/choropleth_world.png" width="31%" alt="世界分级设色地图" title="世界分级设色地图 · 查看源码"></a>
  <a href="../../examples/lib/src/examples/maps/bubble_map.dart"><img src="../../examples/assets/previews/maps/bubble_map.png" width="31%" alt="气泡地图" title="气泡地图 · 查看源码"></a>
  <a href="../../examples/lib/src/examples/maps/hexbin_map.dart"><img src="../../examples/assets/previews/maps/hexbin_map.png" width="31%" alt="六边形分箱地图" title="六边形分箱地图 · 查看源码"></a>
</p>

## 安装

将下列依赖合并到应用的 `pubspec.yaml`，再运行 `flutter pub get`。SDK 要求和本地开发步骤见[工作区说明](../../README.md#依赖配置)。

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_geo: ^0.0.1
```

## 能力

投影使用 d3-geo 的 Dart 移植库 `d4_geo`，默认投影为 `equalEarth`。路径经过球面旋转、日期变更线切割、投影裁剪和大圆线自适应重采样，再等比适配画布。

- 支持 FeatureCollection、Feature、Point、MultiPoint、LineString、MultiLineString、Polygon、MultiPolygon 和 GeometryCollection
- 支持 TopoJSON 的命名对象、量化坐标、差分弧段和反向弧段
- 支持 16 种投影，包括 Mercator、Equal Earth、Equirectangular、Natural Earth、Albers、Albers USA、圆锥投影和二维正射投影
- 支持投影中心、三轴球面旋转、平面旋转、反射、标准纬线、精度、缩放、平移和裁剪
- 支持自动等比适配、仅适配宽度、显式适配轮廓和多图层共享范围
- 支持孔洞、跨日期变更线的点线面、地球轮廓和经纬网
- 支持分层样式、数据驱动点半径、虚线和 `zIndex`
- 复用 Graviz 的 Encoder、Tooltip、标签、交互状态、运行时筛选、数据更新、动画和瓦片缓存

正射投影在二维画布上绘制球面轮廓。

## 绘制一条跨洲路线

GeoJSON 坐标按经度、纬度排列。下面的路线经过纽约、伦敦和北京。两个图层使用同一个 `CustomCoord`，地球轮廓限定适配范围。把 `Chart(option)` 放入有界容器后即可拖动或缩放地图。后续代码沿用这里的导入。

```dart
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

const route = '''
{
  "type": "LineString",
  "coordinates": [[-74.01, 40.71], [-0.12, 51.50], [116.41, 39.90]]
}
''';

final map = CustomCoord(id: 'map');
final option = ChartOption(
  coord: [map],
  marks: [
    GeoMark(
      coordId: map.id,
      features: [GeoSphere()],
      interactive: false,
      padding: const EdgeInsets.all(12),
    ),
    GeoMark.fromJson(
      route,
      coordId: map.id,
      style: (_, _) => const PaintStyle.stroke(
        strokeColor: Color(0xffd04a25),
        strokeWidth: 3,
      ),
    ),
  ],
  interactions: [GeoRoamInteraction(coordId: map.id), TooltipInteraction()],
);
```

字符串用 `GeoMark.fromJson`，已解析的 Map 用 `GeoMark.fromMap`，已有地理对象用 `GeoMark.fromGeoObject`。直接构造 `GeoMark` 时，`features` 和 `dataProvider` 必须且只能提供一个。

## 漫游和定位

- `GeoRoamInteraction` 支持拖动、惯性平移、滚轮缩放、双指缩放和双击缩放。用 `coordId` 指定地图，`minZoom` 和 `maxZoom` 限制倍率。正射投影可用 `GeoGlobeRotateInteraction` 拖动旋转，避免在同一视图同时启用拖动平移。
- 将 `ChartController` 传给 `Chart(option, controller: controller)`，再创建 `GeoController(controller, coordId: map.id)`。布局完成后，用 `projectToScreen` 和 `screenToGeo` 在经纬度与图表局部坐标之间换算。`visibleGeoBounds` 估算可见范围。`flyTo`、`fitBounds`、`fitFeature` 和 `resetCamera` 控制视口。页面销毁时释放自行创建的两个控制器。
- `strokeScaleMode`、`pointScaleMode` 和 `labelScaleMode` 默认取 `GeoScaleMode.screen`，保持屏幕尺寸。`world` 随地图等比缩放，`dampened` 按缩放倍率的平方根变化。

## 大数据与瓦片缓存

地图默认缓存可见瓦片。加载较大的 JSON 字符串可以使用异步入口。

```dart
Future<GeoMark> loadCountries(String topoJson) => GeoMark.fromJsonAsync(
  topoJson,
  object: 'countries',
  workerVertexThreshold: 4096,
  simplifyTolerance: 0.5,
  maxTextureBytes: 32 << 20,
);
```

- 原生平台在后台解析异步输入。内置投影达到 `workerVertexThreshold` 时，布局也会在后台执行适配、投影、线段抽稀预处理及几何块索引构建。自定义投影工厂在当前 isolate 中执行。Web 使用 Flutter `compute` 的同线程实现。
- `simplifyTolerance` 以逻辑像素计，折线随缩放级别选择 Douglas–Peucker 顶点。普通纯填充微小面可在缩小时略过。面边界按环和瓦片范围裁剪，保留可见孔洞及共享边界。设为零可显示完整细节。
- 静态图层按世界坐标录制 `Picture`，默认将可见瓦片栅格化为 `Image`。每个 Mark 的纹理预算默认 32 MiB，条目数受 `EngineConfig.maxCacheMarkTiles` 限制。设 `useImageTileCache: false` 使用矢量瓦片，设 `tileCache: false` 直接绘制。
- 开启瓦片时，标签在本图层的几何之上单独绘制。动画使用逐要素绘制。局部重绘更新相交瓦片，重新布局会重建该图层的缓存。

## TopoJSON 数据

`GeoFeatureParser.parseString/parseMap` 和 `GeoMark.fromJson/fromMap` 自动识别 `type: 'Topology'`，通过 `object` 选择 `objects` 中的地图对象。可用[示例数据](../../examples/assets/data/geo/d3_maps/countries-50m.json)尝试下列函数。TopoJSON 必须指定对象名称，未指定或对象不存在时抛出 `FormatException`。

```dart
List<GeoFeature> readCountries(String topoJson) =>
    GeoFeatureParser.parseString(topoJson, object: 'countries');

GeoMark countryLayer(Map<String, dynamic> topology) =>
    GeoMark.fromMap(topology, object: 'countries');
```

选中的顶层 GeometryCollection 会转换为 Feature 列表，其内部嵌套的 GeometryCollection 保留为单个 Feature 的几何集合。转换保留 ID、属性和包围盒，并忽略空 geometry。点坐标应用缩放和平移，弧段还会执行差分解码、反向引用和共享端点拼接。没有 `transform` 时按绝对坐标读取。

## 叠加图层

为各图层指定同一个 `CustomCoord.id`。图层会合并该坐标系内全部 GeoMark 的完整数据作为适配轮廓，运行时筛选不会改变地图范围。底图数据变化时，依赖它的叠加层也会重新布局。隐式适配的图层共用首个隐式图层的 `projection`、`padding` 和绕序配置。显式 `fitFeatures` 图层使用自己的配置。`zIndex` 为 0 时使用 Mark 的声明顺序，其他值作为显式绘制层级。

```dart
ChartOption buildMap(List<GeoFeature> regions, List<GeoFeature> locations) {
  final coord = CustomCoord(id: 'map');
  const projection = GeoProjection(type: GeoProjectionType.equalEarth);

  return ChartOption(
    coord: [coord],
    marks: [
      GeoMark(
        coordId: coord.id,
        features: [GeoSphere()],
        interactive: false,
        projection: projection,
        style: (_, _) => const PaintStyle.fill(fillColor: Color(0xFFE8F1F7)),
      ),
      GeoMark(
        coordId: coord.id,
        features: regions,
        projection: projection,
      ),
      GeoMark(
        coordId: coord.id,
        features: GeoMark.graticule(),
        interactive: false,
        projection: projection,
        style: (_, _) => const PaintStyle.stroke(
          strokeColor: Color(0x553F7FDE),
          strokeWidth: 0.5,
        ),
      ),
      GeoMark(
        coordId: coord.id,
        features: locations,
        projection: projection,
        pointRadiusMapper: (feature, _) =>
            (feature.properties?['radius'] as num?)?.toDouble() ?? 3,
        zIndex: 10,
      ),
    ],
    interactions: [GeoRoamInteraction(coordId: coord.id), ElementHighlight(), TooltipInteraction()],
  );
}
```

可以通过 `fitFeatures` 显式固定适配范围，例如所有图层都设置 `fitFeatures: regions`。如果没有指定 `coordId`，Graviz 会为每个自定义 Mark 创建独立坐标系。

## 编码、标签与 Tooltip

`encoders` 接收 `Encoder<GeoFeature>`，从 `feature.properties` 提取业务字段。`Dim.style`、`Dim.opacity`、`Dim.label` 和 `Dim.width` 等视觉通道使用 Graviz 的比例尺。`Dim.width` 编码后的像素值作为点的直径，优先于 `pointRadiusMapper` 和 `pointRadius`。地图位置始终来自 GeoJSON 几何坐标。

```dart
GeoMark namedRegions(List<GeoFeature> regions) => GeoMark(
  features: regions,
  labelAnchor: GeoLabelAnchor.visualCenter,
  encoders: [
    Encoder.of(
      dim: Dim.label,
      accessor: (feature, _) => feature.properties?['name'],
    ),
  ],
  label: DataLabel.of(
    dim: Dim.label,
    position: (_) => LabelPosition.center,
  ),
  tooltip: Tooltip(
    transitionDuration: Duration.zero,
    item: TooltipItemSpec.field(valueDim: Dim.label),
  ),
);
```

每个 Feature 对应一个 `LeafElement`，原始对象保存在 `element.datum.origin`。MultiPolygon 和 GeometryCollection 的各部分共用同一个交互节点，标签和 Tooltip 不会因为几何拆分而重复。居中标签默认使用投影后的几何质心。上例的 `GeoLabelAnchor.visualCenter` 可将面标签放在主要区域的视觉中心。装饰图层可用 `interactive: false` 排除命中。

地图悬停先按要素包围盒查询 R 树。复杂多边形在投影时为边段建立空间索引，按指针位置筛选可能影响绕数的边段，因此连续移动和跳到其他区域都能复用同一份索引。大型几何集合也会按子图形的包围盒筛选候选项。

`layerStyle` 可分别配置点、线、面。`style` 为所有几何类型提供统一回调。`Dim.style` 的编码结果覆盖图层样式。绘制空心区域时使用 `PaintStyle.stroke`。

## 投影与坐标工具

将非空区域列表传给 `mercator`，使用返回对象的 `buildFeature(feature)` 获取路径，用 `centroid(feature)` 获取质心。

```dart
GeoPathBuilder mercator(List<GeoFeature> regions) => GeoPathBuilder(
  bounds: const Rect.fromLTWH(0, 0, 800, 500),
  features: regions,
  projection: GeoProjection(
    type: GeoProjectionType.mercator,
    rotate: [-110, 0],
    precision: 0.3,
    fit: GeoFit.extent,
  ),
);
```

- `GeoFit.extent`：按画布和内边距等比居中适配
- `GeoFit.width`：仅适配宽度，高度允许溢出并保持居中
- `GeoFit.none`：保留投影自身默认尺寸，可用 `scale` 和 `translate` 显式设置
- `scale` 和 `translate` 在自动适配之后覆盖尺寸结果
- `project` 直接投影坐标，`projectVisible` 同时应用路径的裁剪规则，`unproject` 反算经纬度
- `GeoProjectionType.identity` 用于已投影的平面数据，不执行球面切割或重采样
- `GeoProjection.factory` 可创建自定义的 `d4_geo.GeoProjection`

角度单位为度，平移、点半径、裁剪范围和精度单位为像素。`center` 控制投影中心，`rotate` 控制球面旋转。圆锥投影可配置 `parallels`。Albers USA 是复合投影，支持尺寸、精度、缩放和平移配置。

## 数据约定

`normalizeWinding` 默认为 `true`，将普通区域的外环和孔洞转换为 d3-geo 的球面绕序，兼容常见 GeoJSON 与 TopoJSON 转换结果。环绕极点的边界保留原始绕序，以维持球面补集语义。表示海洋等大于半球的球面区域时，设置 `normalizeWinding: false` 并提供符合 d3-geo 绕序的数据。

`GeoSphere` 是专门表示地球轮廓的 Feature，也可以从 `{"type": "Sphere"}` 解析得到。普通 Feature 的空 geometry 会被解析器忽略。

动态数据可以通过 `dataProvider: DataProvider<GeoFeature>` 提供。建议使用稳定且唯一的 Feature id 或配置 `DataProvider.idGetter`，以便数据更新与动画正确匹配。

## 许可证

[BSD-3-Clause](LICENSE)

