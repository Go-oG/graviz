import '../../../model/base.dart';
import 'link.dart' as e0;
import 'link_annotation.dart' as e2;
import 'link_shape.dart' as e1;

// TODO 实现有问题 有些Shape没提供
final linkGroup = ExampleGroup("连接图", [
  e0.linkExample,
  e1.linkShapeExample,
  e2.linkAnnotationExample,
]);
