import 'package:collection/collection.dart';
import 'package:graviz/graviz.dart';

final class SeriesChannel extends DiscreteChannel<SeriesKey> implements RangeFillChannel {
  SeriesChannel(super.encoder);

  @override
  List<SeriesKey> createRanges(
    Context context,
    Mark<dynamic> mark,
    Iterable<Object> domains,
    spec,
  ) {
    return domains.mapIndexed((i, e) => SeriesKey(index: i, value: e, dim: Dim.series)).toList();
  }
}

final class GroupChannel extends DiscreteChannel<GroupKey> implements RangeFillChannel {
  GroupChannel(super.encoder);

  @override
  List<GroupKey> createRanges(
    Context context,
    Mark<dynamic> mark,
    Iterable<Object> domains,
    spec,
  ) {
    return domains.mapIndexed((i, e) => GroupKey(i, e)).toList();
  }
}
