import 'package:graviz/graviz.dart';

enum IntervalDimRole { bandLike, valueLike, rangeLike }

final class IntervalHelper {
  const IntervalHelper();

  static List<Normalized>? compute({
    required Datum datum,
    required Scale scale,
    required bool isX,
    AxisDim? visualAxis,
    double? contentLength,
  }) {
    final scaleType = scale.scaleType;
    final baseline = _baseline(scale);
    final list = isX ? datum.xList : datum.yList;
    final range = _computeDimRange(scaleType, baseline, list);
    return _limitRange(
      range,
      scaleType: scaleType,
      baseline: baseline,
      list: list,
      datum: datum,
      isX: isX,
      visualAxis: visualAxis,
      contentLength: contentLength,
    );
  }

  static Normalized _baseline(Scale scale) {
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

  static List<Normalized>? _computeDimRange(ScaleType scaleType, Normalized baseline, List<DatumPosition> list) {
    if (list.isEmpty) {
      return null;
    }
    if (list.length == 1) {
      return _positionExtent(list.first, scaleType: scaleType, baseline: baseline);
    }
    return _mergePositionList(list, scaleType);
  }

  static List<Normalized>? _mergePositionList(List<DatumPosition> list, ScaleType scaleType) {
    Normalized? min;
    Normalized? max;
    final mergeBand = _shouldMergeBand(list, scaleType);

    for (final item in list) {
      final extent = mergeBand && item.band != null
          ? normalizedExtent(item.band!.start, item.band!.end)
          : [item.pos, item.pos];
      final a = extent[0];
      final b = extent[1];
      if (!a.isFinite || !b.isFinite) {
        continue;
      }
      if (min == null || a < min) {
        min = a;
      }
      if (max == null || b > max) {
        max = b;
      }
    }
    if (min == null || max == null) {
      return null;
    }
    return [min, max];
  }

  static bool _shouldMergeBand(List<DatumPosition> list, ScaleType scaleType) {
    if (!scaleType.isCategory || list.length <= 1) {
      return false;
    }
    final firstBand = list.first.band;
    if (firstBand == null) {
      return false;
    }
    for (final item in list) {
      final band = item.band;
      if (band == null) {
        return false;
      }
      if (band != firstBand) {
        return true;
      }
    }
    return false;
  }

  static List<Normalized>? _positionExtent(
    DatumPosition pos, {
    required ScaleType scaleType,
    required Normalized baseline,
  }) {
    if (scaleType.isCategory) {
      final band = pos.band;
      return band == null ? [pos.pos, pos.pos] : normalizedExtent(band.start, band.end);
    }
    if (!scaleType.isContinuous) {
      return [pos.pos, pos.pos];
    }
    if (!pos.pos.isFinite || !baseline.isFinite) {
      return null;
    }
    return normalizedExtent(baseline, pos.pos);
  }

  static List<Normalized>? _limitRange(
    List<Normalized>? range, {
    required ScaleType scaleType,
    required Normalized baseline,
    required List<DatumPosition> list,
    required Datum datum,
    required bool isX,
    required AxisDim? visualAxis,
    required double? contentLength,
  }) {
    if (range == null || (!scaleType.isCategory && !scaleType.isContinuous)) {
      return range;
    }
    if (contentLength == null || contentLength <= 0 || !contentLength.isFinite) {
      return range;
    }

    final start = range.first;
    final end = range.last;
    if (!start.isFinite || !end.isFinite) {
      return range;
    }

    final currentSize = (end - start).abs();
    double? targetSize;

    final usesWidth = visualAxis?.isX ?? isX;
    final fixedSize = usesWidth ? datum.width : datum.height;
    final minSize = usesWidth ? datum.minWidth : datum.minHeight;
    if (fixedSize != null && fixedSize >= 0 && fixedSize.isFinite) {
      targetSize = fixedSize / contentLength;
      if (minSize != null && minSize > 0 && minSize.isFinite) {
        final minRange = minSize / contentLength;
        if (targetSize < minRange) {
          targetSize = minRange;
        }
      }
    } else {
      final maxSize = usesWidth ? datum.maxWidth : datum.maxHeight;
      targetSize = currentSize;

      if (maxSize != null && maxSize > 0 && maxSize.isFinite) {
        final maxRange = maxSize / contentLength;
        if (targetSize > maxRange) {
          targetSize = maxRange;
        }
      }

      if (minSize != null && minSize > 0 && minSize.isFinite) {
        var minRange = minSize / contentLength;
        if (maxSize != null && maxSize > 0 && maxSize.isFinite) {
          final maxRange = maxSize / contentLength;
          if (minRange > maxRange) {
            minRange = maxRange;
          }
        }
        if (targetSize < minRange) {
          targetSize = minRange;
        }
      }
    }

    if (currentSize == targetSize) {
      return range;
    }
    if (scaleType.isContinuous) {
      return _resizeContinuousRange(range, targetSize: targetSize, baseline: baseline, list: list);
    }
    final center = ((start + end) / 2).value;
    final half = targetSize / 2;
    return normalizedExtent(Normalized(center - half), Normalized(center + half));
  }

  static List<Normalized> _resizeContinuousRange(
    List<Normalized> range, {
    required double targetSize,
    required Normalized baseline,
    required List<DatumPosition> list,
  }) {
    final start = range.first;
    final end = range.last;
    final anchor = _continuousAnchor(start, end, baseline);
    if (anchor == null) {
      final center = ((start + end) / 2).value;
      final half = targetSize / 2;
      return normalizedExtent(Normalized(center - half), Normalized(center + half));
    }
    final direction = _continuousDirection(list, baseline);
    final other = Normalized(anchor.value + targetSize * direction);
    return normalizedExtent(anchor, other);
  }

  static Normalized? _continuousAnchor(Normalized start, Normalized end, Normalized baseline) {
    if (!baseline.isFinite) {
      return null;
    }
    if (start == baseline || end == baseline) {
      return baseline;
    }
    return null;
  }

  static double _continuousDirection(List<DatumPosition> list, Normalized baseline) {
    Normalized? farthest;
    double? maxDistance;
    for (final item in list) {
      final pos = item.pos;
      if (!pos.isFinite) {
        continue;
      }
      final distance = (pos - baseline).abs();
      if (maxDistance == null || distance > maxDistance) {
        maxDistance = distance;
        farthest = pos;
      }
    }
    if (farthest != null && farthest != baseline) {
      return farthest > baseline ? 1 : -1;
    }
    for (final item in list) {
      final value = item.value;
      if (value is num && value < 0) {
        return -1;
      }
    }
    return 1;
  }
}
