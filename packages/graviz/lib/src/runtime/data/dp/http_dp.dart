import 'dart:async';
import 'dart:convert';

import 'package:graviz/graviz.dart';
import 'package:http/http.dart' as http;

class HttpDataProvider extends DataProvider<Map<String, Object?>> {
  final String url;
  final bool? useJson;
  final String delimiter;
  final Map<String, String> header;
  final String arrayItemKey;
  final Encoding encoding;
  final Duration timeout;

  HttpDataProvider({
    required this.url,
    this.useJson,
    this.delimiter = ",",
    this.header = const {},
    this.arrayItemKey = "key",
    this.encoding = utf8,
    this.timeout = const Duration(seconds: 30),
    super.idGetter,
    super.transform,
    super.syncEvent,
    super.mergeDuration,
    super.isolateManager,
    super.isolateThreshold,
  });

  @override
  FutureOr<List<Map<String, Object?>>> onBuildDataTable() async {
    String data = await fetchData();
    if (data.isEmpty) {
      return const [];
    }

    if (useJson == null) {
      // 大文本避免在 UI 线程做一次完整 jsonDecode，仅按结构前缀路由；
      // 真正解析仍交给 JsonDataProvider 的 isolate 路径
      final jsonPayload = shouldUseIsolate(data) ? looksLikeJsonString(data) : isJsonString(data);
      if (jsonPayload) {
        return JsonDataProvider(data, arrayItemKey: arrayItemKey).onBuildDataTable();
      }
      return CSVDataProvider(data, delimiter: delimiter).onBuildDataTable();
    }
    if (useJson!) {
      return JsonDataProvider(data, arrayItemKey: arrayItemKey).onBuildDataTable();
    }
    return CSVDataProvider(data, delimiter: delimiter).onBuildDataTable();
  }

  FutureOr<String> fetchData() async {
    final uri = Uri.parse(url.trim());
    final client = http.Client();
    try {
      final response = await client.get(uri, headers: header).timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw http.ClientException('HTTP ${response.statusCode}', uri);
      }
      return encoding.decode(response.bodyBytes);
    } finally {
      client.close();
    }
  }
}

HttpDataProvider urlData(
  String url, {
  List<DataTransform<Map<String, Object?>>>? transform,
  Encoding encoding = utf8,
}) => HttpDataProvider(url: url, transform: transform ?? const [], encoding: encoding);
