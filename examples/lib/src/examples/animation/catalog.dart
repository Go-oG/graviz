import '../../model/base.dart';
import 'group/catalog.dart';
import 'keyframe/catalog.dart';
import 'lottie/lottie.dart';
import 'transition/catalog.dart';

final animationCatalog = ExampleCatalog('动画与叙事', [
  transformGroup,
  groupAnimationGroup,
  keyframeGroup,
  ExampleGroup('Lottie 动画', [LottieAnimations.lottie()]),
]);
