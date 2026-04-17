import 'package:graviz/graviz.dart';

mixin EventMixin {
  final _eventDispatcher = EventDispatcher();

  final _actionDispatcher = ActionDispatcher();

  EventSubscription listenerEvent<T extends ChartEvent>(VoidFun1<T> call, [Priority priority = Priority.normal]) =>
      _eventDispatcher.listener(call, priority: priority);

  void dispatchAction(Context c, ChartAction action) => _actionDispatcher.dispatch(c, action);

  void dispatchEvent(ChartEvent event) => _eventDispatcher.dispatch(event);

  bool hasEventListener<T extends ChartEvent>() => _eventDispatcher.hasListener<T>();

  EventDispatcher get eventDispatcher => _eventDispatcher;

  ActionDispatcher get actionDispatcher => _actionDispatcher;
}
