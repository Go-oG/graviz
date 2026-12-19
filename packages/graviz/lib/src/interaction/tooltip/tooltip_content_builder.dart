import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

/// Tooltip title 与 item 生成规则构建菜单内容
///
/// 核心流程：
/// 1. 为命中涉及的每个 [MarkView] 缓存一次编码/比例尺/样式元数据，避免热路径重复查表
/// 2. 按规则推导主标题（显式标题 -> 主维度 x / x0~x1，过滤常量 x 如饼图；横向箱线图回退至 y）
/// 3. 若用户显式配置了 [Tooltip.item]（[TooltipItemSpec]），直接委托其 `resolve` 生成条目；
///    未配置时按通道与变换规则自动推断（热力图度量 / 堆叠与对称差值 / 箱线展开 / groupName 命名 / 实心色点）
/// 4. 依次执行过滤、排序（含单图层 markAsc 快路径）及按图元标识去重
class TooltipContentBuilder {
  final bool groupName;
  final TooltipItemPredicate? filter;
  final TooltipItemComparator? sort;

  const TooltipContentBuilder({
    required this.groupName,
    this.filter,
    this.sort,
  });

  TooltipMenu? build({
    required Context context,
    required CoordView coord,
    required Tooltip menuTooltip,
    required Tooltip? interactionTooltip,
    required Offset anchor,
    required List<TooltipHit> hits,
  }) {
    if (hits.isEmpty) {
      return null;
    }

    final metaCache = Map<MarkView, MarkTooltipMeta>.identity();

    MarkTooltipMeta metaOf(MarkView view) {
      return metaCache[view] ??= MarkTooltipMeta.resolve(
        context: context,
        coord: coord,
        view: view,
        interactionTooltip: interactionTooltip,
        fallbackTooltip: menuTooltip,
      );
    }

    final title = resolveTitle(menuTooltip, hits, metaOf);
    final items = <TooltipItem>[];
    final singleHit = hits.length == 1;

    for (final hit in hits) {
      final meta = metaOf(hit.view);
      _appendItemsForHit(
        context: context,
        hit: hit,
        meta: meta,
        menuTitle: title,
        singleHit: singleHit,
        out: items,
      );
    }

    if (items.isEmpty) {
      return null;
    }

    _sortItems(items, menuTooltip);

    final uniqueItems = _dedupeItems(items);

    return TooltipMenu(
      context.option,
      menuTooltip,
      anchor,
      uniqueItems,
      title: title,
      titleStyle: menuTooltip.getTitleStyle(context),
    );
  }

  /// 1. 显式配置了 `tooltip.title` 时：空串表示隐藏标题，非空直接返回；
  /// 2. 图层级 `mark.tooltip.title` 显式配置时同理；
  /// 3. 默认从首个具备有效主维度（非恒定 x 或 x0~x1 区间）的命中图元推断
  String? resolveTitle(
    Tooltip menuTooltip,
    List<TooltipHit> hits,
    MarkTooltipMeta Function(MarkView) metaOf,
  ) {
    final title = menuTooltip.title;
    if (title != null) {
      return title.isEmpty ? null : title;
    }

    for (final hit in hits) {
      final meta = metaOf(hit.view);
      final markTitle = meta.tooltip.title;
      if (markTitle != null) {
        return markTitle.isEmpty ? null : markTitle;
      }
      final inferred = inferTitleOf(hit.leaf.datum, meta);
      if (inferred != null && inferred.isNotEmpty) {
        return inferred;
      }
    }
    return null;
  }

  String? inferTitleOf(Datum datum, MarkTooltipMeta meta) {
    // 横向箱线图（X 为五数概括列表，Y 为分类维度）以 Y 作为主标题
    if (meta.isBoxPlot && _isBoxPlotValues(datum.rowDimData(Dim.x))) {
      return meta.yIsConstantOrAbsent ? null : _formatDimText(datum, meta, Dim.y);
    }

    if (meta.xIsConstantOrAbsent) {
      return null;
    }
    final xText = _formatDimText(datum, meta, Dim.x);
    if (xText != null) {
      return xText;
    }
    final x0 = datum.rowDimData(Dim.x0);
    final x1 = datum.rowDimData(Dim.x1);
    if (x0 != null || x1 != null) {
      return formatRange(x0, x1, scale: meta.xScale, timeUnit: meta.xTimeUnit);
    }
    return null;
  }

