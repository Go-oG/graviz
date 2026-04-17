# graviz_geo

基于 GeoJSON 和 TopoJSON 的 Graviz 二维地图模块。绘制能力对应 G2 的 `geoPath`，同一 `CustomCoord` 下的多个 `GeoMark` 可组合成类似 `geoView` 的地图。

投影使用 d3-geo 的 Dart 移植库 `d4_geo`，默认投影与 G2 一致，为 `equalEarth`。路径经过球面旋转、日期变更线切割、投影裁剪和大圆线自适应重采样，再等比适配画布。

## 能力

- 支持 FeatureCollection、Feature、Point、MultiPoint、LineString、MultiLineString、Polygon、MultiPolygon 和 GeometryCollection
- 支持 TopoJSON 的命名对象、量化坐标、差分弧段和反向弧段
- 支持 16 种投影，包括 Mercator、Equal Earth、Equirectangular、Natural Earth、Albers、Albers USA、圆锥投影和二维正射投影
- 支持投影中心、三轴球面旋转、平面旋转、反射、标准纬线、精度、缩放、平移和裁剪
- 支持自动等比适配、仅适配宽度、显式适配轮廓和多图层共享范围
- 支持孔洞、跨日期变更线的点线面、地球轮廓和经纬网
- 支持分层样式、数据驱动点半径、虚线和 `zIndex`
- 复用 Graviz 的 Encoder、Tooltip、标签、交互状态、运行时筛选、数据更新、动画和瓦片缓存

二维正射投影仍然输出普通画布路径;本模块不提供三维场景

## 绘制地图

```dart
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

final features = GeoFeatureParser.parseString(geoJson);
final mark = GeoMark(
  features: features,
  projection: const GeoProjection(type: GeoProjectionType.mercator),
  padding: const EdgeInsets.all(12),
  style: (feature, index) => const PaintStyle(
    fillColor: Color(0xFF93BED4),
    strokeColor: Color(0xFFFFFFFF),
    strokeWidth: 0.5,
  ),
);
final option = ChartOption(marks: [mark]);
```

也可以使用 `GeoMark.fromJson`、`GeoMark.fromMap` 和 `GeoMark.fromGeoObject`。三个工厂入口均支持投影、样式、编码、标签、虚线、图层顺序和动画配置。

## 大数据与瓦片缓存

已有地图默认使用可见瓦片缓存。加载较大的 JSON 字符串可以使用异步入口。

```dart
final mark = await GeoMark.fromJsonAsync(
  topoJson,
  object: 'countries',
  workerVertexThreshold: 4096,
  simplifyTolerance: 0.5,
  maxTextureBytes: 32 << 20,
);
```

- 原生平台在后台解析异步输入。内置投影达到 `workerVertexThreshold` 时，布局也会在后台执行适配、投影、线段抽稀预处理及几何块索引构建。自定义投影工厂在当前 isolate 中执行。Web 使用 Flutter `compute` 的同线程实现。
- `simplifyTolerance` 以逻辑像素计，折线随缩放级别选择 Douglas–Peucker 顶点。普通纯填充微小面可在缩小时略过。面边界按环和瓦片范围裁剪，保留可见孔洞及共享边界。设为零可显示完整细节。
- 静态图层按世界坐标录制 `Picture`，默认将可见瓦片栅格化为 `Image`。每个 Mark 的纹理预算默认 32 MiB，条目数受 `AdvanceConfig.markMaxCacheTiles` 限制。设 `useImageTileCache: false` 使用矢量瓦片，设 `tileCache: false` 直接绘制。
- 开启瓦片时，标签在本图层的几何之上单独绘制。动画使用逐要素绘制。局部重绘更新相交瓦片，重新布局会重建该图层的缓存。

## TopoJSON 数据

`GeoFeatureParser.parseString/parseMap` 和 `GeoMark.fromJson/fromMap` 自动识别 `type: 'Topology'`，通过 `object` 选择 `objects` 中的地图对象。TopoJSON 必须指定对象名称，未指定或对象不存在时抛出 `FormatException`。

```dart
final features = GeoFeatureParser.parseString(topoJson, object: 'countries');
final mark = GeoMark.fromMap(
  topology,
  object: 'countries',
  projection: const GeoProjection(type: GeoProjectionType.equalEarth),
);
```

选中的顶层 GeometryCollection 会转换为 Feature 列表，其内部嵌套的 GeometryCollection 保留为单个 Feature 的几何集合。转换保留 ID、属性和包围盒，并忽略空 geometry。点坐标应用缩放和平移，弧段还会执行差分解码、反向引用和共享端点拼接；没有 `transform` 时按绝对坐标读取。

