import 'package:graviz/graviz.dart';

final chartScope = ChartScope._();

///图表域
///负责持有所有的图表实例
class ChartScope {
  ChartScope._();

  final Map<ChartController, Context> _contexts = Map.identity();

  final Map<ChartOption, ChartController> _legacyControllers = Map.identity();

  final BroadcastObs<ChartController> _addNotifier = BroadcastObs();

  final BroadcastObs<ChartController> _removeNotifier = BroadcastObs();

  ListenerSubscription<ChartController> listenControllerAdd(Fun1<ChartController> listener) {
    var result = _addNotifier.listen(listener);
    Set<ChartController> keySets = _contexts.keys.toSet();
    for (final item in keySets) {
      result.notify(item);
    }
    return result;
  }

  ListenerSubscription<ChartController> listenControllerRemoved(VoidFun1<ChartController> listener) {
    var res = _removeNotifier.listen(listener);
    return res;
  }

  Context getOrCreateContext(
    ChartController controller,
    ChartOption option,
    double dp,
    ComponentBridge bridge,
    AnimScheduler as,
  ) {
    final existing = getContext(controller);
    // 只有同一个渲染对象重复初始化时才能复用它的 Context；同一个 controller
    // 可能有来自旧渲染对象的 Context，此时复用会让新图表绑定旧 option，
    // 并在旧渲染对象销毁时一并失效（切换示例重建内部子树时会出现）。
    if (existing != null && identical(existing.animScheduler, as)) {
      if (identical(existing.option, option)) {
        return existing;
      }
      if (option.isRuntimeCompatible(existing.option)) {
        // 运行时结构等价：只更新配置引用，保留已建好的视图树
        existing.updateOption(option);
        return existing;
      }
    }
    if (dp <= 1) {
      dp = 1;
    }
    final context = Context(
      controller: controller,
      option: option,
      devicePixelRatio: dp,
      componentBridge: bridge,
      animScheduler: as,
    );
    _addContext(context);
    return context;
  }

  Context? getContext(Object owner) {
    if (owner is ChartController) {
      return _contexts[owner];
    }
    if (owner is ChartOption) {
      return _legacyControllers[owner]?.context;
    }
    return null;
  }

  void bindOption(ChartOption option, ChartController controller) {
    _legacyControllers[option] = controller;
  }

  void unbindOption(ChartOption option, ChartController controller) {
    final current = _legacyControllers[option];
    if (identical(current, controller)) {
      _legacyControllers.remove(option);
    }
  }

  void _addContext(Context? context) {
    if (context == null) {
      return;
    }
    final controller = context.controller;
    if (identical(_contexts[controller], context)) {
      return;
    }
    _contexts[controller] = context;
    // 替换同一 controller 的旧 Context 时也要通知监听者重新绑定；
    // 旧 Context 仍由创建它的渲染对象负责销毁
    _addNotifier.notify(controller);
  }

  void remove(Context context) {
    bool change = false;
    _contexts.removeWhere((k, v) {
      var result = v == context;
      if (result) {
        change = true;
      }
      return result;
    });
    if (change) {
      _removeNotifier.notify(context.controller);
    }
    context.controller.unbindContext(context);
  }
}