  void _appendItemsForHit({
    required Context context,
    required TooltipHit hit,
    required MarkTooltipMeta meta,
    required String? menuTitle,
    required bool singleHit,
    required List<TooltipItem> out,
  }) {
    final spec = meta.tooltip.item;
    if (spec != null) {
      final item = spec.resolve(context, hit.view, hit.leaf, meta.tooltip);
      if (item != null && _acceptItem(item)) {
        out.add(item);
      }
      return;
    }

    final leaf = hit.leaf;
    final datum = leaf.datum;
    final resolvedValue = _resolveValue(datum, meta);
    if (resolvedValue == null) {
      return;
    }

    final shape = leaf.generateShapeType();
    final style = _resolveItemStyle(hit);
    final markIndex = datum.markIndex;

    // 箱线图在未显式配置 TooltipItemSpec 时自动展开为 min / q1 / median / q3 / max 多条目
    if (meta.isBoxPlot && _isBoxPlotValues(resolvedValue.raw)) {
      _appendBoxPlotItems(
        leaf: leaf,
        values: resolvedValue.raw as List<Object?>,
        scale: meta.scaleFor(resolvedValue.dim),
        timeUnit: meta.timeUnitFor(resolvedValue.dim),
        meta: meta,
        shape: shape,
        style: style,
        markIndex: markIndex,
        out: out,
      );
      return;
    }

    final itemName = _resolveItemName(
      datum: datum,
      meta: meta,
      valueDim: resolvedValue.dim,
      valueLabel: resolvedValue.fallbackLabel,
      menuTitle: menuTitle,
      singleHit: singleHit,
    );
    final desc = resolvedValue.formatted;
    if (itemName.isEmpty && desc.isEmpty) {
      return;
    }

    final item = TooltipItem(
      title: itemName,
      desc: desc,
      value: resolvedValue.raw,
      shape: shape,
      style: style,
      markIndex: markIndex,
      element: leaf,
      titleStyle: meta.itemTitleStyle,
      descStyle: meta.itemDescStyle,
    );
    if (_acceptItem(item)) {
      out.add(item);
    }
  }

  void _appendBoxPlotItems({
    required LeafElement leaf,
    required List<Object?> values,
    required Scale? scale,
    required TimeUnit? timeUnit,
    required MarkTooltipMeta meta,
    required ShapeSpec shape,
    required PaintStyle style,
    required int markIndex,
    required List<TooltipItem> out,
  }) {
    const labels = ['min', 'q1', 'median', 'q3', 'max'];
    for (var i = 0; i < labels.length; i++) {
      final raw = values[i];
      final desc = formatValue(raw, scale: scale, timeUnit: timeUnit);
      if (desc.isEmpty) {
        continue;
      }
      final item = TooltipItem(
        title: labels[i],
        desc: desc,
        value: raw,
        shape: shape,
        style: style,
        markIndex: markIndex,
        element: leaf,
        titleStyle: meta.itemTitleStyle,
        descStyle: meta.itemDescStyle,
      );
      if (_acceptItem(item)) {
        out.add(item);
      }
    }
  }

  bool _acceptItem(TooltipItem item) => filter == null || filter!(item);

