import 'dart:async';

import 'package:csv/csv.dart';
import 'package:graviz/graviz.dart';

CSVDataProvider csvData(
  String csvData, {
  List<DataTransform<Map<String, Object?>>>? transform,
  String delimiter = ',',
  int isolateThreshold = 512 * 1024,
  IsolateManager? isolateManager,
}) => CSVDataProvider(
  csvData,
  transform: transform ?? const [],
  delimiter: delimiter,
  isolateThreshold: isolateThreshold,
  isolateManager: isolateManager,
);

abstract class BaseCsvDataProvider<D> extends AdapterDataProvider<String, D> {
  final String csvData;
  final String delimiter;
  final bool trim;
  final bool skipEmptyLine;

  BaseCsvDataProvider(
    this.csvData, {
    this.delimiter = ",",
    this.trim = true,
    this.skipEmptyLine = true,
    super.isolateThreshold,
    super.isolateManager,
    super.idGetter,
    super.transform,
    super.syncEvent,
    super.mergeDuration,
  });

  @override
  FutureOr<String> onFetchSource() => csvData;
}

class CSVDataProvider extends BaseCsvDataProvider<Map<String, Object?>> {
  CSVDataProvider(
    super.csvData, {
    super.delimiter,
    super.trim,
    super.skipEmptyLine,
    super.isolateThreshold,
    super.isolateManager,
    super.idGetter,
    super.transform,
    super.syncEvent,
    super.mergeDuration,
  });

  @override
  FutureOr<List<Map<String, Object?>>> onConvertData(String source) async {
    if (source.isEmpty) {
      return const [];
    }
    if (!shouldUseIsolate(source)) {
      return _buildCsvData(source, delimiter: delimiter, trim: trim, skipEmptyLine: skipEmptyLine);
    }
    try {
      return await (isolateManager ?? IsolateManager.shared).run<_CsvParseRequest, List<Map<String, Object?>>>(
        _parseCsvInIsolate,
        _CsvParseRequest(csvData: source, delimiter: delimiter, trim: trim, skipEmptyLine: skipEmptyLine),
      );
    } catch (e, s) {
      logE(e, s);
    }
    return const [];
  }
}

List<Map<String, Object?>> _buildCsvData(
  String csvData, {
  required String delimiter,
  required bool trim,
  required bool skipEmptyLine,
}) {
  final rows = _csvDecoder(delimiter: delimiter, trim: trim, skipEmptyLine: skipEmptyLine).decodeWithHeaders(csvData);
  if (rows.isEmpty) return [];
  final List<Map<String, Object?>> result = [];
  for (final row in rows) {
    if (row.length != row.headerMap.length) continue;
    final map = <String, Object?>{};
    for (final entry in row.headerMap.entries) {
      map[entry.key] = row[entry.value];
    }
    result.add(map);
  }
  return result;
}

List<Map<String, Object?>> _parseCsvInIsolate(_CsvParseRequest request) {
  return _buildCsvData(
    request.csvData,
    delimiter: request.delimiter,
    trim: request.trim,
    skipEmptyLine: request.skipEmptyLine,
  );
}

Csv _csvDecoder({required String delimiter, required bool trim, required bool skipEmptyLine}) {
  return Csv(
    fieldDelimiter: delimiter,
    autoDetect: false,
    skipEmptyLines: skipEmptyLine,
    decoderTransform: (cell, index, header) => _convertCsvData(cell, index, header, trim),
  );
}

Object? _convertCsvData(dynamic cell, int index, String? header, bool trim) {
  if (cell is! String) {
    return cell;
  }
  final value = trim ? cell.trim() : cell;
  if (header == null) {
    return value;
  }
  return _parseCsvValue(value);
}

Object? _parseCsvValue(String s) {
  num? value = _parseCsvOfNum(s);
  if (value != null) {
    return value;
  }

  var time = DateTime.tryParse(s);
  if (time != null) {
    return time;
  }
  if (s.isEmpty) {
    return null;
  }
  return s;
}

num? _parseCsvOfNum(String s) {
  int? i = int.tryParse(s);
  if (i != null) {
    return i;
  }

  double? d = double.tryParse(s);
  if (d == null) {
    return null;
  }
  i = d.toInt();
  if ((d - i).abs() <= 0.00000000001) {
    return i;
  }
  return d;
}

final class _CsvParseRequest {
  final String csvData;
  final String delimiter;
  final bool trim;
  final bool skipEmptyLine;

  const _CsvParseRequest({
    required this.csvData,
    required this.delimiter,
    required this.trim,
    required this.skipEmptyLine,
  });
}
