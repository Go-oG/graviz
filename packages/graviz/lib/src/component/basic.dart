import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart';

abstract class ComponentWidget extends StatefulWidget {
  final ChartOption option;
  final ChartController? controller;

  const ComponentWidget({super.key, required this.option, this.controller});
}

abstract class ComponentState<T extends ComponentWidget> extends State<T> {
  late final _handler = ProxyActionHandler(call: handleChartAction, actionTypes: chartActionTypes);

  List<Disposable> _disposeList = [];
  ListenerSubscription? _contextSub;
  ListenerSubscription? _contextRemovedSub;
  Context? _initializedContext;

  @protected
  Context? chartContext;

  @protected
  Object? captureLifecycleToken() => chartContext?.captureLifecycleToken();

  @protected
  bool isActiveLifecycleToken(Object? token) {
    final context = chartContext;
    return mounted && context != null && token != null && context.isLifecycleTokenActive(token);
  }

  @protected
  void addDispose(Disposable dispose) {
    _disposeList.add(dispose);
  }

  @protected
  @mustCallSuper
  void clearChartBinding() {
    _unbindChartContext();
    _contextSub?.dispose();
    _contextSub = null;
    _contextRemovedSub?.dispose();
    _contextRemovedSub = null;
  }

  void _unbindChartContext() {
    final context = chartContext;
    final oldList = _disposeList;
    _disposeList = [];
    if (context != null) {
      _initializedContext = null;
      onChartContextDestroy();
    }
    chartContext = null;
    disposeList(oldList);
  }

  @override
  @mustCallSuper
  void initState() {
    super.initState();
    _init();
  }

  @mustCallSuper
  void _init() {
    _contextSub ??= chartScope.listenControllerAdd((_) {
      _syncChartBinding();
    });
    _contextRemovedSub ??= chartScope.listenControllerRemoved((controller) {
      if (identical(chartContext?.controller, controller)) {
        _unbindChartContext();
      }
    });
    _syncChartBinding();
  }

  void _syncChartBinding() {
    if (!mounted) return;
    final context = chartScope.getContext(widget.controller ?? widget.option);
    if (identical(chartContext, context)) return;

    _unbindChartContext();
    if (context == null) return;

    chartContext = context;
    if (chartActionTypes.isNotEmpty) {
      addDispose(context.actionDispatcher.addHandler(_handler));
    }
    // 等待组件完成当前帧渲染并跳过销毁或重新绑定后的过期回调
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(chartContext, context) || identical(_initializedContext, context)) return;
      _initializedContext = context;
      onChartContextInit(context);
    });
  }

  @override
  @mustCallSuper
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.option != widget.option || oldWidget.controller != widget.controller) {
      _syncChartBinding();
    }
  }

  @override
  @mustCallSuper
  void dispose() {
    clearChartBinding();
    _handler.dispose();
    super.dispose();
  }

  @protected
  HandleResult handleChartAction(Context c, ChartAction action) => HandleResult.continuance;

  List<Type> get chartActionTypes => const [];

  void dispatchEvent(ChartEvent event) => chartContext?.eventDispatcher.dispatch(event);

  @protected
  void onChartContextInit(Context context) {}

  @protected
  void onChartContextDestroy() {}
}
