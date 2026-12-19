import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart' hide Element;
import 'package:graviz/graviz.dart' hide Curve;

class Tooltip extends Equatable {
  final String? title;
  final TooltipItemSpec? item;

  /// 是否将 tooltip 限制在图表区域内 默认为true
  final bool confine;

  /// Tooltip 相对锚点的间距
  final Offset gap;
  final double minWidth;
  final double maxWidth;
  final double maxHeight;

  /// Tooltip 约束在父区域内时预留的边距
  final EdgeInsets boundaryMargin;

  /// 固定位置，不跟随鼠标
  /// 约定为 `[x, y]`，通过 Num.resolve(parentDimension) 解析
  final List<Num>? fixPosition;

  /// 提示框浮层的移动动画过渡时间
  /// 设置为 <= 0 时会紧跟鼠标移动
  final Duration transitionDuration;
  final Curve curve;

  final EdgeInsets padding;
  final BoxDecoration decoration;

  final TextStyle? titleStyle;
  final TextStyle? itemTitleStyle;
  final TextStyle? itemDescStyle;

  final TooltipOrder order;
  final Fun3<TooltipItem, int, Widget>? itemBuilder;

  const Tooltip({
    this.title,
    this.item,
    this.confine = true,
    this.transitionDuration = const Duration(milliseconds: 400),
    this.curve = Curves.fastEaseInToSlowEaseOut,
    this.minWidth = 160,
    this.maxWidth = 360,
    this.maxHeight = 600,
    this.gap = const Offset(12, 12),
    this.boundaryMargin = const EdgeInsets.all(0),
    this.fixPosition,
    this.padding = const EdgeInsets.all(5),
    this.titleStyle,
    this.itemTitleStyle,
    this.itemDescStyle,
    this.decoration = const BoxDecoration(
      color: Color(0xFFFFFFFF),
      borderRadius: BorderRadius.all(Radius.circular(8)),
      boxShadow: [BoxShadow(color: Color(0xFFDDDDDD), blurRadius: 8, blurStyle: BlurStyle.solid)],
    ),
    this.order = TooltipOrder.markAsc,
    this.itemBuilder,
  });

  @override
  List<Object?> get props => [
    title,
    item,
    confine,
    transitionDuration,
    minWidth,
    maxWidth,
    maxHeight,
    gap,
    boundaryMargin,
    fixPosition,
    padding,
    decoration,
    itemDescStyle,
    itemTitleStyle,
    titleStyle,
    order,
    itemBuilder,
  ];

  TextStyle getTitleStyle(Context context) {
    if (titleStyle != null) {
      return titleStyle!;
    }
    return context.option.theme.tooltipTitleStyle;
  }

  TextStyle getItemTitleStyle(Context context) {
    if (itemTitleStyle != null) {
      return itemTitleStyle!;
    }
    return context.option.theme.tooltipTextStyle;
  }

  TextStyle getItemDescStyle(Context context) {
    if (itemDescStyle != null) {
      return itemDescStyle!;
    }
    return context.option.theme.tooltipTextStyle;
  }
}

///==========================Order排序==========================
sealed class TooltipItemSpec {
  const TooltipItemSpec();

  TooltipItem? resolve(Context context, MarkView view, MarkElement ele, Tooltip tooltip);

  factory TooltipItemSpec.field({Dim? titleDim, Dim? valueDim, ShapeSpec? shape, PaintStyle? style, int? markOrder}) {
    return FieldTooltipItemSpec(
      titleDim: titleDim,
      valueDim: valueDim,
      style: style,
      shape: shape,
      markOrder: markOrder,
    );
  }

  factory TooltipItemSpec.mapper(Fun5<Context, MarkView, MarkElement, Tooltip, TooltipItem> mapper) =
      CallbackTooltipItemSpec;

