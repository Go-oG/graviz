import 'package:flutter/animation.dart' as an;
import 'package:graviz/graviz.dart';

///================动画相关的======================

AnimationSpec animationSpec({
  AnimationTransform enter = const FadeInAnimation(),
  int enterDuration = 1000,
  int enterDelay = 0,
  an.Curve enterCurve = an.Curves.linear,

  AnimationTransform update = const MorphAnimation(),
  int updateDuration = 1000,
  int updateDelay = 0,
  an.Curve updateCurve = an.Curves.linear,

  AnimationTransform exit = const FadeOutAnimation(),
  int exitDuration = 1000,
  int exitDelay = 0,
  an.Curve exitCurve = an.Curves.linear,
}) {
  return AnimationSpec(
    enter: AnimData(
      animation: enter,
      duration: Duration(milliseconds: enterDuration),
      delay: Duration(milliseconds: enterDelay),
      curve: enterCurve,
    ),
    update: AnimData(
      animation: update,
      duration: Duration(milliseconds: updateDuration),
      delay: Duration(milliseconds: updateDelay),
      curve: updateCurve,
    ),
    exit: AnimData(
      animation: exit,
      duration: Duration(milliseconds: exitDuration),
      delay: Duration(milliseconds: exitDelay),
      curve: exitCurve,
    ),
  );
}
