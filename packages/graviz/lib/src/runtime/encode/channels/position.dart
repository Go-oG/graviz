import 'package:graviz/graviz.dart';

///对于位置的映射,相同维度的数据都是同一个映射
class PositionChannel extends Channel implements RangeFillChannel {
  late final bool isPosX;

  PositionChannel(super.encoder) {
    isPosX = Dim.xDimSet.contains(encoder.dim);
  }

  @override
  void trackingDomainData(DiffResult<Datum> diffResult) {
    trackDiffValues(diffResult, _pickRowV);
  }

  Iterable<Object?> _pickRowV(Datum datum) => datum.rowData.resolvePosValues(isPosX);

  @override
  void fillDatumAttr(Context context, Mark mark, List<Datum> datumList) {
    final scale = context.scaleManager.get(mark, encoder);
    if (scale == null || datumList.isEmpty) {
      return;
    }

    for (final datum in datumList) {
      applySingle(context, mark, datum, scale);
    }
  }

  @override
  void fillDatumAttrRanges(Context context, Mark mark, List<Datum> datumList, List<IntRange> ranges) {
    final scale = context.scaleManager.get(mark, encoder);
    if (scale == null || datumList.isEmpty) {
      return;
    }
    for (final range in ranges) {
      final start = range.start.clamp(0, datumList.length);
      final end = range.end.clamp(0, datumList.length);
      for (var i = start; i < end; i++) {
        applySingle(context, mark, datumList[i], scale);
      }
    }
  }

  void applySingle(Context context, Mark mark, Datum datum, Scale scale) {
    final valueList = _pickRowV(datum);
    final posList = <DatumPosition>[];
    for (final value in valueList) {
      if (value == null) {
        continue;
      }
      final circular = _fullPolarCoordPosition(context, mark, scale, value);
      if (circular != null) {
        posList.add(circular);
        continue;
      }
      final band = ScaleAdapter.bandOf(scale, value);
      final mapped = ScaleAdapter.mapPosition(scale, value);
      if (mapped == null) {
        continue;
      }
      posList.add(DatumPosition(type: scale.scaleType, band: band, pos: Normalized(mapped), value: value));
    }
    if (isPosX) {
      datum.xList = posList;
    } else {
      datum.yList = posList;
    }
  }

  DatumPosition? _fullPolarCoordPosition(Context context, Mark mark, Scale scale, Object value) {
    if (dim != Dim.x || scale is! BandScale || ScaleAdapter.bandModeOf(scale) != BandMode.bb) {
      return null;
    }
    final coord = context.compositionRuntime.markCoordMap[mark];
    if (coord is! Polar || !(coord.endAngle - coord.startAngle).isFull || !_isUnitRange(scale)) {
      return null;
    }
    final count = scale.domain.length;
    final index = scale.indexOfDomain(value);
    if (count <= 0 || index < 0 || index >= count) {
      return null;
    }
    final start = index / count;
    final end = (index + 1) / count;
    return DatumPosition(
      type: scale.scaleType,
      band: ScaleBand(index: index, allBandCount: count, start: start, end: end),
      pos: Normalized(start),
      value: value,
    );
  }

  bool _isUnitRange(BandScale scale) {
    if (scale.range.length < 2) {
      return false;
    }
    return (scale.range.first - 0).abs() <= kAccuracy && (scale.range.last - 1).abs() <= kAccuracy;
  }

  @override
  Scale onBuildScale(context, mark, spec, domainValues, DataType? dataType) {
    return PositionScaleInfer.inferScale(context,mark, dim, domainValues, spec);
  }
}
