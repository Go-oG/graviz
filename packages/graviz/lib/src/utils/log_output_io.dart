import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

export 'package:logger/logger.dart' show Level;

final _logger = Logger(
  level: kReleaseMode ? Level.info : Level.debug,
  printer: PrettyPrinter(
    stackTraceBeginIndex: 2,
    methodCount: 6,
    errorMethodCount: -1,
    lineLength: 140,
    colors: true,
    printEmojis: false,
    dateTimeFormat: DateTimeFormat.onlyTime,
  ),
);

void writeLog(Level level, Object content, StackTrace? stackTrace) {
  _logger.log(level, content, stackTrace: stackTrace);
}
