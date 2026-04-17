import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

/// 标签布局调整基类
/// 接收原始Element集合，操作[MarkElement.labels]集合,调整位置控制其是否显示
abstract class LabelTransform extends Equatable {
  const LabelTransform();

  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport);

  @override
  List<Object?> get props => [];

  @protected
  Iterable<Text2> labelsOf(Iterable<MarkElement> elements) sync* {
    for (final element in elements) {
      yield* element.labels;
    }
  }

  @protected
  Iterable<Text2> visibleLabelsOf(Iterable<MarkElement> elements) {
    return labelsOf(elements).where((label) {
      final bounds = label.labelBounds;
      return bounds.isFinite && !bounds.isEmpty;
    });
  }

  @protected
  RTree<Text2> labelTree() => RTree((e) => e.labelBounds);
}

final class NoLabelTransform extends LabelTransform {
  @override
  void transform(MarkView<Mark<dynamic>> view, Iterable<MarkElement> elements, Boundary viewport) {}
}
