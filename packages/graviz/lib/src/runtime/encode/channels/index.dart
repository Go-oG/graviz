import 'package:graviz/graviz.dart';

final class IndexChannel extends BasicChannel<int> implements RangeFillChannel {
  IndexChannel(super.encoder);

  @override
  bool trackDomainRows(List<Datum> rows, {DataFramePatchResult? patch}) => false;

  @override
  void trackingDomainData(DiffResult<Datum> diffResult) {}

  @override
  Scale onBuildScale(context, mark, spec, domainValues, dataType) {
    return OrdinalScale<Object, int>(domain: const [], range: const []);
  }

  @override
  int onCreateAttr(Context context, Mark mark, Datum datum, int listIndex) {
    return datum.index;
  }
}
