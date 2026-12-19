import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart' hide Element;

class DataLabel {
  final LabelFormater? text;
  final LabelSelector selector;
  final Fun2<MarkElement, Offset> offset;
  final Fun2<MarkElement, LabelStyle>? style;
  final Fun2<MarkElement, LabelPosition>? position;

  /// 是否忽略视口窗口裁剪对标签的影响
  /// 为 true 时绘制标签不进行视口裁剪判断
  final bool ignoreViewportClip;

  ///标签变换定义
  ///可用于防重叠和旋转相关
  final LabelTransform? transform;

  /// 当前视口最多绘制的标签元素数，空值表示不限制
  final int? maxVisibleCount;

  /// 缩放比例低于此值时隐藏标签
  final double minVisibleScale;

  ///标签线样式
  final PaintStyle? labelLine;

  final bool labelEmit;

  const DataLabel({
    this.text,
    this.ignoreViewportClip = false,
    this.maxVisibleCount,
    this.minVisibleScale = 0,
    this.style,
    this.labelLine,
    this.labelEmit = true,
    this.transform,
    this.selector = const LabelSelector(requiresFullSet: false),
    this.offset = _DataLabelConstant.zeroOffset,
    this.position,
  }) : assert(maxVisibleCount == null || maxVisibleCount >= 0),
       assert(minVisibleScale >= 0);

  factory DataLabel.of({
    required Dim dim,
    bool ignoreViewportClip = false,
    int? maxVisibleCount,
    double minVisibleScale = 0,
    Fun2<Object, String>? formater,
    PaintStyle? labelLine,
    bool labelEmit = true,
    LabelTransform? transform,
    LabelSelector selector = const LabelSelector(requiresFullSet: false),
    Fun2<MarkElement, LabelStyle>? style,
    Fun2<MarkElement, Offset> offset = _DataLabelConstant.zeroOffset,
    Fun2<MarkElement, LabelPosition> position = _DataLabelConstant.topPosition,
  }) {
    return DataLabel(
      ignoreViewportClip: ignoreViewportClip,
      maxVisibleCount: maxVisibleCount,
      minVisibleScale: minVisibleScale,
      text: (e) => LabelFormatters.ofDim(e, dim),
      selector: selector,
      style: style,
      offset: offset,
      labelLine: labelLine,
      labelEmit: labelEmit,
      transform: transform,
      position: position,
    );
  }

  static DataLabel fixed<D>({
    LabelPosition? position,
    LabelStyle? style,
    Offset offset = Offset.zero,
    PaintStyle? labelLine,
    LabelTransform? transform,
    LabelSelector selector = const LabelSelector(requiresFullSet: false),
    String? Function(D datum)? formatter,
    Dim? dim,
    bool ignoreViewportClip = false,
    int? maxVisibleCount,
    double minVisibleScale = 0,
    bool labelEmit = true,
  }) {
    LabelFormater? textResolver;
    if (formatter != null) {
      textResolver = (element) {
        if (element is! LeafElement) return null;
        final origin = element.datum.origin;
        if (origin is! D) return null;
        final value = formatter(origin);
        if (value == null || value.isEmpty) return null;
        return LabelData([LabelItem(value)]);
      };
    } else if (dim != null) {
      textResolver = (element) => LabelFormatters.ofDim(element, dim);
    }

    return DataLabel(
      text: textResolver,
      ignoreViewportClip: ignoreViewportClip,
      maxVisibleCount: maxVisibleCount,
      minVisibleScale: minVisibleScale,
      style: style == null ? null : (_) => style,
      labelLine: labelLine,
      labelEmit: labelEmit,
      transform: transform,
      selector: selector,
      offset: offset == Offset.zero ? _DataLabelConstant.zeroOffset : (_) => offset,
      position: position == null ? null : (_) => position,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is DataLabel &&
            runtimeType == other.runtimeType &&
            maxVisibleCount == other.maxVisibleCount &&
            minVisibleScale == other.minVisibleScale &&
            ignoreViewportClip == other.ignoreViewportClip &&
            text == other.text &&
            selector == other.selector &&
            offset == other.offset &&
            style == other.style &&
            labelLine == other.labelLine &&
            labelEmit == other.labelEmit &&
            transform == other.transform &&
            position == other.position;
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      maxVisibleCount,
      minVisibleScale,
      ignoreViewportClip,
      text,
      selector,
      offset,
      style,
      labelLine,
      labelEmit,
      transform,
      position,
    );
  }

  LabelStyle resolveStyle(MarkElement element) {
    if (style != null) {
      return style!(element);
    }
    return element.context.option.theme.labelStyle;
  }
}

abstract final class _DataLabelConstant {
  static Offset zeroOffset(MarkElement ele) {
    return Offset.zero;
  }

  static LabelPosition topPosition(MarkElement ele) {
    return LabelPosition.top;
  }
}
