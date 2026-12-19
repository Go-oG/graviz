import 'package:graviz/graviz.dart';

enum LegendFilterMode {
  none,
  single,
  multiple,

  /// 多选，过滤后重新执行堆叠、归一化和位置比例尺推断。
  relayout;

  /// 多选，仅改变渲染可见性，保留原布局。
  static const visibility = multiple;
}

class LegendFilter extends Interaction {
  final LegendFilterMode mode;

  /// 在 single / multiple 模式下是否允许没有任何选中项
  final bool allowEmptySelection;

  /// 按图例显示名称指定初始选中状态，未指定的项目默认选中。
  final Map<String, bool>? initialSelection;
  final bool enableHover;
  final bool enableClick;

  LegendFilter({
    this.mode = LegendFilterMode.multiple,
    this.allowEmptySelection = true,
    this.initialSelection,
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
    listenEvent<LegendHoverEvent>(context, _handleHoverEvent);
    listenEvent<LegendItemClickEvent>(context, _handleClickEvent);
    if (initialSelection != null && mode != LegendFilterMode.none) {
      reset(nextSelectedMap: initialSelection);
    } else {
      _dispatchFilterAction();
    }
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
    if (_initialized) {
      dispatchAction(ClearFilterAction(filterId: this));
    }
    _hoveredName = null;
    _initialized = false;
    super.onDetach(context);
  }

  void _handleHoverEvent(LegendHoverEvent e) {
    if (!enableHover) return;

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
    if (!enableClick || mode == LegendFilterMode.none) return;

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

      case LegendFilterMode.relayout:
      case LegendFilterMode.multiple:
        return _applyMultipleMode(target);
    }
  }

  bool _applySingleMode(LegendItem target) {
    final legends = allLegends;
    final targetSelected = !target.disabled;
    final selectedCount = legends.where((item) => !item.disabled).length;

    // 仅当目标项是当前唯一选中项时，再次点击才按取消选中处理
    if (targetSelected && selectedCount == 1) {
      if (!allowEmptySelection) {
        return false;
      }
      target.setDisabled(true);
      return true;
    }

    return _applySingleSelection(legends, target);
  }

  bool _applyMultipleMode(LegendItem target) {
    final nextSelected = target.disabled;
    if (!_canUnselectInMultipleMode(target, nextSelected)) {
      return false;
    }
    target.setDisabled(!nextSelected);
    return true;
  }

  /// 在单选模式下仅选中 [selectedTarget]（传 null 时全部取消选中），返回是否有状态变更。
  bool _applySingleSelection(List<LegendItem> legends, LegendItem? selectedTarget) {
    var changed = false;
    for (final item in legends) {
      final nextDisabled = selectedTarget == null || !identical(item, selectedTarget);
      if (item.disabled != nextDisabled) {
        item.setDisabled(nextDisabled);
        changed = true;
      }
    }
    return changed;
  }

  bool _canUnselectInMultipleMode(LegendItem target, bool nextSelected) {
    if (nextSelected || allowEmptySelection) return true;
    return target.disabled || selectedLegends.length > 1;
  }

  void _ensureNonEmptySelection(List<LegendItem> legends) {
    if (!allowEmptySelection && legends.isNotEmpty && selectedLegends.isEmpty) {
      legends.first.setDisabled(false);
    }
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
        relayout: mode == LegendFilterMode.relayout,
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
          _applySingleSelection(legends, null);
        } else {
          final target = InteractionUtil.findLegendByName(context, selectedName!);
          _applySingleSelection(legends, target);
        }
      } else {
        for (final item in legends) {
          final selected = nextSelectedMap[item.displayName] ?? true;
          item.setDisabled(!selected);
        }
        _ensureNonEmptySelection(legends);
      }
      _notifySelectionStateChanged();
    }
    final nextHovered = nextHoveredName == null ? null : InteractionUtil.findLegendByName(context, nextHoveredName);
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
        final nextIndex = current.isEmpty ? 0 : (legends.indexOf(current.first) + 1) % legends.length;
        _applySingleSelection(legends, legends[nextIndex]);
        _notifySelectionStateChanged();
        return;

      case LegendFilterMode.relayout:
      case LegendFilterMode.multiple:
        for (final item in legends) {
          item.setDisabled(!item.disabled);
        }
        _ensureNonEmptySelection(legends);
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
        if (!selected && (item.disabled || !allowEmptySelection)) return;
        _applySingleSelection(allLegends, selected ? item : null);
        _notifySelectionStateChanged();
        return;

      case LegendFilterMode.relayout:
      case LegendFilterMode.multiple:
        if (!_canUnselectInMultipleMode(item, selected)) return;
        item.setDisabled(!selected);
        _notifySelectionStateChanged();
        return;
    }
  }

  void onHoverChanged(LegendItem item, bool enter) {}

  void onSelectionChanged({required LegendItem item, required bool selected, required Map<String, bool> selectedMap}) {}
}
