import 'package:equatable/equatable.dart';
import 'package:graviz/graviz.dart';

///=====================动画============================
abstract class AnimationTransform<T> extends Equatable {
  const AnimationTransform();

  AnimFrame<T> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b);

  void applyAnim(AnimFrame<T> frame, double t);

  @override
  List<Object?> get props => [];
}

final class AnimFrame<T> {
  final bool coordTransposed;
  final AnimData spec;
  final Shape beginShape;
  final Shape endShape;
  final T begin;
  final T end;
  final PaintStyle? beginStyle;
  final PaintStyle? endStyle;

  const AnimFrame(
    this.spec,
    this.beginShape,
    this.endShape,
    this.begin,
    this.end, {
    required this.coordTransposed,
    this.beginStyle,
    this.endStyle,
  });

  AnimFrame<T> withStyles(PaintStyle beginStyle, PaintStyle endStyle) {
    return AnimFrame(
      spec,
      beginShape,
      endShape,
      begin,
      end,
      beginStyle: beginStyle,
      endStyle: endStyle,
      coordTransposed: coordTransposed,
    );
  }
}

/// 无动画转换
/// 保持动画帧接口但不对图形做任何插值修改
final class NoAnimation extends AnimationTransform<Object> {
  const NoAnimation();

  @override
  void applyAnim(AnimFrame<Object> frame, double t) {}

  @override
  AnimFrame<Object> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b) =>
      AnimFrame(spec, a, b, 0, 0, coordTransposed: coordTransposed);
}
