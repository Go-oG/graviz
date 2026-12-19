import 'dart:async';
import 'dart:convert';

import 'package:csv/csv.dart';

import 'task_pool_io.dart' if (dart.library.js_interop) 'task_pool_web.dart';

export 'isolate_task.dart' show IsolateTask, IsolateTaskException;

/// 可复用的任务管理器
///
/// 原生平台在后台 isolate 中执行任务，Web 端在当前事件循环中异步调度
final class IsolateManager extends TaskPool {
  static final IsolateManager shared = IsolateManager(debugName: 'graviz-shared-isolate');

  IsolateManager({super.workerCount, super.debugName});

  /// 解析 JSON 字符串
  FutureOr<dynamic> parseJson(String source) {
    return run<String, dynamic>(_parseJsonInIsolate, source);
  }

  /// 解析 JSON 字符串并转换为指定类型
  FutureOr<T> parseJsonAs<T>(String source) async {
    final value = await parseJson(source);
    return value as T;
  }

  /// 解析 CSV 字符串
  FutureOr<List<List<dynamic>>> parseCsv(
    String source, {
    IsolateCsvParseOptions options = const IsolateCsvParseOptions(),
  }) {
    final request = _CsvParseRequest(source: source, options: options);
    return run<_CsvParseRequest, List<List<dynamic>>>(_parseCsvInIsolate, request);
  }
}

/// CSV 解析配置
final class IsolateCsvParseOptions {
  final String fieldDelimiter;
  final bool autoDetect;
  final String quoteCharacter;
  final String? escapeCharacter;
  final bool skipEmptyLines;
  final bool parseHeaders;
  final bool dynamicTyping;

  const IsolateCsvParseOptions({
    this.fieldDelimiter = ',',
    this.autoDetect = true,
    this.quoteCharacter = '"',
    this.escapeCharacter,
    this.skipEmptyLines = true,
    this.parseHeaders = false,
    this.dynamicTyping = false,
  });

  Csv toCsv() {
    return Csv(
      fieldDelimiter: fieldDelimiter,
      autoDetect: autoDetect,
      quoteCharacter: quoteCharacter,
      escapeCharacter: escapeCharacter,
      skipEmptyLines: skipEmptyLines,
      parseHeaders: parseHeaders,
      dynamicTyping: dynamicTyping,
    );
  }
}

final class _CsvParseRequest {
  final String source;
  final IsolateCsvParseOptions options;

  const _CsvParseRequest({required this.source, required this.options});
}

dynamic _parseJsonInIsolate(String source) {
  return jsonDecode(source);
}

List<List<dynamic>> _parseCsvInIsolate(_CsvParseRequest request) {
  return request.options.toCsv().decode(request.source);
}
