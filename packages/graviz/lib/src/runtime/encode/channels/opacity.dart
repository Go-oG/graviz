import 'package:graviz/graviz.dart';

final class OpacityChannel extends VisualChannel<double> implements RangeFillChannel {
  OpacityChannel(super.encoder);

  @override
  double? parseToAttr(Mark mark, Object? v) {
    if (v == null) return null;
    if (v is num) {
      return v.toDouble().clamp(0.0, 1.0);
    }
    return null;
  }

  @override
  List<double> defaultRangeValues(Context context, DataType? dataType) {
    return const [1];
  }
}
