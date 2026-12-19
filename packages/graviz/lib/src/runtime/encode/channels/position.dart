import 'dart:math' as math;

import 'package:graviz/graviz.dart';

///对于位置的映射,相同维度的数据都是同一个映射
class PositionChannel extends Channel implements RangeFillChannel {
  late final bool isPosX;

  PositionChannel(super.encoder) {
    isPosX = Dim.xDimSet.contains(encoder.dim);
  }

  @override
  Iterable<Object?> domainValueOf(Datum datum) => datum.rowData.resolvePosValues(isPosX);

  @override
  void fillDatumAttr(Context context, Mark mark, List<Datum> datumList) {
    final scale = context.scaleManager.get(mark, encoder);
    if (scale == null || datumList.isEmpty) {
      return;
    }

    if (runtimeType == PositionChannel &&
        scale is LinearScale &&
        scale.runtimeType == LinearScale &&
        scale.interpolate == ScaleUtils.createInterpolateValue) {
      _fillLinear(context, mark, datumList, scale);
    } else {
      for (final datum in datumList) {
        applySingle(context, mark, datum, scale);
      }
    }
  }

  void _fillLinear(Context context, Mark mark, List<Datum> rows, LinearScale scale) {
    // 缓存只在本轮映射中有效。重复值共享不可变的位置，列表仍归各行独占。
    final cache = List<DatumPosition?>.filled(math.min(rows.length, 2048), null);
    final key = isPosX ? Dim.x : Dim.y;
    for (final datum in rows) {
      final row = datum.rowData;
      final value = row[key];
      if (value is! num || !value.isFinite || row.hasPositionBounds(isPosX)) {
        applySingle(context, mark, datum, scale);
        continue;
      }
      final slot = value.hashCode % cache.length;
      var position = cache[slot];
      if (position == null || !identical(position.value, value)) {
        final mapped = ScaleAdapter.mapPosition(scale, value);
        if (mapped == null || !mapped.isFinite) {
          _setPositions(datum, []);
          continue;
        }
        position = cache[slot] = DatumPosition(type: scale.scaleType, pos: Normalized(mapped), value: value);
      }
      _setPositions(datum, [position]);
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
    final valueList = domainValueOf(datum);
    final posList = <DatumPosition>[];
    for (final value in valueList) {
      if (value == null || (value is num && !value.isFinite)) {
        continue;
      }
      final circular = _fullPolarCoordPosition(context, mark, scale, value);
      if (circular != null) {
        posList.add(circular);
        continue;
      }
      final band = ScaleAdapter.bandOf(scale, value);
      // 居中模式已取得 band，无需让 mapPosition 再查询索引并构造同一个 band。
      final mapped = band != null && ScaleAdapter.bandModeOf(scale) == BandMode.cc
          ? band.center.value
          : ScaleAdapter.mapPosition(scale, value);
      if (mapped == null || !mapped.isFinite) {
        continue;
      }
      posList.add(DatumPosition(type: scale.scaleType, band: band, pos: Normalized(mapped), value: value));
    }
    _setPositions(datum, posList);
  }

  void _setPositions(Datum datum, List<DatumPosition> posList) {
    if (isPosX) {
      datum.xList = posList;
    } else {
      datum.yList = posList;
    }
  }

  DatumPosition? _fullPolarCoordPosition(Context context, Mark mark, Scale scale, Object value) {
    if (!isPosX || scale is! BandScale || ScaleAdapter.bandModeOf(scale) != BandMode.bb) {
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
  Scale onBuildScale(Context context, Mark mark, ScaleSpec? spec, UniqueList<Object> domainValues, DataType? dataType) {
    final expand = context.scaleManager.needsDomainExtension(
      ScaleBinding(mark: mark, encoder: encoder),
      spec,
      domainValues,
    );
    return PositionScaleInfer.inferScale(context, mark, dim, domainValues, spec, includeData: expand);
  }
}
