import 'dart:ui';

import 'package:graviz/graviz.dart';

enum ElementOp { click, doubleClick, statusChange, dataChange }

class ElementGestureEvent extends ChartEvent {
  final List<Element> elementList;
  final GestureEvent event;

  ElementGestureEvent({required this.elementList, required this.event}) : super(source: EventSource.userInput);
}

class ElementEvent extends ChartEvent {
  final List<MarkElement> elements;
  final ElementOp type;

  ElementEvent({required this.type, required this.elements, super.bubbles, super.cancelable})
    : super(source: EventSource.program);
}

abstract class ElementAction implements ChartAction {
  const ElementAction();
}

class ElementStatusAction extends ElementAction {
  final List<Element> element;
  final Set<NodeState> addStates;
  final Set<NodeState> removeStates;

  ElementStatusAction({required this.element, required this.addStates, required this.removeStates});
}

class ElementSetStateAction extends ElementAction {
  final List<Element> nodeList;
  final Set<NodeState> states;

  ElementSetStateAction({required this.nodeList, required this.states});
}

class ElementHighlightBySeriesAction extends ElementAction {
  final ChartOption option;
  final List<String> highlightSeries;
  final List<String> unHighlightSeries;

  const ElementHighlightBySeriesAction({
    required this.option,
    required this.highlightSeries,
    required this.unHighlightSeries,
  });
}

class ElementActionHandler extends ActionHandler {
  final MarkView view;

  ElementActionHandler(this.view);

  @override
  bool canHandleAction(Context c, ElementAction action) {
    return action is ElementStatusAction || action is ElementSetStateAction || action is ElementHighlightBySeriesAction;
  }

  @override
  List<Type> get supportActionType => [ElementStatusAction, ElementSetStateAction, ElementHighlightBySeriesAction];

  @override
  HandleResult handleAction(Context c, ElementAction action) {
    if (action is ElementStatusAction) {
      return _handleElementStatusAction(c, action);
    }

    if (action is ElementSetStateAction) {
      return _handleElementSetStateAction(c, action);
    }

    if (action is ElementHighlightBySeriesAction) {
      return _handleElementHighlightBySeriesAction(c, action);
    }

    return HandleResult.continuance;
  }

  HandleResult _handleElementStatusAction(Context c, ElementStatusAction action) {
    if (action.element.isEmpty) {
      return HandleResult.stopped;
    }

    final targetNodes = _filterNodesByMark(action.element);
    if (targetNodes.isEmpty) {
      return HandleResult.continuance;
    }

    final dirty = <Rect>[];

    const applier = ElementStateApplier();
    for (final node in targetNodes) {
      final dirtyRect = applier.applyState(node, (e) => e.addAndRemoveStates(action.addStates, action.removeStates));
      if (dirtyRect != null) dirty.add(dirtyRect);
    }

    _notifyViewNeedsUpdate(view, dirty);

    return targetNodes.length == action.element.length ? HandleResult.stopped : HandleResult.continuance;
  }

  HandleResult _handleElementSetStateAction(Context c, ElementSetStateAction action) {
    if (action.nodeList.isEmpty) {
      return HandleResult.stopped;
    }

    final targetNodes = _filterNodesByMark(action.nodeList);
    if (targetNodes.isEmpty) {
      return HandleResult.continuance;
    }

    final dirty = <Rect>[];
    const applier = ElementStateApplier();
    for (final node in targetNodes) {
      final dirtyRect = applier.applyState(node, (e) => e.setStatus(action.states));
      if (dirtyRect != null) dirty.add(dirtyRect);
    }

    _notifyViewNeedsUpdate(view, dirty);
    return targetNodes.length == action.nodeList.length ? HandleResult.stopped : HandleResult.continuance;
  }

  HandleResult _handleElementHighlightBySeriesAction(Context c, ElementHighlightBySeriesAction action) {
    final highlight = action.highlightSeries.toSet();
    final unHighlight = action.unHighlightSeries.toSet();
    if (highlight.isEmpty && unHighlight.isEmpty) {
      return HandleResult.stopped;
    }

    final clearOnly = highlight.isEmpty;
    const applier = ElementStateApplier();
    for (final targetView in c.viewManager.markViewMap.values) {
      final dirty = <Rect>[];
      for (final node in targetView.getAllElements()) {
        final series = InteractionUtil.seriesNameOfElement(node);
        if (series == null) {
          continue;
        }

        Rect? dirtyRect;
        if (clearOnly) {
          if (unHighlight.contains(series)) {
            dirtyRect = applier.applyState(node, applier.clear);
          }
        } else if (highlight.contains(series)) {
          dirtyRect = applier.applyState(node, applier.setActive);
        } else if (unHighlight.contains(series)) {
          dirtyRect = applier.applyState(node, applier.setInactive);
        }
        if (dirtyRect != null) {
          dirty.add(dirtyRect);
        }
      }
      _notifyViewNeedsUpdate(targetView, dirty);
    }

    return HandleResult.stopped;
  }

  List<Element> _filterNodesByMark(List<Element> input) {
    if (input.isEmpty) {
      return const [];
    }

    final result = <Element>[];
    for (final node in input) {
      if (_belongsToCurrentView(node)) {
        result.add(node);
      }
    }
    return result;
  }

  bool _belongsToCurrentView(Element node) {
    if (node is MarkElement) {
      return identical(node.mark, view.mark);
    }
    return false;
  }

  void _notifyViewNeedsUpdate(MarkView targetView, List<Rect> dirty) {
    if (dirty.isEmpty) {
      return;
    }
    targetView.repaint(dirty: dirty);
  }
}