  /// 强类型格式化：直接基于业务对象 D 生成标题与值文本，自动补全样式与元信息
  static TooltipItemSpec format<D>({
    String Function(D datum)? title,
    String Function(D datum)? desc,
    Object? Function(D datum)? value,
    ShapeSpec? shape,
    PaintStyle? Function(D datum, LeafElement element)? style,
    int? markOrder,
  }) {
    return _FormatTooltipItemSpec<D>(
      title: title,
      desc: desc,
      value: value,
      shape: shape,
      style: style,
      markOrder: markOrder,
    );
  }

  /// 按维度取值 + 值格式化器
  static TooltipItemSpec dim(
    Dim valueDim, {
    Dim? titleDim,
    String? title,
    String Function(Object? value)? formatter,
    ShapeSpec? shape,
    PaintStyle? style,
    int? markOrder,
  }) {
    return _DimFormatTooltipItemSpec(
      valueDim: valueDim,
      titleDim: titleDim,
      title: title,
      formatter: formatter,
      shape: shape,
      style: style,
      markOrder: markOrder,
    );
  }
}

final class _FormatTooltipItemSpec<D> extends TooltipItemSpec {
  final String Function(D datum)? title;
  final String Function(D datum)? desc;
  final Object? Function(D datum)? value;
  final ShapeSpec? shape;
  final PaintStyle? Function(D datum, LeafElement element)? style;
  final int? markOrder;

  const _FormatTooltipItemSpec({
    this.title,
    this.desc,
    this.value,
    this.shape,
    this.style,
    this.markOrder,
  });

  @override
  TooltipItem? resolve(Context context, MarkView view, MarkElement ele, Tooltip tooltip) {
    if (ele is! LeafElement) return null;
    final origin = ele.datum.origin;
    if (origin is! D) return null;
    final resolvedValue = value != null ? value!(origin) : ele.datum.rowDimData(Dim.y);
    final resolvedTitle = title != null
        ? title!(origin)
        : FieldTooltipItemSpec._stringify(ele.datum.rowDimData(Dim.series) ?? ele.datum.rowDimData(Dim.x));
    final resolvedDesc = desc != null ? desc!(origin) : FieldTooltipItemSpec._stringify(resolvedValue);
    if (resolvedTitle.isEmpty && resolvedDesc.isEmpty) return null;
    return TooltipItem(
      title: resolvedTitle,
      desc: resolvedDesc,
      value: resolvedValue,
      shape: shape ?? ele.generateShapeType(),
      style: style?.call(origin, ele) ?? ele.style,
      markIndex: markOrder ?? ele.datum.markIndex,
      element: ele,
      titleStyle: tooltip.getItemTitleStyle(context),
      descStyle: tooltip.getItemDescStyle(context),
    );
  }
}

final class _DimFormatTooltipItemSpec extends TooltipItemSpec {
  final Dim valueDim;
  final Dim? titleDim;
  final String? title;
  final String Function(Object? value)? formatter;
  final ShapeSpec? shape;
  final PaintStyle? style;
  final int? markOrder;

  const _DimFormatTooltipItemSpec({
    required this.valueDim,
    this.titleDim,
    this.title,
    this.formatter,
    this.shape,
    this.style,
    this.markOrder,
  });

  @override
  TooltipItem? resolve(Context context, MarkView view, MarkElement ele, Tooltip tooltip) {
    if (ele is! LeafElement) return null;
    final valueRaw = ele.datum.rowDimData(valueDim);
    final resolvedTitle =
        title ??
        (titleDim != null
            ? FieldTooltipItemSpec._stringify(ele.datum.rowDimData(titleDim))
            : view.mark.encoders.where((e) => e.dim == valueDim).firstOrNull?.fieldName ?? valueDim.name);
    final resolvedDesc = formatter != null ? formatter!(valueRaw) : FieldTooltipItemSpec._stringify(valueRaw);
    if (resolvedTitle.isEmpty && resolvedDesc.isEmpty) return null;
    return TooltipItem(
      title: resolvedTitle,
      desc: resolvedDesc,
      value: valueRaw,
      shape: shape ?? ele.generateShapeType(),
      style: style ?? ele.style,
      markIndex: markOrder ?? ele.datum.markIndex,
      element: ele,
      titleStyle: tooltip.getItemTitleStyle(context),
      descStyle: tooltip.getItemDescStyle(context),
    );
  }
}

