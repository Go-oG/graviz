import 'package:d4_geo/d4_geo.dart' as d4;
import 'package:flutter/painting.dart';
import 'package:geotypes/geotypes.dart' as gt;
import 'package:graviz/graviz.dart';

import 'geo_layout.dart';
import 'geo_parser.dart';
import 'geo_projection.dart';
import 'geo_roam.dart';
import 'geo_shape.dart';
import 'geo_tile.dart';
import 'geo_view.dart';

typedef GeoFeatureStyle = PaintStyle Function(GeoFeature feature, int index);
typedef GeoFeatureRadius = double Function(GeoFeature feature, int index);

/// GeoJSON 不同几何图层的样式配置
final class GeoLayerStyle {
  final GeoFeatureStyle polygon;
  final GeoFeatureStyle line;
  final GeoFeatureStyle point;

  const GeoLayerStyle({
    required this.polygon,
    required this.line,
    required this.point,
  });

  factory GeoLayerStyle.same(GeoFeatureStyle style) {
    return GeoLayerStyle(polygon: style, line: style, point: style);
  }

  static GeoLayerStyle defaultStyle() {
    return GeoLayerStyle(
      polygon: _defaultPolygonStyle,
      line: _defaultLineStyle,
      point: _defaultPointStyle,
    );
  }

  static PaintStyle _defaultPolygonStyle(GeoFeature feature, int index) {
    return const PaintStyle(
      fillColor: Color(0x223F7FDE),
      strokeColor: Color(0xFF3F7FDE),
      strokeWidth: 1,
    );
  }

  static PaintStyle _defaultLineStyle(GeoFeature feature, int index) {
    return const PaintStyle(strokeColor: Color(0xFF3F7FDE), strokeWidth: 1);
  }

  static PaintStyle _defaultPointStyle(GeoFeature feature, int index) {
    return const PaintStyle(
      fillColor: Color(0xFF3F7FDE),
      strokeColor: Color(0xFFFFFFFF),
      strokeWidth: 1,
    );
  }
}

/// 基于 GeoJSON 或 TopoJSON 数据的二维地理 Mark
class GeoMark extends Mark<GeoFeature> {
  final int zIndex;
  final EdgeInsets padding;
  final GeoLayerStyle layerStyle;
  final double pointRadius;
  final GeoFeatureRadius? pointRadiusMapper;
  final GeoProjection projection;
  final bool normalizeWinding;

  /// 投影坐标中的顶点抽稀容差，零值保留完整几何
  final double simplifyTolerance;

  /// 是否将静态内容瓦片栅格化为 Image
  final bool useImageTileCache;

  /// 达到此顶点数时原生平台使用后台投影
  final int workerVertexThreshold;

  /// 单层纹理的字节预算
  final int maxTextureBytes;

  /// 显式指定适配轮廓，默认合并同一坐标系内全部 GeoMark 的完整数据
  final List<GeoFeature>? fitFeatures;

  /// 是否参与悬停、点击、Tooltip 等交互命中，装饰图层（如 GeoSphere、经纬网）可设为 false
  final bool interactive;

  /// 缩放时描边宽度的尺寸策略，默认保持屏幕像素恒定
  final GeoScaleMode strokeScaleMode;

  /// 缩放时点半径的尺寸策略，默认保持屏幕像素恒定
  final GeoScaleMode pointScaleMode;

  /// 缩放时标签字号的尺寸策略，默认保持屏幕像素恒定
  final GeoScaleMode labelScaleMode;

  /// 居中标签的锚点策略：centroid（几何质心）或 visualCenter（Polylabel 主陆地视觉中心）
  final GeoLabelAnchor labelAnchor;

