import 'package:graviz/graviz.dart';

/// 标签旋转转换。
/// 将所有标签统一设置为指定旋转角度。
class RotateLabelTransform extends LabelTransform {
  final Angle angle;

  const RotateLabelTransform({this.angle = Angle.zero});

  @override
  List<Object?> get props => [angle];

  @override
  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport) {
    for (final label in labelsOf(elements)) {
      label
        ..rotate = angle
        ..update(style: label.labelStyle.copyWith(rotate: angle));
    }
  }
}
