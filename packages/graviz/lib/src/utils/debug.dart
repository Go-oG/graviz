import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:logger/logger.dart';

bool get isDebug => kDebugMode;

extension ViewDebugExt on ViewNode {
  ///=========Debug 绘制相关方法===============
  void debugDraw(
    Canvas2 canvas,
    Offset offset, {
    Color color = const Color(0xFF673AB7),
    bool fill = true,
    double r = 6,
    bool ignoreMode = false,
  }) {
    if (!_canDebugDraw(ignoreMode)) {
      return;
    }
    final path = Path();
    path.addOval(Rect.fromCircle(center: offset, radius: r));
    debugDrawPath(canvas, path, fill: fill, ignoreMode: ignoreMode);
  }

  void debugDrawRect(
    Canvas2 canvas,
    Rect rect, {
    Color color = const Color(0xFF673AB7),
    bool fill = false,
    bool ignoreMode = false,
  }) {
    if (!_canDebugDraw(ignoreMode)) {
      return;
    }
    final path = Path();
    path.addRect(rect);
    debugDrawPath(canvas, path, fill: fill, ignoreMode: ignoreMode);
  }

  void debugDrawRulerLine(Canvas2 canvas, {Color color = const Color(0xFF000000)}) {
    if (!kDebugMode) {
      return;
    }
    Paint mPaint = Paint();
    mPaint.color = color;
    mPaint.style = PaintingStyle.stroke;
    mPaint.strokeWidth = 1;
    canvas.drawLine(Offset(width / 2, 0), Offset(width / 2, height), mPaint);
    canvas.drawLine(Offset(0, height / 2), Offset(width, height / 2), mPaint);
  }

  void debugDrawPath(
    Canvas2 canvas,
    Path path, {
    Color color = const Color(0xFF673AB7),
    bool fill = false,
    bool ignoreMode = false,
  }) {
    if (!_canDebugDraw(ignoreMode)) {
      return;
    }
    Paint mPaint = Paint();
    mPaint.color = color;
    mPaint.style = fill ? PaintingStyle.fill : PaintingStyle.stroke;
    mPaint.strokeWidth = 1;
    canvas.drawPath(path, mPaint);
  }

  bool _canDebugDraw(bool ignoreMode) {
    if (ignoreMode) {
      return true;
    }
    return kDebugMode;
  }
}

final chartLogger = ChartLogger._();

class ChartLogger {
  late final Logger _logger;

  bool _enable = true;

  bool get isEnable => _enable;

  void closeLog() {
    _enable = false;
  }

  ChartLogger._() {
    final level = (isDebug || kProfileMode) ? Level.debug : Level.info;
    _logger = Logger(
      level: level,
      printer: PrettyPrinter(
        stackTraceBeginIndex: 1,
        methodCount: 6,
        errorMethodCount: -1,
        lineLength: 140,
        colors: true,
        printEmojis: false,
        dateTimeFormat: DateTimeFormat.onlyTime,
      ),
    );
  }

  void v(dynamic content, [StackTrace? stackTrace]) {
    _log(Level.trace, content, stackTrace);
  }

  void d(dynamic content, [StackTrace? stackTrace]) {
    _log(Level.debug, content, stackTrace);
  }

  void i(dynamic content, [StackTrace? stackTrace]) {
    _log(Level.info, content, stackTrace);
  }

  void w(dynamic content, [StackTrace? stackTrace]) {
    _log(Level.warning, content, stackTrace);
  }

  void e(dynamic content, [StackTrace? stackTrace]) {
    _log(Level.error, content, stackTrace);
  }

  dynamic _log(Level level, dynamic content, [StackTrace? stackTrace]) {
    if (!_enable) {
      return null;
    }
    if (content is Function) {
      try {
        content = content.call();
      } catch (_) {}
    }
    if (content == null) {
      return;
    }
    _logger.log(level, content, stackTrace: stackTrace);
  }
}

void logV(dynamic content, [StackTrace? stackTrace]) => chartLogger.v(content, stackTrace);

void logD(dynamic content, [StackTrace? stackTrace]) => chartLogger.d(content, stackTrace);

void logI(dynamic content, [StackTrace? stackTrace]) => chartLogger.i(content, stackTrace);

void logW(dynamic content, [StackTrace? stackTrace]) => chartLogger.w(content, stackTrace);

void logE(dynamic content, [StackTrace? stackTrace]) => chartLogger.e(content, stackTrace);