  GeoMark({
    List<GeoFeature>? features,
    DataProvider<GeoFeature>? dataProvider,
    super.encoders = const [],
    GeoFeatureStyle? style,
    GeoLayerStyle? layerStyle,
    this.padding = EdgeInsets.zero,
    this.zIndex = 0,
    this.pointRadius = 3,
    this.pointRadiusMapper,
    this.projection = const GeoProjection(),
    this.normalizeWinding = true,
    this.simplifyTolerance = 0.5,
    this.useImageTileCache = true,
    this.workerVertexThreshold = 4096,
    this.maxTextureBytes = 32 << 20,
    this.fitFeatures,
    this.interactive = true,
    this.strokeScaleMode = GeoScaleMode.screen,
    this.pointScaleMode = GeoScaleMode.screen,
    this.labelScaleMode = GeoScaleMode.screen,
    this.labelAnchor = GeoLabelAnchor.centroid,
    super.transforms,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.coordId,
    super.id,
    super.tooltip,
    super.stateResolver,
    super.dash,
    super.label,
    super.tileCache,
  }) : assert(
         (features == null) != (dataProvider == null),
         'features 和 dataProvider 必须且只能提供一个',
       ),
       assert(workerVertexThreshold >= 0 && maxTextureBytes >= 0),
       assert(pointRadius >= 0 && pointRadius < double.infinity),
       assert(simplifyTolerance >= 0 && simplifyTolerance.isFinite),
       layerStyle =
           layerStyle ??
           (style == null
               ? GeoLayerStyle.defaultStyle()
               : GeoLayerStyle.same(style)),
       super(
         defaultShape: const EmptyShapeSpec(),
         layoutTransform: const GeoLayout(),
         dataProvider: dataProvider ?? _provider(features!),
         expectedStyleType: StyleType.both,
         expectedCoordType: CoordType.custom,
       );

  factory GeoMark.fromJson(
    String geoJson, {
    String? object,
    GeoFeatureStyle? style,
    GeoLayerStyle? layerStyle,
    EdgeInsets padding = EdgeInsets.zero,
    double pointRadius = 3,
    GeoFeatureRadius? pointRadiusMapper,
    GeoProjection projection = const GeoProjection(),
    bool normalizeWinding = true,
    double simplifyTolerance = 0.5,
    bool useImageTileCache = true,
    int workerVertexThreshold = 4096,
    int maxTextureBytes = 32 << 20,
    List<GeoFeature>? fitFeatures,
    bool interactive = true,
    GeoScaleMode strokeScaleMode = GeoScaleMode.screen,
    GeoScaleMode pointScaleMode = GeoScaleMode.screen,
    GeoScaleMode labelScaleMode = GeoScaleMode.screen,
    GeoLabelAnchor labelAnchor = GeoLabelAnchor.centroid,
    List<Encoder<GeoFeature>> encoders = const [],
    List<MarkTransform>? transforms,
    AnimationSpec? animation,
    Color? backgroundColor,
    bool clip = true,
    String? coordId,
    String? id,
    Tooltip? tooltip,
    int zIndex = 0,
    StateResolver stateResolver = StateResolvers.defaultResolver,
    List<double> dash = const [],
    DataLabel? label,
    bool tileCache = true,
  }) => GeoMark(
    features: GeoFeatureParser.parseString(geoJson, object: object),
    style: style,
    layerStyle: layerStyle,
    padding: padding,
    pointRadius: pointRadius,
    pointRadiusMapper: pointRadiusMapper,
    projection: projection,
    normalizeWinding: normalizeWinding,
    simplifyTolerance: simplifyTolerance,
    useImageTileCache: useImageTileCache,
    workerVertexThreshold: workerVertexThreshold,
    maxTextureBytes: maxTextureBytes,
    fitFeatures: fitFeatures,
    interactive: interactive,
    strokeScaleMode: strokeScaleMode,
    pointScaleMode: pointScaleMode,
    labelScaleMode: labelScaleMode,
    labelAnchor: labelAnchor,
    encoders: encoders,
    transforms: transforms,
    animation: animation,
    backgroundColor: backgroundColor,
    clip: clip,
    coordId: coordId,
    id: id,
    tooltip: tooltip,
    stateResolver: stateResolver,
    zIndex: zIndex,
    dash: dash,
    label: label,
    tileCache: tileCache,
  );