  _ResolvedValue? _resolveValue(Datum datum, MarkTooltipMeta meta) {
    // 横向箱线图（X 为五数概括列表，Y 为分类）优先取 X 列表展开
    if (meta.isBoxPlot && !_isBoxPlotValues(datum.rowDimData(Dim.y)) && _isBoxPlotValues(datum.rowDimData(Dim.x))) {
      final xBox = _readDimValue(datum, meta, Dim.x);
      if (xBox != null) {
        return xBox;
      }
    }

    // 热力图（CellMark）若编码了非纯样式的颜色度量通道，优先以颜色通道值作为核心展示指标
    if (meta.isCell && meta.hasFieldStyle) {
      final cellMetric = _readDimValue(datum, meta, Dim.style);
      if (cellMetric != null) {
        return cellMetric;
      }
    }

    // 堆叠或隐式对称变换下优先展示单段切片差值 (y1 - y0)
    if (meta.hasDeltaY) {
      final stacked = _readStackedSlice(datum, Dim.y0, Dim.y1, meta.yScale, meta.yTimeUnit, meta.yFieldName ?? 'y');
      if (stacked != null) {
        return stacked;
      }
    }

    final yValue = _readDimValue(datum, meta, Dim.y);
    if (yValue != null) {
      return yValue;
    }

    final yRange = _readRangeValue(
      datum,
      Dim.y0,
      Dim.y1,
      scale: meta.yScale,
      timeUnit: meta.yTimeUnit,
      fallbackLabel: meta.yRangeLabel,
    );
    if (yRange != null) {
      return yRange;
    }

    if (meta.hasDeltaX) {
      final stacked = _readStackedSlice(datum, Dim.x0, Dim.x1, meta.xScale, meta.xTimeUnit, meta.xFieldName ?? 'x');
      if (stacked != null) {
        return stacked;
      }
    }

    final xRange = _readRangeValue(
      datum,
      Dim.x0,
      Dim.x1,
      scale: meta.xScale,
      timeUnit: meta.xTimeUnit,
      fallbackLabel: meta.xRangeLabel,
    );
    if (xRange != null) {
      return xRange;
    }

    // 其余维度优先选取数据驱动（FieldEncoder）通道，避免在存在有效指标时退回常量视觉属性或重复主标题 X
    final fieldFallback =
        _firstDimValue(datum, meta, const [
          Dim.style,
          Dim.label,
          Dim.width,
          Dim.height,
          Dim.series,
        ], requireFieldEncoder: true) ??
        _firstDimValue(datum, meta, meta.extraFieldDims);
    if (fieldFallback != null) {
      return fieldFallback;
    }

    if (!meta.xIsConstantOrAbsent) {
      final xValue = _readDimValue(datum, meta, Dim.x);
      if (xValue != null) {
        return xValue;
      }
    }

    return _firstDimValue(datum, meta, const [Dim.label, Dim.style, Dim.width, Dim.height, Dim.series]);
  }

  _ResolvedValue? _firstDimValue(
    Datum datum,
    MarkTooltipMeta meta,
    Iterable<Dim> dims, {
    bool requireFieldEncoder = false,
  }) {
    for (final dim in dims) {
      if (requireFieldEncoder && !meta.hasFieldEncoder(dim)) {
        continue;
      }
      final fallback = _readDimValue(datum, meta, dim);
      if (fallback != null) {
        return fallback;
      }
    }
    return null;
  }

  String? _formatDimText(Datum datum, MarkTooltipMeta meta, Dim dim) {
    final raw = datum.rowDimData(dim);
    if (raw == null || _isVisualStyleValue(raw)) {
      return null;
    }
    final formatted = formatValue(raw, scale: meta.scaleFor(dim), timeUnit: meta.timeUnitFor(dim));
    return formatted.isEmpty ? null : formatted;
  }

  _ResolvedValue? _readDimValue(Datum datum, MarkTooltipMeta meta, Dim dim) {
    final raw = datum.rowDimData(dim);
    if (raw == null || _isVisualStyleValue(raw)) {
      return null;
    }
    final scale = meta.scaleFor(dim);
    final timeUnit = meta.timeUnitFor(dim);
    final formatted = formatValue(raw, scale: scale, timeUnit: timeUnit);
    return _ResolvedValue(
      dim: dim,
      raw: raw,
      formatted: formatted,
      fallbackLabel: meta.fieldNameFor(dim) ?? dim.name,
    );
  }

