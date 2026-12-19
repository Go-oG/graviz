import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import 'src/config.dart';
import 'src/venn_layout.dart';

export 'src/config.dart';
export 'src/model.dart' show VennPoint, VennCircle, VennArc;
export 'src/venn_layout.dart' hide Venn;

/// 创建韦恩图 ShapeMark，在布局阶段读取实际绘图区尺寸并计算区域
/// 绘图区尺寸变化时自动重新布局，padding 使用像素单位
/// 形状和位置编码由布局管理，可通过 shapeBuilder 和坐标 getter 自定义
/// 未提供标签编码时使用集合名称，传入 label 后显示标签
ShapeMark<VennData> vennMark({
  required Iterable<VennData> data,
  double padding = 16,
  VennConfig? config,
  List<Encoder<VennData>> encoders = const [],
  Fun3<VennData, int, Num>? xGetter,
  Fun3<VennData, int, Num>? yGetter,
  String? coordId,
  StyleType expectedStyleType = StyleType.fill,
  String? id,
  List<double> dash = const [],
  List<MarkTransform>? transforms,
  Tooltip? tooltip,
  AnimationSpec? animation,
  Color? backgroundColor,
  bool clip = true,
  DataLabel? label,
  LineStyle lineStyle = const NormalLineStyle(),
  bool tileCache = true,
  ShapeBuilder? shapeBuilder,
  StateResolver stateResolver = StateResolvers.defaultResolver,
  MarkLayout? layoutTransform,
}) {
  final codeList = List<Encoder<VennData>>.from(encoders);
  codeList.removeWhere((e) => e.dim == Dim.shape || e.dim.isPosDim);
  if (!codeList.any((e) => e.dim == Dim.label)) {
    codeList.add(
      Encoder.of(dim: Dim.label, accessor: (data, _) => data.sets.join(' ∩ ')),
    );
  }
  return ShapeMark<VennData>(
    dataProvider: ConstDataProvider(List.of(data)),
    encoders: codeList,
    xFun: xGetter,
    yFun: yGetter,
    coordId: coordId,
    expectedStyleType: expectedStyleType,
    id: id,
    dash: dash,
    transforms: transforms,
    tooltip: tooltip,
    animation: animation,
    backgroundColor: backgroundColor,
    clip: clip,
    label: label,
    lineStyle: lineStyle,
    tileCache: tileCache,
    shapeBuilder: shapeBuilder,
    stateResolver: stateResolver,
    layoutTransform:
        layoutTransform ??
        VennMarkLayout(config ?? VennConfig(), padding: padding),
  );
}

/// 将布局区域交给 ShapeMark 渲染，标记位置对应区域包围盒中心
/// 区域尺寸沿用布局结果，不受宽高编码影响
class VennShapeSpec extends ShapeSpec {
  final VennResult result;

  const VennShapeSpec(this.result) : super('venn');

  @override
  Shape build(MarkView view, ShapeDesc desc) {
    final shape = VennShape(
      result,
      center: desc.boundary.boxCenter,
      dash: desc.dash,
    );
    if (shape.boundary.asRect.isEmpty) {
      return EmptyShape();
    }
    return shape;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VennShapeSpec && result == other.result;

  @override
  int get hashCode => Object.hash(name, result);
}

/// 使用交集路径绘制和命中检测，中心标签采用布局计算的位置
class VennShape extends BaseShape {
  late final Path _path;
  late final Offset _textCenter;

  VennShape(VennResult result, {Offset? center, super.dash}) {
    final path = result.toPath();
    final bounds = path.getBounds();
    final offset = center == null ? Offset.zero : center - bounds.center;
    _path = path.shift(offset);
    _textCenter =
        (result.textCenter.disjoint
            ? bounds.center
            : Offset(result.textCenter.x, result.textCenter.y)) +
        offset;
  }

  @override
  bool get isClosedShape => true;

  @override
  bool get isSimpleShape => false;

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) =>
      _path.contains(point);

  @override
  Boundary onBoundary() => RectBoundary.fromRect(_path.getBounds());

  @override
  List<Curve?> onBuildSegments() => const [];

  @override
  Path getPath() => _path;

  @override
  void onDrawArea(Canvas2 canvas, Paint paint) => canvas.drawPath(_path, paint);

  @override
  void onDrawStroke(Canvas2 canvas, Paint paint) =>
      canvas.drawPath(_path, paint);

  @override
  LabelResult labelPosition(LabelPosition pos) {
    if (pos == LabelPosition.center ||
        pos == LabelPosition.inside ||
        pos == LabelPosition.follow) {
      final origin = transformOrigin ?? boundary.boxCenter;
      return LabelResult(
        Offset(
          origin.dx + (_textCenter.dx - origin.dx) * scaleX,
          origin.dy + (_textCenter.dy - origin.dy) * scaleY,
        ),
        Alignment.center,
      );
    }
    return super.labelPosition(pos);
  }
}

/// 根据 ShapeMark 实际绘图区尺寸计算韦恩图区域
class VennMarkLayout extends StaticMarkLayout {
  final VennConfig config;
  final double padding;

  const VennMarkLayout(this.config, {this.padding = 16});

  @override
  void layout(CoreMarkView view, List<MarkElement> elements) {
    final mark = view.mark as ShapeMark<VennData>;
    if (view.width <= padding * 2 || view.height <= padding * 2) {
      for (final element in elements) {
        element.clearAttr();
      }
      return;
    }
    final results = VennLayout(
      config,
    ).layout(mark.dataProvider.value, view.width, view.height, padding);
    final resultByData = {for (final result in results) result.data: result};
    for (final element in elements) {
      if (element is! LeafElement) {
        continue;
      }
      final result = resultByData[element.datum.origin];
      if (result == null) {
        element.clearAttr();
        continue;
      }
      final bounds = result.bounds;
      final index = element.datum.index;
      element.attr = _VennLayoutAttr(result)
        ..x =
            mark.xFun?.call(result.data, index).resolve(view.width) ??
            bounds.center.dx
        ..y =
            mark.yFun?.call(result.data, index).resolve(view.height) ??
            bounds.center.dy
        ..width = bounds.width
        ..height = bounds.height;
    }
  }
}

class _VennLayoutAttr extends ShapeLayoutAttr {
  final VennResult result;

  _VennLayoutAttr(this.result);

  @override
  FutureOr<Shape> toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) {
    return super.toShape(view, element, VennShapeSpec(result), lineStyle, dash);
  }
}