  /// 在后台 Isolate 中解析 GeoJSON 或 TopoJSON 后创建地图 Mark
  static Future<GeoMark> fromJsonAsync(
    String geoJson, {
    String? object,
    GeoFeatureStyle? style,
    GeoLayerStyle? layerStyle,
    EdgeInsets padding = EdgeInsets.zero,
    double pointRadius = 3,
    GeoFeatureRadius? pointRadiusMapper,
    GeoProjection projection = const GeoProjection(),
    bool normalizeWinding = true,
    double simplifyTolerance = 0.5,
    bool useImageTileCache = true,
    int workerVertexThreshold = 4096,
    int maxTextureBytes = 32 << 20,
    List<GeoFeature>? fitFeatures,
    bool interactive = true,
    GeoScaleMode strokeScaleMode = GeoScaleMode.screen,
    GeoScaleMode pointScaleMode = GeoScaleMode.screen,
    GeoScaleMode labelScaleMode = GeoScaleMode.screen,
    GeoLabelAnchor labelAnchor = GeoLabelAnchor.centroid,
    List<Encoder<GeoFeature>> encoders = const [],
    List<MarkTransform>? transforms,
    AnimationSpec? animation,
    Color? backgroundColor,
    bool clip = true,
    String? coordId,
    String? id,
    Tooltip? tooltip,
    int zIndex = 0,
    StateResolver stateResolver = StateResolvers.defaultResolver,
    List<double> dash = const [],
    DataLabel? label,
    bool tileCache = true,
  }) async {
    return GeoMark(
      features: await GeoFeatureParser.parseStringAsync(
        geoJson,
        object: object,
      ),
      style: style,
      layerStyle: layerStyle,
      padding: padding,
      pointRadius: pointRadius,
      pointRadiusMapper: pointRadiusMapper,
      projection: projection,
      normalizeWinding: normalizeWinding,
      simplifyTolerance: simplifyTolerance,
      useImageTileCache: useImageTileCache,
      workerVertexThreshold: workerVertexThreshold,
      maxTextureBytes: maxTextureBytes,
      fitFeatures: fitFeatures,
      interactive: interactive,
      strokeScaleMode: strokeScaleMode,
      pointScaleMode: pointScaleMode,
      labelScaleMode: labelScaleMode,
      labelAnchor: labelAnchor,
      encoders: encoders,
      transforms: transforms,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      coordId: coordId,
      id: id,
      tooltip: tooltip,
      stateResolver: stateResolver,
      zIndex: zIndex,
      dash: dash,
      label: label,
      tileCache: tileCache,
    );
  }

  factory GeoMark.fromMap(
    Map<String, dynamic> geoJson, {
    String? object,
    GeoFeatureStyle? style,
    GeoLayerStyle? layerStyle,
    EdgeInsets padding = EdgeInsets.zero,
    double pointRadius = 3,
    GeoFeatureRadius? pointRadiusMapper,
    GeoProjection projection = const GeoProjection(),
    bool normalizeWinding = true,
    double simplifyTolerance = 0.5,
    bool useImageTileCache = true,
    int workerVertexThreshold = 4096,
    int maxTextureBytes = 32 << 20,
    List<GeoFeature>? fitFeatures,
    bool interactive = true,
    GeoScaleMode strokeScaleMode = GeoScaleMode.screen,
    GeoScaleMode pointScaleMode = GeoScaleMode.screen,
    GeoScaleMode labelScaleMode = GeoScaleMode.screen,
    GeoLabelAnchor labelAnchor = GeoLabelAnchor.centroid,
    List<Encoder<GeoFeature>> encoders = const [],
    List<MarkTransform>? transforms,
    AnimationSpec? animation,
    Color? backgroundColor,
    bool clip = true,
    String? coordId,
    String? id,
    Tooltip? tooltip,
    int zIndex = 0,
    StateResolver stateResolver = StateResolvers.defaultResolver,
    List<double> dash = const [],
    DataLabel? label,
    bool tileCache = true,
  }) => GeoMark(
    features: GeoFeatureParser.parseMap(geoJson, object: object),
    style: style,
    layerStyle: layerStyle,
    padding: padding,
    pointRadius: pointRadius,
    pointRadiusMapper: pointRadiusMapper,
    projection: projection,
    normalizeWinding: normalizeWinding,
    simplifyTolerance: simplifyTolerance,
    useImageTileCache: useImageTileCache,
    workerVertexThreshold: workerVertexThreshold,
    maxTextureBytes: maxTextureBytes,
    fitFeatures: fitFeatures,
    interactive: interactive,
    strokeScaleMode: strokeScaleMode,
    pointScaleMode: pointScaleMode,
    labelScaleMode: labelScaleMode,
    labelAnchor: labelAnchor,
    encoders: encoders,
    transforms: transforms,
    animation: animation,
    backgroundColor: backgroundColor,
    clip: clip,
    coordId: coordId,
    id: id,
    tooltip: tooltip,
    stateResolver: stateResolver,
    zIndex: zIndex,
    dash: dash,
    label: label,
    tileCache: tileCache,
  );