  _ResolvedValue? _readStackedSlice(
    Datum datum,
    Dim startDim,
    Dim endDim,
    Scale? scale,
    TimeUnit? timeUnit,
    String label,
  ) {
    final start = datum.rowDimData(startDim);
    final end = datum.rowDimData(endDim);
    if (start is! num || end is! num) {
      return null;
    }
    final num slice = start == 0 ? end : end - start;
    final dim = startDim == Dim.y0 ? Dim.y : Dim.x;
    return _ResolvedValue(
      dim: dim,
      raw: slice,
      formatted: formatValue(slice, scale: scale, timeUnit: timeUnit),
      fallbackLabel: label,
    );
  }

  _ResolvedValue? _readRangeValue(
    Datum datum,
    Dim startDim,
    Dim endDim, {
    required Scale? scale,
    required TimeUnit? timeUnit,
    required String fallbackLabel,
  }) {
    final start = datum.rowDimData(startDim);
    final end = datum.rowDimData(endDim);
    if (start == null && end == null) {
      return null;
    }
    final Object raw = (start != null && end != null) ? <Object?>[start, end] : (start ?? end)!;
    final formatted = formatRange(start, end, scale: scale, timeUnit: timeUnit);
    return _ResolvedValue(
      dim: startDim == Dim.y0 ? Dim.y : Dim.x,
      raw: raw,
      formatted: formatted,
      fallbackLabel: fallbackLabel,
    );
  }

  /// 自动推断条目名称（仅在未显式配置 [TooltipItemSpec] 时使用）：
  /// 1. 热力图度量取自颜色通道且存在有效 Y 维度时，优先使用 Y 维度值作为条目名；
  /// 2. 开启 `groupName` 时，依次从 series / style(color) / group 通道取值（过滤纯视觉样式值，避免在单条目下与主标题重复）；
  /// 3. 其余情况回退到值通道字段名（`fieldName ?? dim.name`）
  String _resolveItemName({
    required Datum datum,
    required MarkTooltipMeta meta,
    required Dim valueDim,
    required String valueLabel,
    required String? menuTitle,
    required bool singleHit,
  }) {
    if (meta.isCell && valueDim == Dim.style && !meta.yIsConstantOrAbsent) {
      final yText = _formatDimText(datum, meta, Dim.y);
      if (yText != null) {
        return yText;
      }
    }

    if (groupName) {
      final seriesName = _resolveSeriesName(datum, meta, valueDim: valueDim);
      if (seriesName != null && seriesName.isNotEmpty) {
        final duplicatesTitle = menuTitle != null && seriesName == menuTitle && (singleHit || meta.seriesMirrorsX);
        if (!duplicatesTitle) {
          return seriesName;
        }
      }
    }

    return valueLabel;
  }

  String? _resolveSeriesName(Datum datum, MarkTooltipMeta meta, {required Dim valueDim}) {
    for (final dim in const [Dim.series, Dim.style, Dim.group]) {
      if (dim == valueDim || !meta.hasFieldEncoder(dim)) {
        continue;
      }
      final text = _formatDimText(datum, meta, dim);
      if (text != null) {
        return text;
      }
    }

    final seriesKey = datum.series;
    if (seriesKey != null &&
        seriesKey != SeriesHelper.defaultKey &&
        seriesKey.dim != Dim.x &&
        seriesKey.dim != valueDim &&
        meta.hasFieldEncoder(seriesKey.dim) &&
        !_isVisualStyleValue(seriesKey.value)) {
      final text = formatValue(seriesKey.value);
      if (text.isNotEmpty) {
        return text;
      }
    }
    return null;
  }

  PaintStyle _resolveItemStyle(TooltipHit hit) {
    final leaf = hit.leaf;
    var base = leaf.style;
    if (!base.canDraw) {
      final parentStyle = hit.parentGroup?.style;
      if (parentStyle != null && parentStyle.canDraw) {
        base = parentStyle;
      } else {
        base = leaf.mark.defaultNodeStyle(leaf);
      }
    }
    if (!base.canDrawArea && base.canDrawStroke) {
      final color = base.pickColor;
      if (color != null) {
        return StyleCacher.fill(color);
      }
    }
    return base;
  }