final class FieldTooltipItemSpec extends TooltipItemSpec {
  final Dim? titleDim;
  final Dim? valueDim;

  final ShapeSpec? shape;
  final PaintStyle? style;
  final int? markOrder;

  const FieldTooltipItemSpec({this.valueDim, this.titleDim, this.shape, this.style, this.markOrder});

  @override
  TooltipItem? resolve(Context context, MarkView view, MarkElement ele, Tooltip tooltip) {
    if (ele is! LeafElement) {
      return null;
    }

    final datum = ele.datum;
    Dim? resolvedTitleDim = titleDim;
    Dim? resolvedValueDim = valueDim;

    _inferDims(
      datum: datum,
      titleDim: resolvedTitleDim,
      valueDim: resolvedValueDim,
      onResolved: (t, v) {
        resolvedTitleDim = t;
        resolvedValueDim = v;
      },
    );

    final valueRaw = datum.rowDimData(resolvedValueDim);

    final titleText = _resolveTitleText(context, view.mark, resolvedTitleDim);
    final descText = _stringify(valueRaw);
    if (titleText.isEmpty && descText.isEmpty) {
      return null;
    }

    return TooltipItem(
      title: titleText,
      desc: descText,
      value: valueRaw,
      shape: shape ?? ele.generateShapeType(),
      style: style ?? ele.style,
      markIndex: markOrder ?? ele.datum.markIndex,
      element: ele,
      titleStyle: tooltip.getItemTitleStyle(context),
      descStyle: tooltip.getItemDescStyle(context),
    );
  }

  static void _inferDims({
    required Datum datum,
    required Dim? titleDim,
    required Dim? valueDim,
    required void Function(Dim? titleDim, Dim? valueDim) onResolved,
  }) {
    Dim? resolvedTitleDim = titleDim;
    Dim? resolvedValueDim = valueDim;

    if (resolvedTitleDim == null && resolvedValueDim == null) {
      resolvedTitleDim = _hasDimValue(datum, Dim.x) ? Dim.x : null;
      resolvedValueDim = _hasDimValue(datum, Dim.y) ? Dim.y : null;

      resolvedTitleDim ??= _firstReadableDim(datum, const [Dim.style, Dim.series, Dim.group, Dim.x, Dim.y]);
      resolvedValueDim ??= _firstReadableDim(datum, const [Dim.y, Dim.x, Dim.width, Dim.height]);
      onResolved(resolvedTitleDim, resolvedValueDim);
      return;
    }

    if (resolvedTitleDim == null && resolvedValueDim != null) {
      if (resolvedValueDim.isY) {
        resolvedTitleDim = _hasDimValue(datum, Dim.x) ? Dim.x : null;
      } else if (resolvedValueDim.isX) {
        resolvedTitleDim = _hasDimValue(datum, Dim.y) ? Dim.y : null;
      }

      resolvedTitleDim ??= _firstReadableDim(
        datum,
        const [Dim.style, Dim.series, Dim.group, Dim.x, Dim.y],
        exclude: {resolvedValueDim},
      );

      onResolved(resolvedTitleDim, resolvedValueDim);
      return;
    }

    if (resolvedTitleDim != null && resolvedValueDim == null) {
      if (resolvedTitleDim.isX) {
        resolvedValueDim = _hasDimValue(datum, Dim.y) ? Dim.y : null;
      } else if (resolvedTitleDim.isY) {
        resolvedValueDim = _hasDimValue(datum, Dim.x) ? Dim.x : null;
      }

      resolvedValueDim ??= _firstReadableDim(
        datum,
        const [Dim.y, Dim.x, Dim.width, Dim.height],
        exclude: {resolvedTitleDim},
      );
      onResolved(resolvedTitleDim, resolvedValueDim);
      return;
    }
    onResolved(resolvedTitleDim, resolvedValueDim);
  }

