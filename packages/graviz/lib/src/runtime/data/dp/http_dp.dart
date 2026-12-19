import 'dart:async';
import 'dart:convert';

import 'package:graviz/graviz.dart';
import 'package:http/http.dart' as http;

/// 通过 [converter] 将 HTTP 响应正文转换为数据列表
/// 需要将 JSON 或 CSV 解析为 Map 时可使用 [HttpDataProvider.map]
class HttpDataProvider<D> extends AdapterDataProvider<String, D> {
  final String url;

  /// 接收按 [encoding] 解码后的完整正文，同步或异步返回数据列表，空正文直接返回空列表
  final DataConverter<String, D> converter;
  final Map<String, String> header;
  final Encoding encoding;
  final Duration timeout;

  HttpDataProvider({
    required this.url,
    required this.converter,
    this.header = const {},
    this.encoding = utf8,
    this.timeout = const Duration(seconds: 30),
    super.idGetter,
    super.transform,
    super.syncEvent,
    super.mergeDuration,
    super.isolateManager,
    super.isolateThreshold,
  });

  /// 将 JSON 或 CSV 解析为 Map 列表，未指定 [useJson] 时自动识别格式
  static HttpDataProvider<Map<String, Object?>> map({
    required String url,
    bool? useJson,
    String delimiter = ',',
    String arrayItemKey = 'key',
    Map<String, String> header = const {},
    Encoding encoding = utf8,
    Duration timeout = const Duration(seconds: 30),
    Fun2<Map<String, Object?>, String>? idGetter,
    List<DataTransform<Map<String, Object?>>> transform = const [],
    bool syncEvent = false,
    Duration mergeDuration = Duration.zero,
    IsolateManager? isolateManager,
    int isolateThreshold = DataProvider.defaultIsolateThreshold,
  }) {
    return HttpDataProvider<Map<String, Object?>>(
      url: url,
      header: header,
      encoding: encoding,
      timeout: timeout,
      idGetter: idGetter,
      transform: transform,
      syncEvent: syncEvent,
      mergeDuration: mergeDuration,
      isolateManager: isolateManager,
      isolateThreshold: isolateThreshold,
      converter: (source) async {
        if (useJson ?? looksLikeJsonString(source)) {
          final json = JsonDataProvider(
            source,
            arrayItemKey: arrayItemKey,
            isolateManager: isolateManager,
            isolateThreshold: isolateThreshold,
          );
          try {
            // 自动识别大文本时只检查结构，避免在主线程预先解码整个 JSON。
            if (useJson == true || json.shouldUseIsolate(source) || isJsonString(source)) {
              return await json.onBuildDataTable();
            }
          } finally {
            json.dispose();
          }
        }
        final csv = CSVDataProvider(
          source,
          delimiter: delimiter,
          isolateManager: isolateManager,
          isolateThreshold: isolateThreshold,
        );
        try {
          return await csv.onBuildDataTable();
        } finally {
          csv.dispose();
        }
      },
    );
  }

  @override
  FutureOr<String> onFetchSource() => fetchData();

  @override
  FutureOr<List<D>> onConvertData(String source) => source.isEmpty ? <D>[] : converter(source);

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

HttpDataProvider<Map<String, Object?>> urlData(
  String url, {
  List<DataTransform<Map<String, Object?>>>? transform,
  Encoding encoding = utf8,
}) => HttpDataProvider.map(url: url, transform: transform ?? const [], encoding: encoding);
