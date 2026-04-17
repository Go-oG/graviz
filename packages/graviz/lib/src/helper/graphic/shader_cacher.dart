import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

final shaderCacher = ShaderCacher._();

final class ShaderCacher {
  ShaderCacher._();

  final Map<_GradientParam, ProxyShader> _shaderMap = {};

  ProxyShader get(Rect area, Gradient gradient) {
    final p = _GradientParam(area, gradient);
    final v = _shaderMap[p];
    if (v != null) {
      v._refCount += 1;
      return v;
    }
    final nv = ProxyShader._(gradient.createShader(area), p);
    _shaderMap[p] = nv;
    return nv;
  }

  void _recycle(ProxyShader shader) {
    final v = _shaderMap[shader._param];
    if (v != null && v == shader) {
      _shaderMap.remove(shader._param);
    }
  }
}

final class ProxyShader {
  final ui.Shader shader;
  final _GradientParam _param;
  int _refCount = 0;

  ProxyShader._(this.shader, this._param) {
    _refCount = 1;
  }

  void recycle() {
    _refCount -= 1;
    if (_refCount <= 0) {
      _refCount = 0;
      shader.dispose();
      shaderCacher._recycle(this);
    }
  }

  bool needRebuild(Rect rect, Gradient g) {
    return rect != _param.rect || g != _param.gradient;
  }
}

final class _GradientParam {
  final Rect rect;
  final Gradient gradient;

  const _GradientParam(this.rect, this.gradient);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is _GradientParam && rect == other.rect && gradient == other.gradient;

  @override
  int get hashCode => Object.hash(rect, gradient);
}
