import 'package:graviz/graviz.dart';

enum LegendHighlightTrigger { hover, click, both }

class LegendHighlight extends Interaction {
  LegendHighlight({
    this.trigger = LegendHighlightTrigger.hover,
    this.clearHoverOnExit = true,
    this.clearClickOnSecondTap = true,
    this.hoverOverridesClick = true,
    super.enable = true,
  }) : super(events: const []);

  final LegendHighlightTrigger trigger;

  /// 鼠标移出后是否清空 hover 高亮
  final bool clearHoverOnExit;

  /// 点击同一项第二次时是否取消 click 高亮
  final bool clearClickOnSecondTap;

  /// both 模式下，hover 是否临时覆盖 click 高亮
  final bool hoverOverridesClick;

  SeriesKey? _hoveredSeriesKey;
  SeriesKey? _clickedSeriesKey;

  SeriesKey? get activeSeriesKey {
    switch (trigger) {
      case LegendHighlightTrigger.hover:
        return _hoveredSeriesKey;
      case LegendHighlightTrigger.click:
        return _clickedSeriesKey;
      case LegendHighlightTrigger.both:
        if (hoverOverridesClick) {
          return _hoveredSeriesKey ?? _clickedSeriesKey;
        }
        return _clickedSeriesKey ?? _hoveredSeriesKey;
    }
  }

  LegendItem? get activeItem {
    final key = activeSeriesKey;
    if (key == null || !hasContext) return null;
    return context.legendManager[key];
  }

  String? get activeItemName => activeItem?.displayName;

  bool get hasHighlight => activeSeriesKey != null;

  bool isHighlighted(String name) {
    final item = _findItemByName(name);
    if (item == null) return false;
    return item.seriesKey == activeSeriesKey;
  }

  bool isHighlightedBySeriesKey(SeriesKey seriesKey) {
    return activeSeriesKey == seriesKey;
  }

  @override
  void onInit(Context context) {
    super.onInit(context);
    addDispose(context.eventDispatcher.listener<LegendHoverEvent>(_handleHoverEvent));
    addDispose(context.eventDispatcher.listener<LegendItemClickEvent>(_handleClickEvent));
  }

  @override
  void onEnableChanged(bool enabled) {
    if (!enabled && hasHighlight) {
      clear();
    }
  }

  @override
  void onDetach(Context context) {
    if (hasHighlight && hasContext && !context.actionDispatcher.isDisposed) {
      clear();
    } else {
      _hoveredSeriesKey = null;
      _clickedSeriesKey = null;
    }
    super.onDetach(context);
  }

  void _handleHoverEvent(LegendHoverEvent e) {
    if (!enable || isDisposed || !_allowHover) return;

    final item = e.item;
    final before = activeSeriesKey;
    if (e.enter) {
      if (_hoveredSeriesKey == item.seriesKey) return;
      _hoveredSeriesKey = item.seriesKey;
      onHoverChanged(item, true);
    } else {
      if (_hoveredSeriesKey != item.seriesKey) return;
      if (!clearHoverOnExit) return;
      _hoveredSeriesKey = null;
      onHoverChanged(item, false);
    }

    final after = activeSeriesKey;
    if (before != after) {
      _applyHighlightState(trigger: item, before: before, after: after, fromClick: false);
    }
  }

  void _handleClickEvent(LegendItemClickEvent e) {
    if (!enable || isDisposed || !_allowClick) return;
    final item = e.item;
    final before = activeSeriesKey;
    if (_clickedSeriesKey == item.seriesKey) {
      if (!clearClickOnSecondTap) return;
      _clickedSeriesKey = null;
    } else {
      _clickedSeriesKey = item.seriesKey;
    }
    onClickChanged(item, _clickedSeriesKey == item.seriesKey);
    final after = activeSeriesKey;
    if (before != after) {
      _applyHighlightState(trigger: item, before: before, after: after, fromClick: true);
    }
  }

  bool get _allowHover => trigger == LegendHighlightTrigger.hover || trigger == LegendHighlightTrigger.both;

  bool get _allowClick => trigger == LegendHighlightTrigger.click || trigger == LegendHighlightTrigger.both;

  LegendItem? _findItemByName(String name) {
    if (!hasContext) return null;
    for (final item in context.legendManager.legends) {
      if (item.displayName == name) {
        return item;
      }
    }
    return null;
  }

  void setHover(String? name, {ChartOption? option}) {
    if (!_allowHover || !hasContext || isDisposed) return;

    final before = activeSeriesKey;
    LegendItem? item;
    if (name == null) {
      _hoveredSeriesKey = null;
    } else {
      item = _findItemByName(name);
      if (item == null) {
        return;
      }
      _hoveredSeriesKey = item.seriesKey;
    }
    final after = activeSeriesKey;
    if (before == after) return;

    _applyHighlightState(trigger: item, before: before, after: after, fromClick: false, option: option);
  }

  void setClick(String? name, {ChartOption? option}) {
    if (!_allowClick || !hasContext || isDisposed) return;

    final before = activeSeriesKey;
    LegendItem? item;
    if (name == null) {
      _clickedSeriesKey = null;
    } else {
      item = _findItemByName(name);
      if (item == null) {
        return;
      }
      _clickedSeriesKey = item.seriesKey;
    }
    final after = activeSeriesKey;
    if (before == after) return;

    _applyHighlightState(trigger: item, before: before, after: after, fromClick: true, option: option);
  }

  void clear({ChartOption? option}) {
    final before = activeSeriesKey;
    _hoveredSeriesKey = null;
    _clickedSeriesKey = null;
    final after = activeSeriesKey;
    if (before == after || !hasContext) return;

    _applyHighlightState(trigger: null, before: before, after: after, fromClick: false, option: option);
  }

  void _applyHighlightState({
    required LegendItem? trigger,
    required SeriesKey? before,
    required SeriesKey? after,
    required bool fromClick,
    ChartOption? option,
  }) {
    final activeItem = after == null ? null : context.legendManager[after];

    onHighlightChanged(
      trigger: trigger,
      active: activeItem,
      previous: before == null ? null : context.legendManager[before],
      fromClick: fromClick,
    );

    final targetOption = option ?? context.option;
    final legends = context.legendManager.legends;

    if (activeItem == null) {
      final allSeries = <String>[for (final item in legends) item.seriesKey.value.toString()];
      dispatchAction(
        ElementHighlightBySeriesAction(option: targetOption, highlightSeries: const [], unHighlightSeries: allSeries),
      );
      return;
    }

    final activeSeries = activeItem.seriesKey.value.toString();
    final unHighlightSeries = <String>[];
    for (final item in legends) {
      final key = item.seriesKey.value.toString();
      if (key != activeSeries) {
        unHighlightSeries.add(key);
      }
    }

    dispatchAction(
      ElementHighlightBySeriesAction(
        option: targetOption,
        highlightSeries: [activeSeries],
        unHighlightSeries: unHighlightSeries,
      ),
    );
  }

  void onHoverChanged(LegendItem item, bool enter) {}

  void onClickChanged(LegendItem item, bool highlighted) {}

  void onHighlightChanged({
    required LegendItem? trigger,
    required LegendItem? active,
    required LegendItem? previous,
    required bool fromClick,
  }) {}
}