  static bool _hasDimValue(Datum datum, Dim dim) => datum.rowDimData(dim) != null;

  static Dim? _firstReadableDim(Datum datum, List<Dim> candidates, {Set<Dim?> exclude = const {}}) {
    for (final dim in candidates) {
      if (exclude.contains(dim)) {
        continue;
      }
      if (_hasDimValue(datum, dim)) {
        return dim;
      }
    }
    return null;
  }

  static String _stringify(Object? value) {
    if (value == null) {
      return '';
    }
    if (value is String) {
      return value;
    }
    if (value is num) {
      return value.toString();
    }
    if (value is DateTime) {
      return value.toIso8601String();
    }
    return '$value';
  }

  static String _resolveTitleText(Context context, Mark mark, Dim? dim) {
    if (dim == null) {
      return '';
    }
    final encoder = context.encodeManager.get(mark, dim);
    final fieldName = encoder?.fieldName;
    if (fieldName != null && fieldName.isNotEmpty) {
      return fieldName;
    }
    return dim.name;
  }
}

final class CallbackTooltipItemSpec extends TooltipItemSpec {
  final Fun5<Context, MarkView, MarkElement, Tooltip, TooltipItem?> mapper;

  const CallbackTooltipItemSpec(this.mapper);

  @override
  TooltipItem? resolve(Context context, MarkView view, MarkElement ele, Tooltip tooltip) =>
      mapper(context, view, ele, tooltip);
}

///==========================Order排序==========================
abstract class TooltipOrder {
  const TooltipOrder();
  void sort(List<TooltipItem> list);
  static const markAsc = _MarkAscTooltipOrder();
  static const markDesc = _MarkDescTooltipOrder();
  static const valueAsc = _ValueAscTooltipOrder();
  static const valueDesc = _ValueDescTooltipOrder();
}

final class _MarkAscTooltipOrder extends TooltipOrder {
  const _MarkAscTooltipOrder();

  @override
  void sort(List<TooltipItem> list) {
    list.sort((a, b) => a.markIndex.compareTo(b.markIndex));
  }
}

final class _MarkDescTooltipOrder extends TooltipOrder {
  const _MarkDescTooltipOrder();

  @override
  void sort(List<TooltipItem> list) {
    list.sort((a, b) => b.markIndex.compareTo(a.markIndex));
  }
}

final class _ValueAscTooltipOrder extends TooltipOrder {
  const _ValueAscTooltipOrder();

  @override
  void sort(List<TooltipItem> list) {
    list.sort((a, b) {
      final av = a.getOrderValue();
      final bv = b.getOrderValue();
      if (av == null && bv == null) {
        return 0;
      }
      if (av == null) {
        return 1;
      }
      if (bv == null) {
        return -1;
      }

      if (av is num && bv is num) {
        return av.compareTo(bv);
      }
      if (av.runtimeType == bv.runtimeType) {
        return av.compareTo(bv);
      }
      return 0;
    });
  }
}

final class _ValueDescTooltipOrder extends TooltipOrder {
  const _ValueDescTooltipOrder();

  @override
  void sort(List<TooltipItem> list) {
    list.sort((a, b) {
      final av = a.getOrderValue();
      final bv = b.getOrderValue();
      if (av == null && bv == null) {
        return 0;
      }
      if (av == null) {
        return -1;
      }
      if (bv == null) {
        return 1;
      }

      if (av is num && bv is num) {
        return bv.compareTo(av);
      }
      if (av.runtimeType == bv.runtimeType) {
        return bv.compareTo(av);
      }
      return 0;
    });
  }
}