## 叠加图层

为各图层指定同一个 `CustomCoord.id`。图层会合并该坐标系内全部 GeoMark 的完整数据作为适配轮廓，运行时筛选不会改变地图范围。底图数据变化时，依赖它的叠加层也会重新布局。隐式适配的图层共用首个隐式图层的 `projection`、`padding` 和绕序配置。显式 `fitFeatures` 图层使用自己的配置。`zIndex` 为 0 时使用 Mark 的声明顺序，其他值作为显式绘制层级。

```dart
final coord = CustomCoord(id: 'map');
const projection = GeoProjection(type: GeoProjectionType.equalEarth);

final option = ChartOption(
  coord: [coord],
  marks: [
    GeoMark(
      coordId: coord.id,
      features: [GeoSphere()],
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
  interactions: [ElementHighlight(), TooltipInteraction()],
);
```

可以通过 `fitFeatures` 显式固定适配范围，例如所有图层都设置 `fitFeatures: regions`。如果没有指定 `coordId`，Graviz 会为每个自定义 Mark 创建独立坐标系。

## 编码、标签与 Tooltip

`encoders` 接收 `Encoder<GeoFeature>`，从 `feature.properties` 提取业务字段。`Dim.style`、`Dim.opacity`、`Dim.label` 和 `Dim.width` 等视觉通道使用 Graviz 的比例尺。`Dim.width` 编码后的像素值作为点的直径，优先于 `pointRadiusMapper` 和 `pointRadius`。地图位置始终来自 GeoJSON 几何坐标。

```dart
final mark = GeoMark(
  features: regions,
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

每个 Feature 对应一个 `LeafElement`，原始对象保存在 `element.datum.origin`。MultiPolygon 和 GeometryCollection 的各部分共用同一个交互节点，标签和 Tooltip 不会因为几何拆分而重复。居中标签使用投影后的面积加权中心。

地图悬停先按要素包围盒查询 R 树。复杂多边形在投影时为边段建立空间索引，按指针位置筛选可能影响绕数的边段，因此连续移动和跳到其他区域都能复用同一份索引。大型几何集合也会按子图形的包围盒筛选候选项。

`layerStyle` 可分别配置点、线、面；`style` 为所有几何类型提供统一回调；`Dim.style` 的编码结果覆盖图层样式。绘制空心区域时使用 `PaintStyle.stroke`。

## 投影与坐标工具

```dart
final builder = GeoPathBuilder(
  bounds: const Rect.fromLTWH(0, 0, 800, 500),
  features: regions,
  projection: const GeoProjection(
    type: GeoProjectionType.mercator,
    rotate: [-110, 0],
    precision: 0.3,
    fit: GeoFit.extent,
  ),
);

final path = builder.buildFeature(regions.first);
final center = builder.centroid(regions.first);
```

- `GeoFit.extent`：按画布和内边距等比居中适配
- `GeoFit.width`：仅适配宽度，高度允许溢出并保持居中
- `GeoFit.none`：保留投影自身默认尺寸，可用 `scale` 和 `translate` 显式设置
- `scale` 和 `translate` 在自动适配之后覆盖尺寸结果
- `project` 直接投影坐标，`projectVisible` 同时应用路径的裁剪规则，`unproject` 反算经纬度
- `GeoProjectionType.identity` 用于已投影的平面数据，不执行球面切割或重采样
- `GeoProjection.factory` 可创建自定义的 `d4_geo.GeoProjection`

角度单位为度，平移、点半径、裁剪范围和精度单位为像素。`center` 控制投影中心，`rotate` 控制球面旋转；圆锥投影可配置 `parallels`
Albers USA 是复合投影，支持尺寸、精度、缩放和平移配置

## 数据约定

`normalizeWinding` 默认为 `true`，将普通区域的外环和孔洞转换为 d3-geo 的球面绕序，兼容常见 GeoJSON 与 TopoJSON 转换结果。环绕极点的边界保留原始绕序，以维持球面补集语义。表示海洋等大于半球的球面区域时，设置 `normalizeWinding: false` 并提供符合 d3-geo 绕序的数据。

`GeoSphere` 是专门表示地球轮廓的 Feature，也可以从 `{"type": "Sphere"}` 解析得到。普通 Feature 的空 geometry 会被解析器忽略。

模块直接接收 GeoJSON 和 TopoJSON，TopoJSON 通过 `object` 指定要绘制的命名对象。

动态数据可以通过 `dataProvider: DataProvider<GeoFeature>` 提供。建议使用稳定且唯一的 Feature id 或配置 `DataProvider.idGetter`，以便数据更新与动画正确匹配。

