import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 线宽动画转换。
/// 在动画期间临时设置路径线宽，并在动画结束后恢复默认线宽。
final class LineWidthAnimation extends AnimationTransform<double> {
  /// 动画开始时的线宽。
  final double begin;

  /// 动画结束时的线宽。
  final double end;

  const LineWidthAnimation(this.begin, this.end);

  @override
  void applyAnim(AnimFrame<double> frame, double t) {
    if (t >= 1) {
      frame.endShape.pathWidth = null;
      return;
    }
    frame.endShape.pathWidth = lerpDouble(frame.begin, frame.end, t)!;
  }

  @override
  AnimFrame<double> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b) =>
      AnimFrame(spec, a, b, begin, end, coordTransposed: coordTransposed);

  @override
  List<Object?> get props => [begin, end];
}

/// 路径绘制入场动画转换
/// 通过 dash 数组插值模拟路径逐渐绘制出来的效果
final class PathInAnimation extends AnimationTransform<List<double>> {
  const PathInAnimation();

  @override
  void applyAnim(AnimFrame<List<double>> frame, double t) {
    if (t >= 1) {
      frame.endShape.dash = frame.end;
      frame.endShape.rebuild();
      return;
    }
    final shape = frame.endShape;
    final startDash = frame.begin;
    final endDash = frame.end;
    if (endDash.isEmpty) {
      final list = startDash.map((e) => lerpDouble(e, 0, t)!).toList();
      shape.dash = list;
    } else {
      shape.dash = List<double>.generate(
        endDash.length,
        (i) => lerpDouble(startDash[i], endDash[i], t)!,
      );
    }
    shape.rebuild();
  }

  @override
  AnimFrame<List<double>> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b) {
    final end = b.dash;
    if (end.isEmpty) {
      return AnimFrame(spec, a, b, [5, 0], end, coordTransposed: coordTransposed);
    } else {
      final list = end.map((e) => e * 2).toList();
      return AnimFrame(spec, a, b, list, end, coordTransposed: coordTransposed);
    }
  }
}

/// 路径增长动画转换。
/// 通过 animationT 从 0 到 1 控制路径绘制进度
final class PathGrowAnimation extends AnimationTransform<double> {
  const PathGrowAnimation();

  @override
  void applyAnim(AnimFrame<double> frame, double t) {
    final shape = frame.endShape;
    if (t >= 1) {
      shape.animationT = null;
    } else {
      shape.animationT = t;
    }
  }

  @override
  AnimFrame<double> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b) =>
      AnimFrame(spec, a, b, 0, 1, coordTransposed: coordTransposed);
}
