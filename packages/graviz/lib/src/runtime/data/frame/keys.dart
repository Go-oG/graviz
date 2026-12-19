import 'package:graviz/graviz.dart';

extension DatumSeriesKeyExt on Datum {
  static const _defaultDims = <Dim>[Dim.series, Dim.style, Dim.shape, Dim.x, Dim.y];

  SeriesKey pickSeriesValue({List<Dim>? spec}) {
    if (series != null) {
      return series!;
    }
    for (final dim in const [Dim.style, Dim.shape]) {
      final attrValue = get(dim);
      if (attrValue == null) {
        continue;
      }
      if (attrValue is SeriesKey) {
        return attrValue;
      }
    }

    return rawSeriesKey(spec: spec);
  }

  /// 增量帧会同时包含已填充属性的旧行和刚编码的新行，图例需统一读取编码值。
  SeriesKey rawSeriesKey({List<Dim>? spec}) {
    if (spec == null || spec.isEmpty) spec = _defaultDims;
    for (final dim in spec) {
      final obj = rowDimData(dim);
      if (obj == null) {
        continue;
      }
      if (obj is SeriesKey) {
        return obj;
      }
      return SeriesKey(dim: dim, value: obj, index: -1);
    }

    return const SeriesKey(dim: Dim.series, value: "", index: -1);
  }
}

extension DatumPickExt on Datum {
  Normalized? pickX({bool useMax = true}) {
    if (useMax) {
      return xList.maxBy((a, b) => a.pos.compareTo(b.pos))?.pos;
    }
    return xList.minBy((a, b) => a.pos.compareTo(b.pos))?.pos;
  }

  Normalized? pickY({bool useMax = true}) {
    if (useMax) {
      return yList.maxBy((a, b) => a.pos.compareTo(b.pos))?.pos;
    }
    return yList.minBy((a, b) => a.pos.compareTo(b.pos))?.pos;
  }
}

final class SeriesKey implements Comparable<SeriesKey> {
  final int index;
  final Dim dim;
  final Object value;

  const SeriesKey({required this.index, required this.value, required this.dim});

  @override
  int compareTo(SeriesKey other) => index.compareTo(other.index);

  @override
  bool operator ==(Object other) {
    return identical(this, other) || other is SeriesKey && runtimeType == other.runtimeType && value == other.value;
  }

  @override
  int get hashCode => Object.hash(runtimeType, value);
}

final class GroupKey implements Comparable<GroupKey> {
  final int index;
  final Object key;

  const GroupKey(this.index, this.key);

  @override
  int compareTo(GroupKey other) => index.compareTo(other.index);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GroupKey && runtimeType == other.runtimeType && index == other.index && key == other.key;
  }

  @override
  int get hashCode => Object.hash(runtimeType, index, key);
}

final class ShapeKey {
  final int index;
  final ShapeSpec type;

  const ShapeKey(this.index, this.type);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ShapeKey && runtimeType == other.runtimeType && index == other.index && type == other.type;
  }

  @override
  int get hashCode => Object.hash(runtimeType, index, type);
}

final class DatumGroupKey {
  final List<Pair<Dim, Object>> entries;

  const DatumGroupKey(this.entries);

  bool get isEmpty => entries.isEmpty;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! DatumGroupKey) return false;
    if (entries.length != other.entries.length) return false;
    for (int i = 0; i < entries.length; i++) {
      final a = entries[i];
      final b = other.entries[i];
      if (a.first != b.first || a.second != b.second) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode {
    int hash = 17;
    for (final e in entries) {
      hash = 37 * hash + e.first.hashCode;
      hash = 37 * hash + e.second.hashCode;
    }
    return hash;
  }

  @override
  String toString() => entries.toString();
}

final class DatumPosition {
  final ScaleType type;
  final ScaleBand? band;
  final Normalized pos;
  final Object? value;

  const DatumPosition({required this.type, this.band, required this.pos, required this.value});

  DatumPosition copyWith({ScaleType? type, ScaleBand? band, Normalized? pos}) {
    return DatumPosition(type: type ?? this.type, band: band ?? this.band, pos: pos ?? this.pos, value: value);
  }

  static int comparePos(DatumPosition a, DatumPosition b) {
    return a.pos.compareTo(b.pos);
  }

  @override
  int get hashCode {
    return Object.hash(pos, type, band);
  }

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) {
      return true;
    }
    if (other is! DatumPosition) {
      return false;
    }

    return pos == other.pos && band == other.band && type == other.type;
  }
}
