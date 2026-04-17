import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

final class NodeState {
  static const active = NodeState("active");
  static const inactive = NodeState("inactive");
  static const selected = NodeState("selected");
  static const unselected = NodeState("unselected");

  final String name;

  const NodeState(this.name);

  @override
  int get hashCode => name.hashCode;

  @override
  bool operator ==(Object other) {
    return other is NodeState && other.name == name;
  }
}

mixin NodeStateMix {
  late Set<NodeState> _stateSet = <NodeState>{};

  bool containsState(NodeState state) => _stateSet.contains(state);

  bool addState(NodeState s) {
    if (_stateSet.add(s)) {
      onStateChange();
      return true;
    }
    return false;
  }

  bool addStates(Iterable<NodeState> states) {
    if (states.isEmpty) {
      return false;
    }
    final oldLength = _stateSet.length;
    _stateSet.addAll(states);
    final result = _stateSet.length != oldLength;
    if (result) {
      onStateChange();
    }
    return result;
  }

  bool removeState(NodeState s) {
    if (_stateSet.remove(s)) {
      onStateChange();
      return true;
    }
    return false;
  }

  bool removeStates(Iterable<NodeState> states) {
    if (_stateSet.isEmpty) {
      return false;
    }
    bool result = false;
    for (var s in states) {
      if (_stateSet.remove(s)) {
        result = true;
      }
    }
    if (result) {
      onStateChange();
    }
    return result;
  }

  bool addAndRemoveState(NodeState addState, NodeState removeState) {
    if (addState == removeState) {
      return false;
    }
    bool changed = _stateSet.add(addState);
    changed = _stateSet.remove(removeState) || changed;
    if (changed) {
      onStateChange();
    }
    return changed;
  }

  bool addAndRemoveStates(
    Iterable<NodeState> addStates,
    Iterable<NodeState> removeStates,
  ) {
    if (identical(addStates, removeStates)) {
      return false;
    }
    bool changed = false;
    for (var s in addStates) {
      if (_stateSet.add(s)) {
        changed = true;
      }
    }
    for (var s in removeStates) {
      if (_stateSet.remove(s)) {
        changed = true;
      }
    }
    if (changed) {
      onStateChange();
    }
    return changed;
  }

  bool cleanState() {
    if (_stateSet.isEmpty) {
      return false;
    }
    _stateSet = {};
    onStateChange();
    return true;
  }

  Set<NodeState> get status => _stateSet;

  bool setStatus(Iterable<NodeState> v) {
    final ns = v.toSet();
    if (setEquals(ns, _stateSet)) {
      return false;
    }
    _stateSet = ns;
    onStateChange();
    return true;
  }

  void onStateChange() {}
}

typedef StateResolver = StyleFilter? Function(Set<NodeState>? states);

final class StateResolvers {
  static final _focusFilter = ColorMatrix.multiply(
    ColorMatrix.brightness(0.12),
    ColorMatrix.multiply(
      ColorMatrix.saturation(1.45),
      ColorMatrix.contrast(1.25),
    ),
  ).asColorFilter;

  static final _backgroundFilter = ColorMatrix.multiply(
    ColorMatrix.brightness(-0.12),
    ColorMatrix.multiply(
      ColorMatrix.saturation(0.10),
      ColorMatrix.contrast(0.85),
    ),
  ).asColorFilter;

  static StyleFilter? defaultResolver(Set<NodeState>? states) {
    final v = _defaultResolver(states);
    if (v == null) {
      return null;
    }
    return ColorMatrixFilter(v);
  }

  static ColorFilter? _defaultResolver(Set<NodeState>? states) {
    if (states == null || states.isEmpty) {
      return null;
    }
    if (states.contains(NodeState.selected) ||
        states.contains(NodeState.active)) {
      return _focusFilter;
    }
    if (states.contains(NodeState.unselected) ||
        states.contains(NodeState.inactive)) {
      return _backgroundFilter;
    }
    return null;
  }
}

abstract interface class StyleFilter {
  const StyleFilter();

  Paint apply(Paint paint);
}

class ColorMatrixFilter implements StyleFilter {
  final ColorFilter filter;

  const ColorMatrixFilter(this.filter);

  @override
  Paint apply(Paint paint) {
    paint.colorFilter = filter;
    return paint;
  }
}

class TintFilter implements StyleFilter {
  final Color color;

  const TintFilter(this.color);

  @override
  Paint apply(Paint paint) {
    paint.color = color;
    paint.colorFilter = null;
    paint.shader = null;

    return paint;
  }
}
