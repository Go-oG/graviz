import 'dart:async';

import 'package:d_util/d_util.dart';
import 'package:flutter/scheduler.dart';
import 'package:graviz/graviz.dart';

abstract class RateLimiter<T> implements Disposable {
  void call(T value);

  void flush();

  void cancel();

  bool get hasPending;
}

///
/// 节流器
/// - leading=true: 窗口开始时立即执行一次
/// - trailing=true: 窗口结束时补最后一次
/// 常见组合：
/// - leading=true, trailing=true
///   拖拽 / wheel 缩放最常用，既保证响应及时，又保留最终状态
///
/// - leading=true, trailing=false
///   更激进地限流，适合纯预览型更新
///
/// - leading=false, trailing=true
///   更接近“延迟首帧”的节流，适合不希望马上触发的场景
///
class Throttler<T> implements RateLimiter<T> {
  final Duration wait;
  final bool leading;
  final bool trailing;
  final Fun1<T> callback;

  final Stopwatch _clock = Stopwatch()..start();

  Timer? _timer;
  T? _pendingValue;
  bool _hasPendingValue = false;

  Duration? _lastInvokeAt;
  bool _isDisposed = false;

  Throttler({
    this.wait = const Duration(milliseconds: 16),
    this.leading = true,
    this.trailing = true,
    required this.callback,
  }) : assert(wait >= Duration.zero),
       assert(leading || trailing, 'leading 和 trailing 不能同时为 false');

  @override
  bool get hasPending => _hasPendingValue;

  Duration get _now => _clock.elapsed;

  @override
  void call(T value) {
    if (_isDisposed) return;

    if (wait == Duration.zero) {
      _invoke(value);
      return;
    }

    final last = _lastInvokeAt;
    final now = _now;

    if (last == null) {
      if (leading) {
        _invoke(value);
      } else if (trailing) {
        _scheduleTrailing(value, wait);
      }
      return;
    }

    final elapsed = now - last;
    if (elapsed >= wait) {
      if (leading) {
        _invoke(value);
      } else if (trailing) {
        _scheduleTrailing(value, wait);
      }
      return;
    }

    if (!trailing) {
      return;
    }

    final remaining = wait - elapsed;
    _scheduleTrailing(value, remaining);
  }

  void _invoke(T value) {
    _timer?.cancel();
    _timer = null;

    _pendingValue = null;
    _hasPendingValue = false;

    _lastInvokeAt = _now;
    callback(value);
  }

  void _scheduleTrailing(T value, Duration delay) {
    _pendingValue = value;
    _hasPendingValue = true;

    if (_timer != null) {
      return;
    }

    _timer = Timer(delay, () {
      _timer = null;

      if (!_hasPendingValue) {
        return;
      }

      final pending = _pendingValue as T;
      _pendingValue = null;
      _hasPendingValue = false;

      _lastInvokeAt = _now;
      callback(pending);
    });
  }

  @override
  void flush() {
    if (_isDisposed) return;
    if (!_hasPendingValue) return;

    final pending = _pendingValue as T;
    _timer?.cancel();
    _timer = null;

    _pendingValue = null;
    _hasPendingValue = false;

    _lastInvokeAt = _now;
    callback(pending);
  }

  @override
  void cancel() {
    if (_isDisposed) return;

    _timer?.cancel();
    _timer = null;
    _pendingValue = null;
    _hasPendingValue = false;
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    cancel();
    _isDisposed = true;
  }
}

///防抖器
///
/// leading=true: 首次触发时立即执行一次
/// trailing=true: 停止输入 wait 后执行最后一次

/// 常见组合：
/// - leading=false, trailing=true
///   搜索、布局重算、hover 停稳后提示
///
/// - leading=true, trailing=true
///   既要首帧响应，也要结束后最终收敛
///
class Debouncer<T> implements RateLimiter<T> {
  final Duration wait;
  final bool leading;
  final bool trailing;
  final Fun1<T> callback;

  Timer? _timer;
  T? _pendingValue;
  bool _hasPendingValue = false;

  bool _isDisposed = false;

  Debouncer({
    this.wait = const Duration(milliseconds: 120),
    this.leading = true,
    this.trailing = true,
    required this.callback,
  }) : assert(wait >= Duration.zero),
       assert(leading || trailing, 'leading 和 trailing 不能同时为 false');

