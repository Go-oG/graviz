import 'dart:ui';

import 'package:graviz/graviz.dart';

///样式通道，保留 Scale 输出的 Color 或 PaintStyle 类型
///只有在写入 Datum 时才根据 Mark 期望的样式类型将 Color 转为 PaintStyle
final class StyleChannel extends Channel {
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
    final scale = scaleOf(context, mark);
    for (final datum in datumList) {
      final raw = pickChannelData(mark, datum);
      Object? value;
      if (!hasExplicitScale) {
        value = _parseStyleValue(raw);
      }
      if (value == null && raw != null && scale != null) {
        try {
          value = scale.map(_scaleInput(raw, scale));
        } catch (e, s) {
          logW("解析错误:scale: $scale\n raw:$raw\nerror:$e", s);
        }
      }
      datum.style = _toPaintStyle(mark, value);
    }
  }

  @override
  bool shouldUseIndependentScaleKey(Mark mark) {
    if (scaleSpec != null || encoder.scaleId != null || !hasDomainValues) {
      return false;
    }
    var hasValue = false;
    var valid = true;
    visitsDomainValue((value) {
      if (!valid) return;
      hasValue = true;
      valid = _parseStyleValue(value) != null;
    });
    return hasValue && valid;
  }

  List<Object>? _directRangeValues(ScaleSpec? spec, Iterable<Object> domainValues) {
    if (spec != null && (spec.type != null || spec.domains.isNotEmpty || spec.ranges.isNotEmpty)) {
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
      return ColorUtil.fromStr(value);
    }
    return null;
  }

  Object? _scaleInput(Object value, Scale scale) {
    if (value is DateTime && scale.scaleType.isContinuous) {
      return value.millisecondsSinceEpoch.toDouble();
    }
    return value;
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
