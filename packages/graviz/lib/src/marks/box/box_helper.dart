import 'package:graviz/graviz.dart';

final class BoxHelper {
  static const int secondaryPointCount = 2;

  const BoxHelper();

  static BoxLayoutResult? compute({required Datum datum, required BoxType boxType}) {
    final xMain = _mainValuesOf(datum.xList, boxType);
    final yMain = _mainValuesOf(datum.yList, boxType);

    if (xMain == null && yMain == null) {
      logW("当前数据维度不满足对应要求");
      return null;
    }

    if (xMain != null && yMain != null) {
      if (datum.xList.length == datum.yList.length) {
        logW("当前数据无法判断Box统计值所在维度");
        return null;
      }
      if (datum.xList.length > datum.yList.length) {
        final yRange = _rangeOf(datum.yList);

        return yRange == null ? null : BoxLayoutResult(xMain, yRange);
      }
      final xRange = _rangeOf(datum.xList);
      return xRange == null ? null : BoxLayoutResult(xRange, yMain);
    }

    if (yMain != null) {
      final xRange = _rangeOf(datum.xList);
      return xRange == null ? null : BoxLayoutResult(xRange, yMain);
    }

    final yRange = _rangeOf(datum.yList);
    return yRange == null ? null : BoxLayoutResult(xMain!, yRange);
  }

  static List<Normalized>? _mainValuesOf(List<DatumPosition> list, BoxType boxType) {
    if (list.length < boxType.minCount) {
      return null;
    }
    final result = <Normalized>[];
    for (var i = 0; i < list.length; i++) {
      final value = list[i].pos;
      if (!value.isFinite) {
        if (i < boxType.minCount) {
          return null;
        }
        continue;
      }
      result.add(value);
    }
    return result;
  }

  static List<Normalized>? _rangeOf(List<DatumPosition> list) {
    if (list.isEmpty) {
      return null;
    }

    if (list.length == 1) {
      return _singlePositionRange(list.first);
    }

    Normalized? min;
    Normalized? max;
    final mergeBand = _shouldMergeBand(list);
    for (final item in list) {
      final extent = mergeBand && item.band != null
          ? normalizedExtent(item.band!.start, item.band!.end)
          : [item.pos, item.pos];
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
    return [min, max].take(secondaryPointCount).toList();
  }

  static List<Normalized>? _singlePositionRange(DatumPosition pos) {
    if (!pos.pos.isFinite) {
      return null;
    }
    final band = pos.band;
    if (pos.type.isCategory && band != null) {
      if (!band.start.isFinite || !band.end.isFinite) {
        return null;
      }
      return normalizedExtent(band.start, band.end);
    }
    return [pos.pos, pos.pos];
  }

  static bool _shouldMergeBand(List<DatumPosition> list) {
    final firstBand = list.first.band;
    if (!list.first.type.isCategory || firstBand == null) {
      return false;
    }
    for (final item in list) {
      final band = item.band;
      if (band == null || !item.type.isCategory) {
        return false;
      }
      if (band != firstBand) {
        return true;
      }
    }
    return false;
  }
}

final class BoxLayoutResult {
  final List<Normalized> xList;
  final List<Normalized> yList;

  const BoxLayoutResult(this.xList, this.yList);
}
