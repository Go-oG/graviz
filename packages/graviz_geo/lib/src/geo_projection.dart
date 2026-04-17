import 'dart:ui';

import 'package:d4_geo/d4_geo.dart' as d4;

/// 与 d3-geo 对应的二维投影
enum GeoProjectionType {
  albers,
  albersUsa,
  azimuthalEqualArea,
  azimuthalEquidistant,
  conicConformal,
  conicEqualArea,
  conicEquidistant,
  equalEarth,
  equirectangular,
  gnomonic,
  identity,
  mercator,
  naturalEarth1,
  orthographic,
  stereographic,
  transverseMercator,
}

/// 每次布局创建独立投影，避免图层之间共享可变状态
typedef GeoProjectionFactory = d4.GeoProjection Function();

/// 自动适配整个画布、仅适配宽度或使用投影自身的尺寸
enum GeoFit { extent, width, none }

/// 地理投影配置，角度使用度，缩放和平移使用画布像素
final class GeoProjection {
  final GeoProjectionType type;
  final GeoProjectionFactory? factory;
  final Offset? center;
  final List<double>? rotate;
  final List<double>? parallels;
  final double angle;
  final bool reflectX;
  final bool reflectY;
  final double precision;
  final double? clipAngle;
  final Rect? clipExtent;

  final GeoFit fit;

  /// 在自动适配之后覆盖投影的缩放和平移
  final double? scale;
  final Offset? translate;

  const GeoProjection({
    this.type = GeoProjectionType.equalEarth,
    this.factory,
    this.center,
    this.rotate,
    this.parallels,
    this.angle = 0,
    this.reflectX = false,
    this.reflectY = false,
    this.precision = 0.7071067811865476,
    this.clipAngle,
    this.clipExtent,
    this.fit = GeoFit.extent,
    this.scale,
    this.translate,
  }) : assert(rotate == null || rotate.length == 2 || rotate.length == 3),
       assert(parallels == null || parallels.length == 2),
       assert(precision >= 0 && precision < double.infinity),
       assert(scale == null || (scale > 0 && scale < double.infinity));

  d4.GeoTransform create() {
    final projection =
        factory?.call() ??
        switch (type) {
          GeoProjectionType.albers => d4.geoAlbers(),
          GeoProjectionType.albersUsa => d4.GeoAlbersUsa(),
          GeoProjectionType.azimuthalEqualArea => d4.geoAzimuthalEqualArea(),
          GeoProjectionType.azimuthalEquidistant =>
            d4.geoAzimuthalEquidistant(),
          GeoProjectionType.conicConformal => d4.geoConicConformal(),
          GeoProjectionType.conicEqualArea => d4.geoConicEqualArea(),
          GeoProjectionType.conicEquidistant => d4.geoConicEquidistant(),
          GeoProjectionType.equalEarth => d4.geoEqualEarth(),
          GeoProjectionType.equirectangular => d4.geoEquirectangular(),
          GeoProjectionType.gnomonic => d4.geoGnomonic(),
          GeoProjectionType.identity => d4.GeoIdentity(),
          GeoProjectionType.mercator => d4.geoMercator(),
          GeoProjectionType.naturalEarth1 => d4.geoNaturalEarth1(),
          GeoProjectionType.orthographic => d4.geoOrthographic(),
          GeoProjectionType.stereographic => d4.geoStereographic(),
          GeoProjectionType.transverseMercator => d4.GeoTransverseMercator(),
        };
    if (projection is d4.GeoIdentity) {
      if (center != null ||
          rotate != null ||
          parallels != null ||
          clipAngle != null) {
        throw ArgumentError('identity 投影不支持球面投影参数');
      }
      projection
        ..angle = angle
        ..reflectX = reflectX
        ..reflectY = reflectY;
    } else if (projection is d4.GeoProjection) {
      projection.precision = precision;
      if (projection is d4.GeoAlbersUsa) {
        if (center != null ||
            rotate != null ||
            parallels != null ||
            clipAngle != null ||
            angle != 0 ||
            reflectX ||
            reflectY ||
            clipExtent != null) {
          throw ArgumentError('albersUsa 仅支持尺寸、缩放、平移和精度配置');
        }
        return projection;
      }
      projection
        ..angle = angle
        ..reflectX = reflectX
        ..reflectY = reflectY;
      if (center case final value?) projection.center = [value.dx, value.dy];
      if (rotate case final value?) projection.rotate = value;
      if (clipAngle case final value?) projection.clipAngle = value;
      if (parallels case final value?) {
        if (projection is! d4.GeoConicProjection) {
          throw ArgumentError('只有圆锥投影支持 parallels');
        }
        projection.parallels = value;
      }
    }
    return projection;
  }

  GeoProjection copyWith({
    GeoProjectionType? type,
    GeoProjectionFactory? factory,
    Offset? center,
    List<double>? rotate,
    List<double>? parallels,
    double? angle,
    bool? reflectX,
    bool? reflectY,
    double? precision,
    double? clipAngle,
    Rect? clipExtent,
    GeoFit? fit,
    double? scale,
    Offset? translate,
  }) => GeoProjection(
    type: type ?? this.type,
    factory: factory ?? this.factory,
    center: center ?? this.center,
    rotate: rotate ?? this.rotate,
    parallels: parallels ?? this.parallels,
    angle: angle ?? this.angle,
    reflectX: reflectX ?? this.reflectX,
    reflectY: reflectY ?? this.reflectY,
    precision: precision ?? this.precision,
    clipAngle: clipAngle ?? this.clipAngle,
    clipExtent: clipExtent ?? this.clipExtent,
    fit: fit ?? this.fit,
    scale: scale ?? this.scale,
    translate: translate ?? this.translate,
  );
}
