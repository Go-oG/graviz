import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

mixin ShapeBaseAttrMixin {
  double _alpha = 1;
  Angle _rotation = Angle.zero;
  double _translateX = 0;
  double _translateY = 0;
  Offset? _transformOrigin;

  double _scaleX = 1;
  double _scaleY = 1;

  StyleFilter? _fillStyleFilter;
  StyleFilter? _strokeStyleFilter;

  double? _animationT;
  double? _pathWidth;

  ///用于保存动画的渲染状态
  MorphState? morphState;

  ///动画中边界
  Boundary? _clipBox;

  @protected
  void onMorphBoundsChanged() {}

  Angle get rotation => _rotation;

  set rotation(Angle value) {
    if (_rotation == value) return;
    _rotation = value;
    onMorphBoundsChanged();
  }

  double get translateX => _translateX;

  set translateX(double value) {
    if (_translateX == value) return;
    _translateX = value;
    onMorphBoundsChanged();
  }

  double get translateY => _translateY;

  set translateY(double value) {
    if (_translateY == value) return;
    _translateY = value;
    onMorphBoundsChanged();
  }

  Offset? get transformOrigin => _transformOrigin;

  set transformOrigin(Offset? value) {
    if (_transformOrigin == value) return;
    _transformOrigin = value;
    onMorphBoundsChanged();
  }

  StyleFilter? get fillStyleFilter => _fillStyleFilter;

  set fillStyleFilter(StyleFilter? value) {
    if (identical(_fillStyleFilter, value)) return;
    _fillStyleFilter = value;
    onMorphBoundsChanged();
  }

  StyleFilter? get strokeStyleFilter => _strokeStyleFilter;

  set strokeStyleFilter(StyleFilter? value) {
    if (identical(_strokeStyleFilter, value)) return;
    _strokeStyleFilter = value;
    onMorphBoundsChanged();
  }

  Boundary? get clipBox => _clipBox;

  set clipBox(Boundary? value) {
    if (identical(_clipBox, value)) return;
    _clipBox = value;
    onMorphBoundsChanged();
  }

  double get alpha => _alpha;

  set alpha(double v) => _alpha = v.clamp(0.0, 1.0);

  double get scaleX => _scaleX;

  set scaleX(double v) {
    final value = v.clamp(0.01, double.infinity);
    if (_scaleX == value) return;
    _scaleX = value;
    onMorphBoundsChanged();
  }

  double get scaleY => _scaleY;

  set scaleY(double v) {
    final value = v.clamp(0.01, double.infinity);
    if (_scaleY == value) return;
    _scaleY = value;
    onMorphBoundsChanged();
  }

  set scale(double v) => setScale(v);

  void setScale(double scaleX, [double? scaleY]) {
    this.scaleX = scaleX;
    this.scaleY = scaleY ?? scaleX;
  }

  void setStyleFilter(StyleFilter? fillFilter, [StyleFilter? strokeFiler]) {
    fillStyleFilter = fillFilter;
    strokeStyleFilter = strokeFiler ?? fillFilter;
  }

  double? get animationT => _animationT;

  set animationT(double? v) {
    if (v == null) {
      _animationT = null;
      return;
    }
    _animationT = v.clamp(0.0, 1.0);
  }

  double? get pathWidth => _pathWidth;

  set pathWidth(double? v) {
    final value = v?.clamp(0.0, double.infinity);
    if (_pathWidth == value) return;
    _pathWidth = value;
    onMorphBoundsChanged();
  }
}

mixin ShaderCacheMixin implements Disposable {
  ProxyShader? _fillShader;
  ProxyShader? _strokeShader;

  Shader? getFillShader(PaintStyle style, Rect r) {
    final g = style.fillGradient;
    if (g == null) {
      _fillShader?.recycle();
      _fillShader = null;
      return null;
    }
    final sm = _fillShader;
    if (sm == null || sm.needRebuild(r, g)) {
      sm?.recycle();
      _fillShader = shaderCacher.get(r, g);
    }
    return _fillShader?.shader;
  }

  Shader? getStrokeShader(PaintStyle style, Rect r) {
    final g = style.strokeGradient;
    if (g == null) {
      _strokeShader?.recycle();
      _strokeShader = null;
      return null;
    }

    final sm = _strokeShader;
    if (sm == null || sm.needRebuild(r, g)) {
      sm?.recycle();
      _strokeShader = shaderCacher.get(r, g);
    }
    return _strokeShader?.shader;
  }

  @override
  void dispose() {
    _fillShader?.recycle();
    _fillShader = null;
    _strokeShader?.recycle();
    _strokeShader = null;
  }

}

mixin ShapeMixin on Shape {
  Boundary? _box;
  List<Curve?>? _segList;

  @override
  Boundary get boundary {
    if (_box != null) {
      return _box!;
    }
    _box = onBoundary();
    return _box!;
  }

  Boundary onBoundary();

  @override
  List<Curve?> get segments {
    _segList ??= onBuildSegments();
    return _segList!;
  }

  List<Curve?> onBuildSegments();

  void clearSegment() {
    _segList = null;
    pathVar.clear();
  }

  void clearCache() {
    _box = null;
    clearSegment();
  }

  @override
  void rebuild() {
    clearCache();
    super.rebuild();
  }
}

mixin CombineShapeMixin {
  @protected
  final RTree<Shape> segTree = RTree((e) => e.boundary.asRect);

  void addSegments(List<Shape> segment) {
    segTree.addAll(segment);
  }

  void clear() {
    segTree.clear();
  }
}