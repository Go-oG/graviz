import 'package:graviz/graviz.dart';

enum LegendFilterMode { none, single, multiple }

class LegendFilter extends Interaction {
  final LegendFilterMode mode;

  /// 在 single / multiple 模式下是否允许没有任何选中项
  final bool allowEmptySelection;
  final bool enableHover;
  final bool enableClick;

  LegendFilter({
    this.mode = LegendFilterMode.multiple,
    this.allowEmptySelection = true,
    this.enableHover = true,
    this.enableClick = true,
    super.enable = true,
  }) : super(events: const []);

  LegendItem? _hoveredName;

  bool _initialized = false;

  @override
  void onInit(Context context) {
    super.onInit(context);
    _initialized = true;
    addDispose(context.eventDispatcher.listener<LegendHoverEvent>(_handleHoverEvent));
    addDispose(context.eventDispatcher.listener<LegendItemClickEvent>(_handleClickEvent));
    _dispatchFilterAction();
  }

  @override
  void onEnableChanged(bool enabled) {
    if (!enabled && _hoveredName != null) {
      final prev = _hoveredName!;
      _hoveredName = null;
      onHoverChanged(prev, false);
    }
  }

  @override
  void onDetach(Context context) {
    if (_initialized && hasContext && !context.actionDispatcher.isDisposed) {
      dispatchAction(ClearFilterAction(filterId: this));
    }
    _hoveredName = null;
    _initialized = false;
    super.onDetach(context);
  }

  void _handleHoverEvent(LegendHoverEvent e) {
    if (!enable || !enableHover || isDisposed) return;

    if (e.enter) {
      if (_hoveredName == e.item) return;
      _hoveredName = e.item;
      onHoverChanged(e.item, true);
    } else {
      if (_hoveredName != e.item) return;
      _hoveredName = null;
      onHoverChanged(e.item, false);
    }
  }

  void _handleClickEvent(LegendItemClickEvent e) {
    if (!enable || !enableClick || isDisposed) return;
    if (mode == LegendFilterMode.none) return;

    final item = e.item;
    final changed = _toggleItem(item);

    if (!changed) {
      return;
    }

    final afterSelectedMap = selectedMap;
    final selected = !item.disabled;

    onSelectionChanged(item: item, selected: selected, selectedMap: afterSelectedMap);

    _dispatchSelectionEvents(item: item, selected: selected);

    _dispatchFilterAction();
    _dispatchLegendAction();
  }

  bool _toggleItem(LegendItem target) {
    switch (mode) {
      case LegendFilterMode.none:
        return false;

      case LegendFilterMode.single:
        return _applySingleMode(target);

      case LegendFilterMode.multiple:
        return _applyMultipleMode(target);
    }
  }

  bool _applySingleMode(LegendItem target) {
    final legends = context.legendManager.legends.toList(growable: false);
    final targetSelected = !target.disabled;
    var selectedCount = 0;
    for (final item in legends) {
      if (!item.disabled) {
        selectedCount++;
      }
    }

    // 仅当目标项是当前唯一选中项时，再次点击才按取消选中处理
    if (targetSelected && selectedCount == 1) {
      if (!allowEmptySelection) {
        return false;
      }
      target.setDisabled(true);
      return true;
    }

    var changed = false;
    for (final item in legends) {
      final shouldSelected = identical(item, target);
      final nextDisabled = !shouldSelected;
      if (item.disabled != nextDisabled) {
        item.setDisabled(nextDisabled);
        changed = true;
      }
    }
    return changed;
  }

  bool _applyMultipleMode(LegendItem target) {
    final currentlySelected = !target.disabled;
    final nextSelected = !currentlySelected;

    if (!nextSelected && !allowEmptySelection) {
      final selectedCount = selectedLegends.length;
      if (currentlySelected && selectedCount <= 1) {
        return false;
      }
    }

    target.setDisabled(!nextSelected);
    return true;
  }

  List<LegendItem> get allLegends => context.legendManager.legends.toList(growable: false);

  List<LegendItem> get selectedLegends => allLegends.where((e) => !e.disabled).toList(growable: false);

  List<LegendItem> get unselectedLegends => allLegends.where((e) => e.disabled).toList(growable: false);

  Map<String, bool> get selectedMap {
    final result = <String, bool>{};
    for (final item in allLegends) {
      result[item.displayName] = !item.disabled;
    }
    return result;
  }

  void _dispatchSelectionEvents({required LegendItem item, required bool selected}) {
    final legends = allLegends;

    dispatchEvent(LegendSelectChangedEvent(item: item, legends: legends));

    if (selected) {
      dispatchEvent(LegendSelectedEvent(item: item, legends: legends));
    } else {
      dispatchEvent(LegendUnSelectedEvent(item: item, legends: legends));
    }
  }

  void _dispatchLegendAction() {
    dispatchAction(LegendAction(result: allLegends));
  }

