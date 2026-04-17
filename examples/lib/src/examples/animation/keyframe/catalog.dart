import '../../../model/base.dart';
import 'facet_keyframe.dart';
import 'interval_keyframe.dart';
import 'point_keyframe.dart';
import 'stocks_keyframe.dart';

final keyframeGroup = ExampleGroup('关键帧', [
  intervalKeyframeExample,
  pointKeyframeExample,
  facetKeyframeExample,
  stocksKeyframeExample,
]);
