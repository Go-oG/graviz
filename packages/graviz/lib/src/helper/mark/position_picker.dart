import 'package:graviz/graviz.dart';

final class PositionPicker {
  const PositionPicker();

  static Normalized? pick(Datum datum, Scale? scale, {required bool isX}) {
    final list = isX ? datum.xList : datum.yList;
    if (list.isEmpty) {
      return null;
    }

    final scaleType = scale == null ? list.first.type : scale.scaleType;
    if (scaleType.isCategory) {
      if (_usePositionExtent(scale)) {
        return _centerOfPositions(list);
      }
      return _centerOf(list);
    }
    if (scaleType.isContinuous) {
      return _farthestFromBaseline(list, _baseline(scale));
    }
    return _maxPosition(list);
  }

  static NormalizedRange? range(Datum datum, Scale? scale, {required bool isX}) {
    final list = isX ? datum.xList : datum.yList;
    if (list.isEmpty) {
      return null;
    }

    final scaleType = scale == null ? list.first.type : scale.scaleType;
    if (scaleType.isCategory) {
      if (_usePositionExtent(scale)) {
        return _positionRange(list);
      }
      final center = _centerOf(list);
      return center == null ? null : NormalizedRange(center, center);
    }

    return _positionRange(list);
  }

  static Normalized? pickPosition(DatumPosition? position, Scale? scale) {
    if (position == null) {
      return null;
    }

    final scaleType = scale == null ? position.type : scale.scaleType;
    if (scaleType.isCategory && !_usePositionExtent(scale)) {
      final band = position.band;
      if (band != null) {
        return _finite(band.center);
      }
    }
    return _finite(position.pos);
  }

  static bool _usePositionExtent(Scale? scale) {
    return scale is BandScale && ScaleAdapter.bandModeOf(scale) == BandMode.bb;
  }

  static Normalized? _finite(Normalized value) {
    return value.isFinite ? value : null;
  }

  static NormalizedRange? _positionRange(List<DatumPosition> list) {
    Normalized? min;
    Normalized? max;
    for (final item in list) {
      final pos = item.pos;
      if (!pos.isFinite) {
        continue;
      }
      if (min == null || pos < min) {
        min = pos;
      }
      if (max == null || pos > max) {
        max = pos;
      }
    }
    if (min == null || max == null) {
      return null;
    }
    return NormalizedRange(min, max);
  }

  static Normalized _baseline(Scale? scale) {
    if (scale is TimeScale) {
      final mapped = scale.map(scale.startTime);
      return mapped is num && mapped.isFinite ? Normalized(mapped.toDouble()) : Normalized.zero;
    }
    if (scale is ContinuousScale) {
      num baseline = 0;
      if (!ScaleAdapter.containsDomain(scale, 0)) {
        baseline = ScaleAdapter.domainMax(scale) < 0 ? ScaleAdapter.domainMax(scale) : ScaleAdapter.domainMin(scale);
      }
      final mapped = scale.map(baseline);
      return mapped is num && mapped.isFinite ? Normalized(mapped.toDouble()) : Normalized.zero;
    }
    return Normalized.zero;
  }

  static Normalized? _farthestFromBaseline(List<DatumPosition> list, Normalized baseline) {
    Normalized? result;
    double? maxDistance;
    for (final item in list) {
      final pos = item.pos;
      if (!pos.isFinite) {
        continue;
      }
      final distance = (pos - baseline).abs();
      if (maxDistance == null || distance > maxDistance || (distance == maxDistance && pos > result!)) {
        maxDistance = distance;
        result = pos;
      }
    }
    return result;
  }

  static Normalized? _centerOf(List<DatumPosition> list) {
    Normalized? min;
    Normalized? max;
    for (final item in list) {
      final band = item.band;
      final extent = band == null ? [item.pos, item.pos] : normalizedExtent(band.start, band.end);
      final start = extent.first;
      final end = extent.last;
      if (!start.isFinite || !end.isFinite) {
        continue;
      }
      if (min == null || start < min) {
        min = start;
      }
      if (max == null || end > max) {
        max = end;
      }
    }
    if (min == null || max == null) {
      return null;
    }
    return (min + max) / 2;
  }

  static Normalized? _centerOfPositions(List<DatumPosition> list) {
    final range = _positionRange(list);
    if (range == null) {
      return null;
    }
    return (range.minValue + range.maxValue) / 2;
  }

  static Normalized? _maxPosition(List<DatumPosition> list) {
    return list.where((e) => e.pos.isFinite).maxBy((a, b) => a.pos.compareTo(b.pos))?.pos;
  }
}