  static bool _isBoxPlotValues(Object? value) => value is List && value.length >= BoxType.boxplot.minCount;

  /// 过滤直接编码的纯视觉对象，避免将 PaintStyle / Color / ShapeSpec 等误格式化为展示文本
  static bool _isVisualStyleValue(Object? value) {
    return value is PaintStyle ||
        value is Color ||
        value is ShapeSpec ||
        value is ShapeKey ||
        value is Gradient ||
        value is Shader ||
        value is SeriesKey;
  }

  void _sortItems(List<TooltipItem> items, Tooltip tooltip) {
    if (items.length <= 1) {
      return;
    }
    if (sort != null) {
      items.sort(sort);
      return;
    }
    // 单图层或 markIndex 已递增时跳过 markAsc 排序，避免 O(N log N) 开销与非稳定排序打乱绘制序
    if (identical(tooltip.order, TooltipOrder.markAsc) && _isMarkAscOrdered(items)) {
      return;
    }
    tooltip.order.sort(items);
  }

  bool _isMarkAscOrdered(List<TooltipItem> items) {
    var prev = items[0].markIndex;
    for (var i = 1; i < items.length; i++) {
      final current = items[i].markIndex;
      if (current < prev) {
        return false;
      }
      prev = current;
    }
    return true;
  }

  List<TooltipItem> _dedupeItems(List<TooltipItem> items) {
    if (items.length <= 1) {
      return items;
    }
    final seen = <(String, int, String, String)>{};
    final result = <TooltipItem>[];
    for (final item in items) {
      final key = (item.element.id, item.markIndex, item.title, item.desc);
      if (seen.add(key)) {
        result.add(item);
      }
    }
    return result;
  }
}

/// 从数据行解析出的单条度量值结果，包含来源维度、原始值、格式化文本与回退标签
final class _ResolvedValue {
  final Dim dim;
  final Object raw;
  final String formatted;
  final String fallbackLabel;

  const _ResolvedValue({
    required this.dim,
    required this.raw,
    required this.formatted,
    required this.fallbackLabel,
  });
}

/// 单次构建期间按 [MarkView] 缓存的编码、比例尺、样式与变换元数据
final class MarkTooltipMeta {
  final MarkView view;
  final Tooltip tooltip;
  final TextStyle itemTitleStyle;
  final TextStyle itemDescStyle;
  final Scale? xScale;
  final Scale? yScale;
  final TimeUnit? xTimeUnit;
  final TimeUnit? yTimeUnit;
  final String? xFieldName;
  final String? yFieldName;
  final String xRangeLabel;
  final String yRangeLabel;
  final bool xIsConstantOrAbsent;
  final bool yIsConstantOrAbsent;
  final bool hasFieldSeries;
  final bool hasFieldStyle;
  final bool hasFieldGroup;
  final bool seriesMirrorsX;
  final bool hasDeltaY;
  final bool hasDeltaX;
  final bool isCell;
  final bool isBoxPlot;
  final List<Dim> extraFieldDims;

  const MarkTooltipMeta({
    required this.view,
    required this.tooltip,
    required this.itemTitleStyle,
    required this.itemDescStyle,
    required this.xScale,
    required this.yScale,
    required this.xTimeUnit,
    required this.yTimeUnit,
    required this.xFieldName,
    required this.yFieldName,
    required this.xRangeLabel,
    required this.yRangeLabel,
    required this.xIsConstantOrAbsent,
    required this.yIsConstantOrAbsent,
    required this.hasFieldSeries,
    required this.hasFieldStyle,
    required this.hasFieldGroup,
    required this.seriesMirrorsX,
    required this.hasDeltaY,
    required this.hasDeltaX,
    required this.isCell,
    required this.isBoxPlot,
    required this.extraFieldDims,
  });

