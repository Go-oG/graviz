import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

abstract interface class ContextProvider implements Disposable {
  Context get context;
}

///整个图表的上下文；一个Context 对应一个图表实例
///包含所有的配置、节点树管理、数据计算等
///其生命周期和RenderObject是一致的
class Context extends ContextProvider with EventMixin, EncodeMixin implements Disposable {
  ChartOption _option;

  ChartOption get option => _option;

  final ChartController controller;
  final ComponentBridge componentBridge;
  final AnimScheduler animScheduler;
  double _devicePixelRatio;

  double get devicePixelRatio => _devicePixelRatio;
  final _lifecycle = RuntimeLifecycle();
  late final GestureDispatcher gestureDispatcher;
  late final EncoderManager encodeManager;
  late final DataManager dataManager;
  late final ViewManager viewManager;
  late final ScaleManager scaleManager;

  CompositionInfo? _compositionRuntime;

  CompositionInfo get compositionRuntime => _compositionRuntime ??= CompositionInfo.from(option);

  bool _init = false;
  bool _disposed = false;
  final List<Interaction> _initializedInteractions = [];

  bool get isDisposed => _disposed;

  List<Mark> get marks => compositionRuntime.marks;

  @internal
  Object captureLifecycleToken() => _lifecycle.capture();

  @internal
  bool isLifecycleTokenActive(Object token) => _lifecycle.isActive(token);

  ///运行时结构等价时由 RenderAdapter 更新配置引用，避免重建整个 Context
  @internal
  void updateOption(ChartOption option) {
    _option = option;
  }

  /// 设备像素比变化时轻量更新，避免销毁整个上下文与重算数据
  @internal
  void updateDevicePixelRatio(double dp) {
    _devicePixelRatio = dp <= 1 ? 1 : dp;
  }

  Context({
    required this.controller,
    required ChartOption option,
    required this.componentBridge,
    required this.animScheduler,
    required double devicePixelRatio,
  }) : _option = option,
       _devicePixelRatio = devicePixelRatio <= 1 ? 1 : devicePixelRatio {
    encodeManager = EncoderManager(option);
    dataManager = DataManager(this, option);
    viewManager = ViewManager();
    scaleManager = ScaleManager();
    gestureDispatcher = GestureDispatcher(option.gestureConfig);
    controller.bindContext(this);
  }

  FutureOr<void> initContext() async {
    if (_init || _disposed) {
      return;
    }
    final token = captureLifecycleToken();
    _init = true;
    try {
      await dataManager.fullCompute();
    } catch (e, s) {
      logE(e, s);
    }
    if (!isLifecycleTokenActive(token)) {
      return;
    }
    viewManager.buildViewTree(this, option);
    if (!isLifecycleTokenActive(token)) {
      return;
    }
    for (final interaction in option.interactions) {
      if (!isLifecycleTokenActive(token)) return;
      _initializedInteractions.add(interaction);
      interaction.init(this);
    }
  }

  LegendManager get legendManager => dataManager.legendManager;

  void rebuildCompositionRuntime() {
    final previous = _compositionRuntime;
    final next = CompositionInfo.from(option);
    _compositionRuntime = next;
    previous?.dispose();
    encodeManager.syncMarks(next.marks);
  }

  String coordKeyOfMark(Mark mark) {
    return compositionRuntime.markCoordMap[mark]?.id ?? option.coordKeyOfMark(mark);
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _lifecycle.dispose();
    eventDispatcher.dispose();
    actionDispatcher.dispose();
    if (_initializedInteractions.isNotEmpty) {
      final interactions = _initializedInteractions.toList(growable: false);
      _initializedInteractions.clear();
      for (final interaction in interactions) {
        interaction.detach(this);
      }
    }
    gestureDispatcher.dispose();
    encodeManager.dispose();
    scaleManager.dispose();
    viewManager.dispose();
    dataManager.dispose();
    _compositionRuntime?.dispose();
    _compositionRuntime = null;
    chartScope.remove(this);
  }

  @override
  Context get context => this;
}