  @override
  bool get hasPending => _hasPendingValue;

  @override
  void call(T value) {
    if (_isDisposed) return;

    if (wait == Duration.zero) {
      callback(value);
      return;
    }

    final shouldInvokeLeading = leading && _timer == null;

    if (shouldInvokeLeading) {
      _pendingValue = null;
      _hasPendingValue = false;
      callback(value);
    } else if (trailing) {
      _pendingValue = value;
      _hasPendingValue = true;
    }

    _timer?.cancel();
    _timer = Timer(wait, _onTimer);
  }

  void _onTimer() {
    _timer = null;

    if (!_hasPendingValue) {
      return;
    }

    final pending = _pendingValue as T;
    final shouldInvokeTrailing = trailing;

    _pendingValue = null;
    _hasPendingValue = false;

    if (shouldInvokeTrailing) {
      callback(pending);
    }
  }

  @override
  void flush() {
    if (_isDisposed) return;
    if (!_hasPendingValue) return;

    final pending = _pendingValue as T;

    _timer?.cancel();
    _timer = null;

    _pendingValue = null;
    _hasPendingValue = false;

    if (trailing) {
      callback(pending);
    }
  }

  @override
  void cancel() {
    if (_isDisposed) return;

    _timer?.cancel();
    _timer = null;
    _pendingValue = null;
    _hasPendingValue = false;
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    cancel();
    _isDisposed = true;
  }
}

/// 按 vsync 帧合并高频交互输入：
/// - [leading] 为 true 时首事件立即执行，保证首帧响应无额外延迟；为 false 时延后到下一帧统一提交；
/// - 同一帧内后续事件合并（支持自定义 [merge] 或仅保留最新值），在下一帧回调统一提交。
final class FrameCoalescer<T> implements RateLimiter<T> {
  final Fun1<T> callback;
  final T Function(T previous, T next)? merge;
  final bool leading;

  int? _frameCallbackId;
  T? _pendingValue;
  bool _hasPendingValue = false;
  bool _isDisposed = false;

  FrameCoalescer({required this.callback, this.merge, this.leading = true});

  @override
  bool get hasPending => _hasPendingValue;

  @override
  void call(T value) {
    if (_isDisposed) return;

    if (leading && _frameCallbackId == null) {
      if (!_armFrameGate()) {
        callback(value);
        return;
      }
      callback(value);
      return;
    }

    if (_hasPendingValue && merge != null) {
      _pendingValue = merge!(_pendingValue as T, value);
    } else {
      _pendingValue = value;
      _hasPendingValue = true;
    }

    if (_frameCallbackId == null && !_armFrameGate()) {
      final pending = _pendingValue as T;
      _pendingValue = null;
      _hasPendingValue = false;
      callback(pending);
    }
  }

  bool _armFrameGate() {
    try {
      _frameCallbackId = SchedulerBinding.instance.scheduleFrameCallback(_onFrame);
      return true;
    } catch (_) {
      _frameCallbackId = null;
      return false;
    }
  }

  void _onFrame(Duration _) {
    _frameCallbackId = null;
    if (_isDisposed || !_hasPendingValue) {
      _pendingValue = null;
      _hasPendingValue = false;
      return;
    }
    final pending = _pendingValue as T;
    _pendingValue = null;
    _hasPendingValue = false;
    if (leading) {
      _armFrameGate();
    }
    callback(pending);
  }

  @override
  void flush() {
    if (_isDisposed) return;
    _cancelFrame();
    if (!_hasPendingValue) {
      _pendingValue = null;
      return;
    }
    final pending = _pendingValue as T;
    _pendingValue = null;
    _hasPendingValue = false;
    callback(pending);
  }

  @override
  void cancel() {
    _cancelFrame();
    _pendingValue = null;
    _hasPendingValue = false;
  }

  void _cancelFrame() {
    final id = _frameCallbackId;
    if (id != null) {
      try {
        SchedulerBinding.instance.cancelFrameCallbackWithId(id);
      } catch (_) {}
      _frameCallbackId = null;
    }
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    cancel();
    _isDisposed = true;
  }
}