  factory MarkTooltipMeta.resolve({
    required Context context,
    required CoordView coord,
    required MarkView view,
    required Tooltip? interactionTooltip,
    required Tooltip fallbackTooltip,
  }) {
    final mark = view.mark;
    final tooltip =
        interactionTooltip ?? mark.tooltip ?? coord.coord.toolTip ?? context.option.toolTip ?? fallbackTooltip;

    Encoder? xEncoder, x0Encoder, x1Encoder;
    Encoder? yEncoder, y0Encoder, y1Encoder;
    Encoder? seriesEncoder, styleEncoder, groupEncoder;
    List<Dim>? extraFieldDims;

    for (final encoder in mark.encoders) {
      final dim = encoder.dim;
      if (dim == Dim.x) {
        xEncoder ??= encoder;
      } else if (dim == Dim.x0) {
        x0Encoder ??= encoder;
      } else if (dim == Dim.x1) {
        x1Encoder ??= encoder;
      } else if (dim == Dim.y) {
        yEncoder ??= encoder;
      } else if (dim == Dim.y0) {
        y0Encoder ??= encoder;
      } else if (dim == Dim.y1) {
        y1Encoder ??= encoder;
      } else if (dim == Dim.series) {
        seriesEncoder ??= encoder;
      } else if (dim == Dim.style) {
        styleEncoder ??= encoder;
      } else if (dim == Dim.group) {
        groupEncoder ??= encoder;
      } else if (encoder is FieldEncoder && _isExtraFallbackDim(dim)) {
        (extraFieldDims ??= <Dim>[]).add(dim);
      }
    }

    xEncoder ??= _fallbackEncoder(context, mark, Dim.x);
    x0Encoder ??= _fallbackEncoder(context, mark, Dim.x0);
    x1Encoder ??= _fallbackEncoder(context, mark, Dim.x1);
    yEncoder ??= _fallbackEncoder(context, mark, Dim.y);
    y0Encoder ??= _fallbackEncoder(context, mark, Dim.y0);
    y1Encoder ??= _fallbackEncoder(context, mark, Dim.y1);
    seriesEncoder ??= _fallbackEncoder(context, mark, Dim.series);
    styleEncoder ??= _fallbackEncoder(context, mark, Dim.style);
    groupEncoder ??= _fallbackEncoder(context, mark, Dim.group);

    final xScale = view.scaleOf(mark, Dim.x);
    final yScale = view.scaleOf(mark, Dim.y);

    final hasExplicitXRange = _isFieldEncoder(x0Encoder) || _isFieldEncoder(x1Encoder);
    final hasExplicitYRange = _isFieldEncoder(y0Encoder) || _isFieldEncoder(y1Encoder);
    final hasNonConstantX = _isFieldEncoder(xEncoder) || hasExplicitXRange;
    final hasNonConstantY = _isFieldEncoder(yEncoder) || hasExplicitYRange;
    final xFieldName = _nonEmptyField(xEncoder);
    final yFieldName = _nonEmptyField(yEncoder);

    var hasDeltaY = false;
    var hasDeltaX = false;
    for (final transform in mark.transforms) {
      if (transform is StackMarkTransform) {
        if (transform.channel.isYPos) {
          hasDeltaY = true;
        } else if (transform.channel.isXPos) {
          hasDeltaX = true;
        }
      } else if (transform is SymmetryTransform) {
        if (transform.isY && !hasExplicitYRange) {
          hasDeltaY = true;
        } else if (!transform.isY && !hasExplicitXRange) {
          hasDeltaX = true;
        }
      }
    }

    final primaryGroupEncoder = _isFieldEncoder(seriesEncoder)
        ? seriesEncoder
        : (_isFieldEncoder(styleEncoder) ? styleEncoder : (_isFieldEncoder(groupEncoder) ? groupEncoder : null));
    final primaryGroupField = _nonEmptyField(primaryGroupEncoder);
    final seriesMirrorsX = xFieldName != null && primaryGroupField != null && primaryGroupField == xFieldName;

    return MarkTooltipMeta(
      view: view,
      tooltip: tooltip,
      itemTitleStyle: tooltip.getItemTitleStyle(context),
      itemDescStyle: tooltip.getItemDescStyle(context),
      xScale: xScale,
      yScale: yScale,
      xTimeUnit: _resolveTimeUnit(xScale, xEncoder ?? x0Encoder ?? x1Encoder),
      yTimeUnit: _resolveTimeUnit(yScale, yEncoder ?? y0Encoder ?? y1Encoder),
      xFieldName: xFieldName,
      yFieldName: yFieldName,
      xRangeLabel: _rangeLabel(x0Encoder, x1Encoder, fallback: xFieldName ?? 'x'),
      yRangeLabel: _rangeLabel(y0Encoder, y1Encoder, fallback: yFieldName ?? 'y'),
      xIsConstantOrAbsent: !hasNonConstantX,
      yIsConstantOrAbsent: !hasNonConstantY,
      hasFieldSeries: _isFieldEncoder(seriesEncoder),
      hasFieldStyle: _isFieldEncoder(styleEncoder),
      hasFieldGroup: _isFieldEncoder(groupEncoder),
      seriesMirrorsX: seriesMirrorsX,
      hasDeltaY: hasDeltaY,
      hasDeltaX: hasDeltaX,
      isCell: mark.markType == MarkType.cell,
      isBoxPlot: mark is BoxMark && mark.boxType == BoxType.boxplot,
      extraFieldDims: extraFieldDims ?? const [],
    );
  }

