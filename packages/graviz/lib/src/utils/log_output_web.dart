import 'package:flutter/foundation.dart';

enum Level { trace, debug, info, warning, error }

void writeLog(Level level, Object content, StackTrace? stackTrace) {
  if (!kDebugMode || level == Level.trace) {
    return;
  }
  debugPrint('[${level.name}] $content');
  if (stackTrace != null) {
    debugPrintStack(stackTrace: stackTrace);
  }
}
