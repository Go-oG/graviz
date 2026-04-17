import 'dart:async';
import 'dart:collection';
import 'dart:ui';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

/// Mark 转换后置阶段可读取的上下文快照
class TransformScope {
  final Context context;
  final UnmodifiableSetView<Mark> requestedMarks;
  final UnmodifiableMapView<Mark, DataFrame> frames;

  TransformScope({required this.context, required Set<Mark> requestedMarks, required Map<Mark, DataFrame> frames})
    : requestedMarks = UnmodifiableSetView(requestedMarks),
      frames = UnmodifiableMapView(frames);

  DataFrame? frameOf(Mark mark) => frames[mark];

  String? scaleKeyOf(Mark mark, Dim dim) {
    final encoder = context.encodeManager.get(mark, dim);
    if (encoder == null) {
      return null;
    }
    return context.scaleManager.keyOf(ScaleBinding(mark: mark, encoder: encoder));
  }
}

abstract class MarkTransform extends Equatable {
  const MarkTransform();

  @override
  List<Object?> get props => [];

  Set<Dim> get dataDimSets;

  ///是否需要执行布局后转换
  bool get postLayoutEnabled => false;

  ///原始数据阶段：在转换为Mark之前最后触发
  FutureOr<List<DataRow>> onPreBuild(Context context, Mark mark, List<DataRow> input) => input;

  ///Scale已创建，可对其进行调整或返回新的Scale
  Map<Encoder, Scale> onAdjustScales(Context context, Mark mark, List<Datum> input, Map<Encoder, Scale> scales) {
    return scales;
  }

  ///所有通道映射完成后的最终修正
  ///返回的列表允许后续外部继续持有和修改
  FutureOr<List<Datum>> onPostScaled(Context context, Mark mark, List<Datum> input, TransformScope scope) => input;

  /// 所有 mark 的后置转换执行后触发
  /// 跨 mark 转换可在这里统一处理并返回受影响的 mark
  FutureOr<Iterable<Mark>> onPostScaledComplete(TransformScope scope, Mark mark) => const [];

  ///Mark 完成布局参数计算后、构建 Shape 前触发
  FutureOr<void> onPostLayout(MarkView view, LayoutReason reason, List<MarkLayoutItem> items) {}

  @protected
  Iterable<Object?> rowDimValues(DataRow row, Dim dim) {
    if (dim.isXPos) {
      return row.resolvePosValues(true);
    }
    if (dim.isYPos) {
      return row.resolvePosValues(false);
    }
    final value = row.get(dim);
    if (value != null) {
      return flattenList(value);
    }
    return const [];
  }

  @protected
  Map<Object, List<Datum>> groupMarksByChannel(List<Datum> datumList, Dim channel) {
    final result = <Object, List<Datum>>{};
    for (final datum in datumList) {
      for (final value in rowDimValues(datum.rowData, channel)) {
        if (value == null) {
          continue;
        }
        result.putIfAbsent(value, () => <Datum>[]).add(datum);
      }
    }
    return result;
  }
}

///布局后转换使用的元素位置和边界
final class MarkLayoutItem {
  final Boundary originBoundary;

  Offset layoutOffset = Offset.zero;

  MarkLayoutItem({required this.originBoundary});

  Offset get originPosition => originBoundary.boxCenter;

  Offset get position => originPosition + layoutOffset;

  set position(Offset value) => layoutOffset = value - originPosition;

  Boundary get boundary => originBoundary.translate(layoutOffset.dx, layoutOffset.dy);

  void translate(Offset offset) => layoutOffset += offset;
}

final class DebugTransform extends MarkTransform {
  @override
  Set<Dim> get dataDimSets => const {};

  @override
  FutureOr<List<DataRow>> onPreBuild(Context context, Mark<dynamic> mark, List<DataRow> input) {
    StringBuffer buffer = StringBuffer("onPreBuild()\n");
    for (var item in input) {
      buffer.write("${item.toString()}\n");
    }
    logI(buffer.toString());
    return super.onPreBuild(context, mark, input);
  }

  @override
  Map<Encoder, Scale> onAdjustScales(Context context, Mark mark, List<Datum> input, Map<Encoder, Scale> scales) {
    StringBuffer buffer = StringBuffer("onAdjustScales()\n");
    for (var item in input) {
      buffer.write("Mark:${item.toString()}\nDataRow:${item.toString()}\n");
    }
    logI(buffer.toString());
    return super.onAdjustScales(context, mark, input, scales);
  }

  @override
  FutureOr<List<Datum>> onPostScaled(Context context, Mark mark, List<Datum> input, TransformScope scope) {
    StringBuffer buffer = StringBuffer("onPostScaled()\n");
    for (var item in input) {
      buffer.write("Mark:${item.toString()}\nDataRow:${item.toString()}\n");
    }
    logI(buffer.toString());
    return super.onPostScaled(context, mark, input, scope);
  }
}
