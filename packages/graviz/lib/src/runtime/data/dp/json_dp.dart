import 'dart:async';
import 'dart:convert';

import 'package:graviz/graviz.dart';

class JsonDataProvider extends DataProvider<Map<String, Object?>> {
  final String jsonData;
  final String arrayItemKey;

  JsonDataProvider(
    this.jsonData, {
    this.arrayItemKey = 'key',
    super.idGetter,
    super.syncEvent,
    super.transform,
    super.isolateThreshold,
    super.isolateManager,
  });

  @override
  FutureOr<List<Map<String, Object?>>> onBuildDataTable() async {
    if (jsonData.isEmpty) {
      return [];
    }

    try {
      if (shouldUseIsolate(jsonData)) {
        return await (isolateManager ?? IsolateManager.shared).run<_JsonParseRequest, List<Map<String, Object?>>>(
          _parseJsonInIsolate,
          _JsonParseRequest(jsonData: jsonData, arrayItemKey: arrayItemKey),
        );
      }
      return _buildJsonData(jsonData, arrayItemKey);
    } catch (e, s) {
      logE(e, s);
    }
    return const [];
  }
}

JsonDataProvider jsonData(
  String json, {
  List<DataTransform<Map<String, Object?>>>? transform,
  String arrayItemKey = 'key',
  int isolateThreshold = 512 * 1024,
  IsolateManager? isolateManager,
}) => JsonDataProvider(
  json,
  transform: transform ?? const [],
  arrayItemKey: arrayItemKey,
  isolateThreshold: isolateThreshold,
  isolateManager: isolateManager,
);

List<Map<String, Object?>> _parseJsonInIsolate(_JsonParseRequest request) {
  return _buildJsonData(request.jsonData, request.arrayItemKey);
}

List<Map<String, Object?>> _buildJsonData(String json, String arrayItemKey) {
  dynamic rawMap = const JsonDecoder().convert(json);

  List<Map<String, Object?>> resultList = [];
  if (rawMap is List) {
    for (var item in rawMap) {
      if (item is Map) {
        final data = _parseProviderMap(item);
        if (data != null) {
          resultList.add(data);
        }
        continue;
      }

      /// 单一对象
      resultList.add({arrayItemKey: item});
    }
  } else if (rawMap is Map) {
    final data = _parseProviderMap(rawMap);
    if (data != null) {
      resultList.add(data);
    }
  }
  return resultList;
}

Map<String, Object?>? _parseProviderMap(Map<dynamic, dynamic> rawMap) {
  final Map<String, Object?> dataMap = {};
  for (final entry in rawMap.entries) {
    if (entry.key is String) {
      dataMap[entry.key] = entry.value;
    }
  }
  if (dataMap.isEmpty) {
    return null;
  }
  return dataMap;
}

final class _JsonParseRequest {
  final String jsonData;
  final String arrayItemKey;

  const _JsonParseRequest({required this.jsonData, required this.arrayItemKey});
}
