import 'dart:ui';

import 'package:graviz/graviz.dart';

final class SizeChannel extends VisualChannel<double> implements RangeFillChannel {
  SizeChannel(super.encoder);

  @override
  bool get forceUseScale => true;

  @override
  double? parseToAttr(Mark mark, Object? v) {
    if (v == null) return null;
    if (v is Size) return _sizeValue(v);
    if (v is num) return v.toDouble();
    return null;
  }

  @override
  List<double> defaultRangeValues(Context context, DataType? dataType) {
    return context.option.theme.sizeRange.asList;
  }

  @override
  Object? normalizeScaleValue(Object? value) {
    if (value is Size) {
      return _sizeValue(value);
    }
    return value;
  }

  double _sizeValue(Size size) {
    if (dim == Dim.height || dim == Dim.maxHeight || dim == Dim.minHeight) {
      return size.height;
    }
    return size.width;
  }
}