  bool hasFieldEncoder(Dim dim) {
    if (dim == Dim.series) return hasFieldSeries;
    if (dim == Dim.style) return hasFieldStyle;
    if (dim == Dim.group) return hasFieldGroup;
    return _isFieldEncoder(_findEncoder(view.context, view.mark, dim));
  }

  Scale? scaleFor(Dim dim) {
    if (dim.isXPos) return xScale;
    if (dim.isYPos) return yScale;
    return view.scaleOf(view.mark, dim);
  }

  TimeUnit? timeUnitFor(Dim dim) {
    if (dim.isXPos) return xTimeUnit;
    if (dim.isYPos) return yTimeUnit;
    return _resolveTimeUnit(scaleFor(dim), _findEncoder(view.context, view.mark, dim));
  }

  String? fieldNameFor(Dim dim) {
    if (dim == Dim.x) return xFieldName;
    if (dim == Dim.y) return yFieldName;
    return _nonEmptyField(_findEncoder(view.context, view.mark, dim));
  }

  static Encoder? _findEncoder(Context context, Mark mark, Dim dim) {
    for (final encoder in mark.encoders) {
      if (encoder.dim == dim) {
        return encoder;
      }
    }
    return _fallbackEncoder(context, mark, dim);
  }

  /// PositionChannel 会合并 x/x0/x1 或 y/y0/y1，回退查询时需校验返回的 encoder.dim 精确匹配目标维度
  static Encoder? _fallbackEncoder(Context context, Mark mark, Dim dim) {
    final resolved = context.encodeManager.get(mark, dim);
    return resolved != null && resolved.dim == dim ? resolved : null;
  }

  static bool _isFieldEncoder(Encoder? encoder) => encoder is FieldEncoder;

  static bool _isExtraFallbackDim(Dim dim) {
    if (dim.isPosDim ||
        dim == Dim.series ||
        dim == Dim.style ||
        dim == Dim.group ||
        dim == Dim.label ||
        dim == Dim.width ||
        dim == Dim.height) {
      return false;
    }
    return dim.priority != 20 && dim != Dim.index && dim != Dim.shape && dim != Dim.opacity;
  }

  static String? _nonEmptyField(Encoder? encoder) {
    final name = encoder?.fieldName;
    return name != null && name.isNotEmpty ? name : null;
  }

  static TimeUnit? _resolveTimeUnit(Scale? scale, Encoder? encoder) {
    if (scale is TimeScale) {
      return scale.timeUnit;
    }
    return encoder?.scale?.timeUnit;
  }

  static String _rangeLabel(Encoder? start, Encoder? end, {required String fallback}) {
    final s = _nonEmptyField(start);
    final e = _nonEmptyField(end);
    if (s != null && e != null) {
      return s == e ? s : '$s ~ $e';
    }
    return s ?? e ?? fallback;
  }
}