  void _dispatchFilterAction() {
    if (!_initialized || !hasContext) {
      return;
    }
    final legends = allLegends;
    if (mode == LegendFilterMode.none || legends.isEmpty) {
      dispatchAction(ClearFilterAction(filterId: this));
      return;
    }

    final marks = Set<Mark>.identity();
    final disabledByMark = Map<Mark, Map<Dim, Set<Object>>>.identity();
    for (final item in legends) {
      marks.addAll(item.effectMarks);
      if (!item.disabled) {
        continue;
      }
      final legendKey = item.seriesKey;
      for (final mark in item.effectMarks) {
        final dimMap = disabledByMark.putIfAbsent(mark, () => <Dim, Set<Object>>{});
        dimMap.putIfAbsent(legendKey.dim, () => <Object>{}).add(legendKey.value);
      }
    }

    if (disabledByMark.isEmpty) {
      dispatchAction(ClearFilterAction(filterId: this));
      return;
    }

    dispatchAction(
      SetFilterAction(
        filterId: this,
        marks: marks,
        filter: (_, mark, datum) {
          final dimMap = disabledByMark[mark];
          if (dimMap == null || dimMap.isEmpty) {
            return true;
          }
          SeriesKey? fallbackKey;
          for (final entry in dimMap.entries) {
            final dim = entry.key;
            final disabledValues = entry.value;
            final rowValue = datum.rowDimData(dim);
            if (rowValue is SeriesKey) {
              if (rowValue.dim == dim && disabledValues.contains(rowValue.value)) {
                return false;
              }
            } else if (rowValue != null) {
              if (disabledValues.contains(rowValue)) {
                return false;
              }
            } else {
              fallbackKey ??= datum.pickSeriesValue();
              if (fallbackKey.dim == dim && disabledValues.contains(fallbackKey.value)) {
                return false;
              }
            }
          }
          return true;
        },
      ),
    );
  }

  void _notifySelectionStateChanged() {
    _dispatchFilterAction();
    _dispatchLegendAction();
  }

  void reset({Map<String, bool>? nextSelectedMap, String? nextHoveredName}) {
    if (nextSelectedMap != null) {
      final legends = allLegends;
      if (mode == LegendFilterMode.single) {
        String? selectedName;
        nextSelectedMap.forEach((key, value) {
          if (value && selectedName == null) {
            selectedName = key;
          }
        });

        if (selectedName == null) {
          if (!allowEmptySelection) {
            return;
          }
          for (final item in legends) {
            item.setDisabled(true);
          }
        } else {
          for (final item in legends) {
            item.setDisabled(item.displayName != selectedName);
          }
        }
      } else {
        for (final item in legends) {
          final selected = nextSelectedMap[item.displayName] ?? true;
          item.setDisabled(!selected);
        }

        if (!allowEmptySelection && legends.isNotEmpty && selectedLegends.isEmpty) {
          legends.first.setDisabled(false);
        }
      }
      _notifySelectionStateChanged();
    }
    LegendItem? nextHovered;
    if (nextHoveredName != null) {
      for (final item in allLegends) {
        if (item.displayName == nextHoveredName) {
          nextHovered = item;
          break;
        }
      }
    }
    final prevHovered = _hoveredName;
    if (prevHovered != nextHovered) {
      _hoveredName = nextHovered;
      if (prevHovered != null) {
        onHoverChanged(prevHovered, false);
      }
      if (nextHovered != null) {
        onHoverChanged(nextHovered, true);
      }
    }
  }

  void selectAll() {
    if (mode == LegendFilterMode.none) return;

    for (final item in allLegends) {
      item.setDisabled(false);
    }
    _notifySelectionStateChanged();
  }

  void inverseSelect() {
    if (mode == LegendFilterMode.none) return;

    final legends = allLegends;
    if (legends.isEmpty) return;

    switch (mode) {
      case LegendFilterMode.none:
        return;

      case LegendFilterMode.single:
        final current = selectedLegends;
        if (current.isEmpty) {
          legends.first.setDisabled(false);
          for (var i = 1; i < legends.length; i++) {
            legends[i].setDisabled(true);
          }
          _notifySelectionStateChanged();
          return;
        }

        final currentIndex = legends.indexOf(current.first);
        final nextIndex = (currentIndex + 1) % legends.length;

        for (var i = 0; i < legends.length; i++) {
          legends[i].setDisabled(i != nextIndex);
        }
        _notifySelectionStateChanged();
        return;

      case LegendFilterMode.multiple:
        for (final item in legends) {
          item.setDisabled(!item.disabled);
        }

        if (!allowEmptySelection && selectedLegends.isEmpty) {
          legends.first.setDisabled(false);
        }
        _notifySelectionStateChanged();
        return;
    }
  }

  void setItemSelected(LegendItem item, bool selected) {
    if (mode == LegendFilterMode.none) return;

    switch (mode) {
      case LegendFilterMode.none:
        return;

      case LegendFilterMode.single:
        if (!selected) {
          if (item.disabled || !allowEmptySelection) return;
          for (final current in allLegends) {
            current.setDisabled(true);
          }
        } else {
          for (final current in allLegends) {
            current.setDisabled(!identical(current, item));
          }
        }
        _notifySelectionStateChanged();
        return;

      case LegendFilterMode.multiple:
        if (!selected) {
          final selectedCount = selectedLegends.length;
          final oldSelected = !item.disabled;
          if (!allowEmptySelection && oldSelected && selectedCount <= 1) {
            return;
          }
        }
        item.setDisabled(!selected);
        _notifySelectionStateChanged();
        return;
    }
  }

  void onHoverChanged(LegendItem item, bool enter) {}

  void onSelectionChanged({required LegendItem item, required bool selected, required Map<String, bool> selectedMap}) {}
}
