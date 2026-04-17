import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class MeasureSize extends SingleChildRenderObjectWidget {
  final ValueChanged<Size> onChange;
  final bool Function(Object? token)? isActive;
  final Object? token;

  const MeasureSize({super.key, required this.onChange, this.isActive, this.token, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) {
    return MeasureSizeRenderObject(onChange, isActive, token);
  }

  @override
  void updateRenderObject(BuildContext context, covariant MeasureSizeRenderObject renderObject) {
    renderObject.onChange = onChange;
    renderObject.isActive = isActive;
    renderObject.updateToken(token);
  }
}

class MeasureSizeRenderObject extends RenderProxyBox {
  ValueChanged<Size> onChange;
  bool Function(Object? token)? isActive;
  Object? _token;
  Size? _oldSize;
  Object _generation = Object();

  MeasureSizeRenderObject(this.onChange, this.isActive, this._token);

  Object? get token => _token;

  void updateToken(Object? value) {
    if (_token == value) {
      return;
    }
    _token = value;
    _oldSize = null;
    _generation = Object();
    markNeedsLayout();
  }

  @override
  void detach() {
    _oldSize = null;
    _generation = Object();
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    final newSize = child?.size ?? Size.zero;
    if (_oldSize == newSize) {
      return;
    }
    _oldSize = newSize;
    final generation = Object();
    _generation = generation;
    final capturedToken = _token;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!attached || !identical(generation, _generation) || !(isActive?.call(capturedToken) ?? true)) {
        return;
      }
      onChange(newSize);
    });
  }
}