  factory GeoMark.fromGeoObject(
    gt.GeoJSONObject object, {
    GeoFeatureStyle? style,
    GeoLayerStyle? layerStyle,
    EdgeInsets padding = EdgeInsets.zero,
    double pointRadius = 3,
    GeoFeatureRadius? pointRadiusMapper,
    GeoProjection projection = const GeoProjection(),
    bool normalizeWinding = true,
    double simplifyTolerance = 0.5,
    bool useImageTileCache = true,
    int workerVertexThreshold = 4096,
    int maxTextureBytes = 32 << 20,
    List<GeoFeature>? fitFeatures,
    bool interactive = true,
    GeoScaleMode strokeScaleMode = GeoScaleMode.screen,
    GeoScaleMode pointScaleMode = GeoScaleMode.screen,
    GeoScaleMode labelScaleMode = GeoScaleMode.screen,
    GeoLabelAnchor labelAnchor = GeoLabelAnchor.centroid,
    List<Encoder<GeoFeature>> encoders = const [],
    List<MarkTransform>? transforms,
    AnimationSpec? animation,
    Color? backgroundColor,
    bool clip = true,
    String? coordId,
    String? id,
    Tooltip? tooltip,
    int zIndex = 0,
    StateResolver stateResolver = StateResolvers.defaultResolver,
    List<double> dash = const [],
    DataLabel? label,
    bool tileCache = true,
  }) => GeoMark(
    features: GeoFeatureParser.parseObject(object),
    style: style,
    layerStyle: layerStyle,
    padding: padding,
    pointRadius: pointRadius,
    pointRadiusMapper: pointRadiusMapper,
    projection: projection,
    normalizeWinding: normalizeWinding,
    simplifyTolerance: simplifyTolerance,
    useImageTileCache: useImageTileCache,
    workerVertexThreshold: workerVertexThreshold,
    maxTextureBytes: maxTextureBytes,
    fitFeatures: fitFeatures,
    interactive: interactive,
    strokeScaleMode: strokeScaleMode,
    pointScaleMode: pointScaleMode,
    labelScaleMode: labelScaleMode,
    labelAnchor: labelAnchor,
    encoders: encoders,
    transforms: transforms,
    animation: animation,
    backgroundColor: backgroundColor,
    clip: clip,
    coordId: coordId,
    id: id,
    tooltip: tooltip,
    stateResolver: stateResolver,
    zIndex: zIndex,
    dash: dash,
    label: label,
    tileCache: tileCache,
  );

  /// 生成与其他地图图层共用投影的经纬网数据
  static List<GeoFeature> graticule() =>
      GeoFeatureParser.parseMap(d4.geoGraticule10().cast<String, dynamic>());

  @override
  MarkView asView(Context context) => GeoView(context, this);

  @override
  GeoMark copyWith({
    required String id,
    required String coordId,
    required List<Encoder<GeoFeature>> encoders,
    required DataProvider<GeoFeature> dataProvider,
  }) => GeoMark(
    id: id,
    coordId: coordId,
    dataProvider: dataProvider,
    encoders: encoders,
    layerStyle: layerStyle,
    padding: padding,
    pointRadius: pointRadius,
    pointRadiusMapper: pointRadiusMapper,
    projection: projection,
    normalizeWinding: normalizeWinding,
    simplifyTolerance: simplifyTolerance,
    useImageTileCache: useImageTileCache,
    workerVertexThreshold: workerVertexThreshold,
    maxTextureBytes: maxTextureBytes,
    fitFeatures: fitFeatures,
    interactive: interactive,
    strokeScaleMode: strokeScaleMode,
    pointScaleMode: pointScaleMode,
    labelScaleMode: labelScaleMode,
    labelAnchor: labelAnchor,
    transforms: rawInputTransforms,
    animation: animation,
    backgroundColor: backgroundColor,
    clip: clip,
    tooltip: tooltip,
    stateResolver: stateResolver,
    zIndex: zIndex,
    dash: dash,
    label: label,
    tileCache: tileCache,
  );

  static DataProvider<GeoFeature> _provider(List<GeoFeature> features) {
    final ids = Map<GeoFeature, int>.identity();
    for (var i = 0; i < features.length; i++) {
      ids.putIfAbsent(features[i], () => i);
    }
    return DataProvider.of(
      features,
      idGetter: (feature) => feature.id == null
          ? 'index:${ids.putIfAbsent(feature, () => ids.length)}'
          : 'id:${feature.id}',
    );
  }

  @override
  PaintStyle defaultNodeStyle(MarkElement node) => node.shape is GeoFeatureShape
      ? (node.shape as GeoFeatureShape).defaultStyle
      : super.defaultNodeStyle(node);

  @override
  MarkType get markType => MarkType.custom;
}
