import 'package:graviz/graviz.dart';

abstract class GroupUtil {
  GroupUtil._();

  static String groupKey(Iterable<dynamic> valueList) {
    var builder = StringBuffer();
    for (final value in valueList) {
      final encoded = _encodeKeyValue(value);
      builder
        ..write(encoded.length)
        ..write(':')
        ..write(encoded);
    }
    return builder.toString();
  }

  static String _encodeKeyValue(Object? value) {
    final String type;
    final String text;
    if (value == null) {
      type = 'null';
      text = '';
    } else if (value is DateTime) {
      type = 'DateTime';
      text = '${value.isUtc ? 1 : 0}:${value.microsecondsSinceEpoch}';
    } else if (value is num) {
      // 数值相等的整数和浮点数使用同一个键，避免平台类型表示影响分组
      type = 'num';
      final numericText = value.toString();
      text = value == 0
          ? '0'
          : numericText.endsWith('.0')
          ? numericText.substring(0, numericText.length - 2)
          : numericText;
    } else if (value is String) {
      type = 'String';
      text = value;
    } else if (value is Iterable) {
      type = 'Iterable';
      text = value.map(_encodeKeyValue).join(',');
    } else {
      type = value.runtimeType.toString();
      text = value.toString();
    }
    return '${type.length}:$type${text.length}:$text';
  }

  static Pair<Map<String, List<DataRow>>, List<Object>> groupDataRows(DataTable input, List<Dim> groupBy) {
    Map<String, List<DataRow>> groupMap = {};
    List<String> keyList = [];
    for (var item in input) {
      var key = groupKey(groupBy.map((e) => item[e]));
      if (!groupMap.containsKey(key)) {
        groupMap[key] = [];
        keyList.add(key);
      }
      groupMap[key]!.add(item);
    }
    return Pair(groupMap, keyList);
  }

  static Map<SeriesKey, List<Datum>> groupDatumBySeries(List<Datum> input) {
    Map<SeriesKey, List<Datum>> groupMap = {};
    for (var datum in input) {
      final sv = datum.pickSeriesValue();
      var list = groupMap[sv];
      if (list == null) {
        list = [];
        groupMap[sv] = list;
      }
      list.add(datum);
    }
    return groupMap;
  }
}
