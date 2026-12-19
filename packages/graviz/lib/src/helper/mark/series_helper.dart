import 'package:graviz/graviz.dart';

/// 按照规则推断 [Datum] 的维度并回写
final class SeriesHelper {
  SeriesHelper._();

  static const defaultKey = SeriesKey(index: 0, value: '', dim: Dim.series);

  static Pair<Map<SeriesKey, List<LeafElement>>, List<SeriesKey>> group(List<LeafElement> elements) {
    return _groupInner(elements, (e) => e.datum);
  }

  static Pair<Map<SeriesKey, List<Datum>>, List<SeriesKey>> groupDatum(List<Datum> datumList) {
    return _groupInner(datumList, (e) => e);
  }

  static Pair<Map<SeriesKey, List<T>>, List<SeriesKey>> _groupInner<T>(List<T> objList, Fun2<T, Datum> datumFun) {
    final dim = _inferDim(objList, datumFun);
    final keyMap = <Object, SeriesKey>{};
    final groupMap = <SeriesKey, List<T>>{};
    final keys = <SeriesKey>[];
    for (final obj in objList) {
      final datum = datumFun(obj);
      final key = _resolveKey(datum, dim, keyMap);
      datum.series = key;
      final list = groupMap.putIfAbsent(key, () {
        keys.add(key);
        return <T>[];
      });
      list.add(obj);
    }
    return Pair(groupMap, keys);
  }

  /// 推断用于分组的维度
  ///
  /// 遍历 [Dim.series, Dim.style, Dim.shape]，统计每个维度在所有元素中有非空值的数量，
  /// 选择覆盖率最高的维度。优先检查 [Datum.rowDimData]（原始数据），
  /// 再检查  [datum]  上已赋值的属性（如 [Datum.series]），避免将已赋值的 [SeriesKey] 误判为原始数据。
  static Dim? _inferDim<T>(List<T> objList, Fun2<T, Datum> datumFun) {
    if (objList.isEmpty) return null;

    const dims = [Dim.series, Dim.style, Dim.shape];

    // 第一轮：按 rowDimData（原始数据）统计覆盖率
    Dim? bestDim;
    int bestCount = 0;
    for (final dim in dims) {
      int count = 0;
      for (final obj in objList) {
        final datum = datumFun(obj);
        if (datum.rowDimData(dim) != null) {
          count++;
        }
      }
      if (count > bestCount) {
        bestCount = count;
        bestDim = dim;
      }
    }
    if (bestCount > 0) return bestDim;

    // 第二轮：如果没有任何 rowDimData，回退检查 datum 上已赋值的属性
    for (final dim in dims) {
      int count = 0;
      for (final obj in objList) {
        final datum = datumFun(obj);
        if (_pickDatumAttr(datum, dim) != null) {
          count++;
        }
      }
      if (count > bestCount) {
        bestCount = count;
        bestDim = dim;
      }
    }
    return bestCount > 0 ? bestDim : null;
  }

  /// 仅获取  [datum]  上已赋值的属性值（不读取 rowDimData）
  static Object? _pickDatumAttr(Datum datum, Dim dim) {
    if (dim == Dim.series) return datum.series;
    if (dim == Dim.style) return datum.style;
    if (dim == Dim.shape) return datum.shape;
    return null;
  }

  static SeriesKey _resolveKey(Datum datum, Dim? dim, Map<Object, SeriesKey> keyMap) {
    if (dim == null) {
      return defaultKey;
    }

    final value = datum.get(dim) ?? datum.rowDimData(dim) ?? '';
    if (value is SeriesKey) {
      return value;
    }
    return keyMap.putIfAbsent(value, () => SeriesKey(index: keyMap.length, value: value, dim: dim));
  }
}
