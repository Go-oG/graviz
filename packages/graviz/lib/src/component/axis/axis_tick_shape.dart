import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:quiver/collection.dart';

class AxisTickShape extends AxisShape<ScaleData> {
  AxisTickInfo _tickInfo;
  AxisTickInfo get tickInfo => _tickInfo;

  Offset start;
  Offset end;
  List<Pair<Offset, Offset>>? microTick;

  bool removing = false;
  int version = 0;

  List<Pair<Offset, Offset>>? _microTickBuffer;

  Object get diffKey => tickInfo;

  AxisTickShape(AxisTickInfo tickInfo, this.start, this.end, {required super.value, this.microTick, super.style})
    : _tickInfo = tickInfo;

  /// 自定义变换和几何元数据一致时复用标准刻度
  bool canReuse(AxisTickShape target) {
    return runtimeType == AxisTickShape &&
        target.runtimeType == AxisTickShape &&
        value == target.value &&
        listsEqual(dash, target.dash) &&
        shaderRect == target.shaderRect &&
        rotation == target.rotation &&
        translateX == target.translateX &&
        translateY == target.translateY &&
        transformOrigin == target.transformOrigin &&
        scaleX == target.scaleX &&
        scaleY == target.scaleY &&
        fillStyleFilter == target.fillStyleFilter &&
        strokeStyleFilter == target.strokeStyleFilter &&
        clipBox == target.clipBox &&
        animationT == target.animationT &&
        pathWidth == target.pathWidth &&
        morphState == target.morphState;
  }

  /// 更新刻度目标状态，动画起点由缓冲区提前保存
  void reuse(AxisTickShape target) {
    assert(canReuse(target));
    final geometryChanged = !equals(target);
    _tickInfo = target.tickInfo;
    start = target.start;
    end = target.end;
    microTick = target.microTick;
    style = target.style;
    alpha = target.alpha;
    removing = target.removing;
    version = target.version;
    if (geometryChanged) rebuild();
  }

  /// 次刻度绘制缓冲区与动画快照独立，避免逐帧分配列表
  List<Pair<Offset, Offset>> microTickBuffer(int length) {
    final buffer = _microTickBuffer;
    if (buffer != null && buffer.length == length) return buffer;
    return _microTickBuffer = List.filled(length, const Pair(Offset.zero, Offset.zero));
  }

  static void mergeDraw(List<AxisTickShape> shapeList, Canvas2 canvas, PaintStyle style) {
    for (final shape in shapeList) {
      shape.draw(canvas, null, style);
    }
  }

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, _) {
    final paint = style.asPaint(true);
    canvas.drawLine(start, end, paint);
    final micro = microTick;
    if (micro == null) {
      return;
    }
    for (final tick in micro) {
      canvas.drawLine(tick.first, tick.second, paint);
    }
  }

  bool equals(AxisTickShape target) {
    if (start != target.start || end != target.end) {
      return false;
    }
    final aMicro = microTick;
    final bMicro = target.microTick;
    if (aMicro == null || bMicro == null) {
      return aMicro == bMicro;
    }
    if (aMicro.length != bMicro.length) {
      return false;
    }
    for (var i = 0; i < aMicro.length; i++) {
      if (aMicro[i] != bMicro[i]) {
        return false;
      }
    }
    return true;
  }

  AxisTickFrame pickSnap() {
    return AxisTickFrame(start: start, end: end, micro: microTick?.toList(growable: false), alpha: alpha);
  }
}
