import 'package:d_util/d_util.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

class ValueObsBuilder<T> extends StatefulWidget {
  const ValueObsBuilder({
    super.key,
    required this.valueListenable,
    required this.builder,
    this.child,
  });

  final ValueObs<T> valueListenable;
  final ValueWidgetBuilder<T> builder;
  final Widget? child;

  @override
  State<StatefulWidget> createState() => _ValueListenableBuilderState2<T>();
}

class _ValueListenableBuilderState2<T> extends State<ValueObsBuilder<T>> {
  late T value;
  bool _pendingScheduled = false;

  @override
  void initState() {
    super.initState();
    value = widget.valueListenable.value;
    widget.valueListenable.addListener(_valueChanged);
  }

  @override
  void didUpdateWidget(ValueObsBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.valueListenable, widget.valueListenable)) {
      oldWidget.valueListenable.removeListener(_valueChanged);
      value = widget.valueListenable.value;
      widget.valueListenable.addListener(_valueChanged);
    }
  }

  @override
  void dispose() {
    widget.valueListenable.removeListener(_valueChanged);
    super.dispose();
  }

  void _valueChanged(T v) {
    if (!mounted) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks) {
      if (_pendingScheduled) return;
      _pendingScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _pendingScheduled = false;
        if (mounted) {
          setState(() {
            value = widget.valueListenable.value;
          });
        }
      });
      return;
    }
    setState(() {
      value = widget.valueListenable.value;
    });
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, value, widget.child);
  }
}
