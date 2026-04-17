import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 图形形变动画转换。
/// 当起止图形类型不同时，通过路径形变在两种形状之间插值。
final class MorphAnimation extends AnimationTransform<MorphNode> {
  const MorphAnimation();

  @override
  AnimFrame<MorphNode> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b) {
    final m = MorphNode(begin: a, end: b);
    return AnimFrame(spec, a, b, m, m, coordTransposed: coordTransposed);
  }

  @override
  void applyAnim(AnimFrame<MorphNode> frame, double t) {
    if (t >= 1) {
      frame.endShape.morphState = null;
      return;
    }
    final path = frame.end.lerp(t);
    if (path == null) {
      frame.endShape.morphState = null;
      return;
    }

    final beginStyle = frame.beginStyle;
    final endStyle = frame.endStyle;

    PaintStyle? style;
    double fillOpacity = 1;
    double strokeOpacity = 1;
    if (beginStyle != null || endStyle != null) {
      final resolvedBeginStyle = frame.beginShape.morphStyle(beginStyle ?? endStyle!);
      final resolvedEndStyle = frame.endShape.morphStyle(endStyle ?? beginStyle!);
      style = PaintStyle.lerp(resolvedBeginStyle, resolvedEndStyle, t);
    } else {
      fillOpacity = lerpDouble(
        frame.beginShape.supportsMorphFill ? 1 : 0,
        frame.endShape.supportsMorphFill ? 1 : 0,
        t,
      )!;
      strokeOpacity = lerpDouble(
        frame.beginShape.supportsMorphStroke ? 1 : 0,
        frame.endShape.supportsMorphStroke ? 1 : 0,
        t,
      )!;
    }
    frame.endShape.morphState = MorphState(
      path: path,
      style: style,
      fillOpacity: fillOpacity,
      strokeOpacity: strokeOpacity,
    );
  }
}

/// 图形形变插值状态。
/// 保存起止图形以及必要时构建出的路径形变器。
final class MorphNode {
  /// 形变起始图形。
  final Shape begin;

  /// 形变目标图形。
  final Shape end;

  late Path? Function(double) _interpolate;
  int _beginVersion = -1;
  int _endVersion = -1;

  MorphNode({required this.begin, required this.end}) {
    _prepare();
  }

  void _prepare() {
    _beginVersion = begin.geometryVersion;
    _endVersion = end.geometryVersion;
    if (begin.runtimeType == end.runtimeType) {
      _interpolate = begin.prepareLerp(end);
    } else {
      final morph = begin.preparePathMorph(end);
      _interpolate = (t) => morph?.lerp(t);
    }
  }

  Path? lerp(double t) {
    if (!begin.supportsPathMorph || !end.supportsPathMorph) return null;
    if (_beginVersion != begin.geometryVersion || _endVersion != end.geometryVersion) _prepare();
    return _interpolate(t);
  }
}
