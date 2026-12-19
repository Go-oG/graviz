import 'dart:ui';

import 'package:graviz/graviz.dart';

///样式通道，保留 Scale 输出的 Color 或 PaintStyle 类型
///只有在写入 Datum 时才根据 Mark 期望的样式类型将 Color 转为 PaintStyle
final class StyleChannel extends Channel implements RangeFillChannel {
  StyleChannel(super.encoder);

  @override
  Scale onBuildScale(Context context, Mark mark, ScaleSpec? spec, UniqueList<Object> domainValues, DataType? dataType) {
    final directRanges = _directRangeValues(spec, domainValues);
    if (directRanges != null) {
      return OrdinalScale<Object, Object>(domain: domainValues, range: directRanges);
    }

    final ranges = _resolveRangeValues(spec?.ranges) ?? _defaultRangeValues(context, dataType);
    return ColorScaleInfer().inferScale(
      context,
      dataType: dataType,
      dim: dim,
      domains: domainValues,
      ranges: ranges,
      spec: spec,
      rangesResolved: true,
    );
  }

  @override
  void fillDatumAttr(Context context, Mark mark, List<Datum> datumList) {
    _fill(context, mark, datumList, 0, datumList.length);
  }

  @override
  void fillDatumAttrRanges(Context context, Mark mark, List<Datum> datumList, List<IntRange> ranges) {
    for (final range in ranges) {
      _fill(context, mark, datumList, range.start.clamp(0, datumList.length), range.end.clamp(0, datumList.length));
    }
  }

  void _fill(Context context, Mark mark, List<Datum> rows, int start, int end) {
    final scale = scaleOf(context, mark);
    final direct = !hasExplicitScale;
    // 重复分类复用解析和样式创建结果，缓存仅在本次填充中有效，连续渐变不缓存。
    final cache = scale is OrdinalScale && end - start > 1 ? <Object, PaintStyle>{} : null;
    for (var i = start; i < end; i++) {
      final datum = rows[i];
      final raw = pickChannelData(mark, datum);
      final cached = cache?[raw];
      if (cached != null) {
        datum.style = cached;
        continue;
      }
      Object? value = direct ? _parseStyleValue(raw) : null;
      if (value == null && raw != null && scale != null) {
        try {
          value = scale.map(Channel.scaleValue(raw, scale));
        } catch (e, s) {
          logW("解析错误:scale: $scale\n raw:$raw\nerror:$e", s);
        }
      }
      final style = _toPaintStyle(mark, value);
      datum.style = style;
      if (cache != null && cache.length < 256 && raw != null && style != null) cache[raw] = style;
    }
  }

  @override
  bool shouldUseIndependentScaleKey(Mark mark) {
    if (hasExplicitScale || !hasDomainValues) {
      return false;
    }
    return tracker.everyValue((value) => _parseStyleValue(value) != null);
  }

  List<Object>? _directRangeValues(ScaleSpec? spec, Iterable<Object> domainValues) {
    if (spec != null &&
        (spec.type != null || spec.domains.isNotEmpty || spec.ranges.isNotEmpty || spec.colorInterpolator != null)) {
      return null;
    }
    final ranges = <Object>[];
    for (final value in domainValues) {
      final parsed = _parseStyleValue(value);
      if (parsed == null) {
        return null;
      }
      ranges.add(parsed);
    }
    return ranges.isEmpty ? null : ranges;
  }

  List<Object>? _resolveRangeValues(List<Object>? values) {
    if (values == null || values.isEmpty) {
      return null;
    }
    final ranges = <Object>[];
    for (final value in values) {
      final parsed = _parseStyleValue(value);
      if (parsed == null || (ranges.isNotEmpty && (parsed is Color) != (ranges.first is Color))) {
        return null;
      }
      ranges.add(parsed);
    }
    return ranges;
  }

  List<Object> _defaultRangeValues(Context context, DataType? dataType) {
    if (dataType?.isContinue ?? false) {
      return Palette.schemeGnBu[9]!;
    }
    final palette = context.option.theme.palette;
    return palette.isNotEmpty ? palette : Palette.schemeGnBu[9]!;
  }

  Object? _parseStyleValue(Object? value) {
    if (value is PaintStyle || value is Color) {
      return value;
    }
    if (value is String) {
      // "#1"、"rgb(1)" 也可能是业务分类名，解析失败后交给分类比例尺。
      try {
        return ColorUtil.fromStr(value);
      } on FormatException {
        return null;
      } on RangeError {
        return null;
      }
    }
    return null;
  }

  PaintStyle? _toPaintStyle(Mark mark, Object? value) {
    if (value is PaintStyle) {
      return value;
    }
    if (value is Color) {
      ///这里是为了减少一次无效的绘制
      if (mark.expectedStyleType == StyleType.side) {
        return PaintStyle.stroke(strokeColor: value);
      } else {
        return PaintStyle.fill(fillColor: value);
      }
    }
    return null;
  }
}
