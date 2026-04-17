import 'package:graviz/graviz.dart';

final class LabelChannel extends StringDiscreteChannel implements RangeFillChannel {
  LabelChannel(super.encoder);

  @override
  void fillDatumAttrRanges(Context context, Mark mark, List<Datum> datumList, List<IntRange> ranges) =>
      fillDatumAttrRangesByIndex(context, mark, datumList, ranges);

  @override
  String? parseToAttr(Mark mark, Object? v) {
    if (v == null) return null;
    return v.toString();
  }
}
