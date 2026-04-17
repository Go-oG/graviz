import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:graviz/graviz.dart';

///迭代式布局策略基类
///统一声明迭代次数、刷新频率、单帧预算和总时长限制
abstract class IterativeMarkLayout<TD, RD, V, E, DR extends LayoutRuntime<RD, V, E, LayoutAttr, LayoutAttr>>
    extends MarkLayout<RD, V, E, DR>
    with IterativeLayoutMixin<TD, RD, V, E, DR> {
  @override
  final int maxIterations;
  @override
  final double fpsRatio;
  @override
  final Duration maxFrameBudget;
  @override
  final Duration? maxLayoutDuration;

  IterativeMarkLayout({
    this.maxIterations = 300,
    this.fpsRatio = 60.0,
    this.maxFrameBudget = const Duration(milliseconds: 12),
    this.maxLayoutDuration,
  });

  @override
  bool get isDynamicLayout => true;
}

///迭代布局：由子类多次迭代并主动结束布局
///TD表示一次布局过程中跨迭代共享的临时状态
mixin IterativeLayoutMixin<TD, RD, V, E, DR extends LayoutRuntime<RD, V, E, LayoutAttr, LayoutAttr>>
    on MarkLayout<RD, V, E, DR> {
  ///标记当前布局是否已被后续布局或销毁流程取消
  bool _cancelled = false;
  int _runId = 0;
  int? _frameCallbackId;
  Completer<Duration?>? _frameCompleter;

  ///标记迭代循环当前是否正在运行
  bool _isRunning = false;

  ///当前是否存在正在执行的迭代布局
  bool get isLayoutRunning => _isRunning;

  ///单次布局允许执行的最大迭代次数
  int get maxIterations => 300;

  /// 刷新频率上限，<= 0 则跟随显示帧
  double get fpsRatio => 60;

  /// 每帧最大计算时间预算
  Duration get maxFrameBudget => const Duration(milliseconds: 12);

  /// 最大布局总时间限制
  /// 如果为 null，则不限制时间，只受 maxIterations 控制
  Duration? get maxLayoutDuration => null;

  @override
  bool get isDynamicLayout => true;

  ///是否只回调最后一次repaint
  ///当前迭代流程尚未使用该配置
  bool get onlyCallLast => false;

  @override
  void dispose() {
    stopLayout();
    super.dispose();
  }

  @override
  void stopLayout() {
    _cancelled = true;
    _runId++;
    _isRunning = false;
    final callbackId = _frameCallbackId;
    if (callbackId != null) SchedulerBinding.instance.cancelFrameCallbackWithId(callbackId);
    _frameCallbackId = null;
    _frameCompleter?.complete(null);
    _frameCompleter = null;
    super.stopLayout();
  }

  @nonVirtual
  @override
  void doLayout(CoreMarkView view, DR dr, LayoutCallback refresher) {
    // 新布局开始前取消仍在运行的旧循环
    stopLayout();
    _cancelled = false;
    _isRunning = true;
    final runId = _runId;

    unawaited(() async {
      try {
        if (onInterceptTick(view, dr, refresher)) {
          await refresher.rebuildShapes();
          if (!_cancelled && runId == _runId && refresher.active) refresher.repaint();
        } else {
          final ticks = maxIterations <= 0 ? 1 : maxIterations;
          final tickData = onBuildTickData(view, dr);
          await _runLoop(view, dr, refresher, tickData, ticks, runId);
        }
        if (!_cancelled && runId == _runId && refresher.active) refresher.layoutEnd();
      } catch (error, stack) {
        if (!_cancelled && runId == _runId) refresher.layoutError(error, stack);
      } finally {
        if (runId == _runId) _isRunning = false;
      }
    }());
  }

  ///在开始迭代前调用
  ///返回true时跳过tick循环并直接重建图形
  bool onInterceptTick(CoreMarkView view, DR dr, LayoutCallback refresher) {
    return false;
  }

  Future<Duration?> _nextFrame() {
    final completer = _frameCompleter = Completer<Duration?>();
    _frameCallbackId = SchedulerBinding.instance.scheduleFrameCallback((timeStamp) {
      _frameCallbackId = null;
      _frameCompleter = null;
      completer.complete(timeStamp);
    });
    return completer.future;
  }

  FutureOr<void> _runLoop(
    CoreMarkView view,
    DR dr,
    LayoutCallback refresher,
    TD tickData,
    int maxTicks,
    int runId,
  ) async {
    // 直接等待显示帧，避免定时器和帧结束串联后错过下一次绘制
    final frameIntervalMicros = fpsRatio > 0 ? 1e6 / fpsRatio : 0.0;

    int currentTick = 0;
    final layoutWatch = Stopwatch()..start();
    final frameWatch = Stopwatch();
    final budgetWatch = Stopwatch();
    Duration? firstFrameTime;
    Duration? lastFrameTime;
    var lastFrameNumber = -1;
    bool hasBuildShape = false;
    var publicationCost = Duration.zero;

    try {
      while (currentTick < maxTicks && !_cancelled && runId == _runId && refresher.active) {
        if (maxLayoutDuration != null && layoutWatch.elapsed > maxLayoutDuration!) {
          break;
        }

        Duration? frameTime;
        if (currentTick > 0) {
          frameTime = await _nextFrame();
          if (frameTime == null || _cancelled || runId != _runId) break;
          firstFrameTime ??= frameTime;
          if (frameIntervalMicros > 0) {
            // 按时间槽限频，避免时间戳取整误差累积造成隔帧刷新
            final frameNumber = (((frameTime - firstFrameTime).inMicroseconds + 1) / frameIntervalMicros).floor();
            if (frameNumber <= lastFrameNumber) continue;
            lastFrameNumber = frameNumber;
          }
        }
        final deltaTime = frameTime == null || lastFrameTime == null
            ? 0.0
            : ((frameTime - lastFrameTime).inMicroseconds / 1e6).clamp(0.0, 0.1).toDouble();
        lastFrameTime = frameTime;

        HandleResult runResult = HandleResult.continuance;
        frameWatch
          ..reset()
          ..start();
        budgetWatch
          ..reset()
          ..start();

        var tickInFrame = 0;
        while (currentTick < maxTicks && !_cancelled && runId == _runId && refresher.active) {
          runResult = onTickLayout(view, dr, currentTick, deltaTime, tickData);
          currentTick++;
          tickInFrame++;
          if (runResult.isStopped) {
            break;
          }

          if (maxLayoutDuration != null && layoutWatch.elapsed >= maxLayoutDuration!) break;
          if (maxFrameBudget <= Duration.zero) {
            if (tickInFrame >= 1) {
              break;
            }
          } else if (budgetWatch.elapsed + publicationCost >= maxFrameBudget) {
            break;
          }
        }

        budgetWatch.stop();
        if (_cancelled || runId != _runId) break;
        // 同一批模拟只提交最后一次几何结果
        if (!hasBuildShape) {
          hasBuildShape = true;
          await refresher.rebuildShapes();
        } else {
          await refresher.updateShapesPosition();
        }
        frameWatch.stop();
        publicationCost = frameWatch.elapsed - budgetWatch.elapsed;
        if (_cancelled || runId != _runId) break;
        refresher.repaint();
        if (runResult.isStopped || currentTick >= maxTicks) break;
      }
    } finally {
      onTickLoopEnd(view, dr, refresher, tickData);
    }
  }

  ///创建一次布局循环内由所有tick共享的状态
  TD onBuildTickData(CoreMarkView view, DR dr);

  ///执行一次迭代并返回是否继续
  ///deltaTime单位为秒并限制在0到0.1之间
  HandleResult onTickLayout(CoreMarkView view, DR dr, int tickIndex, double deltaTime, TD tickData);

  ///迭代循环退出后的收尾扩展点
  void onTickLoopEnd(CoreMarkView view, DR dr, LayoutCallback refresher, TD tickData) {}
}
