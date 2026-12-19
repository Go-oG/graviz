import 'package:graviz/graviz.dart';

final class LabelChannel extends StringDiscreteChannel implements RangeFillChannel {
  LabelChannel(super.encoder);

  @override
  String? parseToAttr(Mark mark, Object? v) {
    if (v == null) return null;
    return v.toString();
  }
}
