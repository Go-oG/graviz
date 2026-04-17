import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart';

class LegendView extends ComponentWidget {
  const LegendView({super.key, required super.option, super.controller});

  @override
  State<StatefulWidget> createState() => LegendViewState();
}

class LegendViewState extends ComponentState<LegendView> {
  final _items = ValueObs<List<LegendItem>>([]);
  final _continuousItem = ValueObs<ContinuousLegendItem?>(null);
  final _resolvedType = ValueObs<LegendType>(LegendType.discrete);
  final _pageIndex = ValueObs<int>(0);
  final _continuousFilterId = Object();
  bool _hasContinuousFilter = false;
  bool _hasReceivedActionForContext = false;
  (Dim?, Object?, Object?)? _activeContinuousSignature;

  Legend? get legend => widget.option.legend;

  @override
  List<Type> get chartActionTypes => const [LegendAction];

  @override
  void didUpdateWidget(covariant LegendView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextLegend = legend;
    if (nextLegend == null ||
        !nextLegend.show ||
        !nextLegend.continuous.filterable ||
        nextLegend.direction != AxisDir.horizontal) {
      _clearContinuousFilter();
    }
    final clampedPage = _pageIndex.value.clamp(0, _totalPage - 1);
    if (_pageIndex.value != clampedPage) {
      _pageIndex.value = clampedPage;
    }
  }

  @override
  void dispose() {
    _items.dispose();
    _continuousItem.dispose();
    _resolvedType.dispose();
    _pageIndex.dispose();
    super.dispose();
  }

  @override
  void onChartContextInit(Context context) {
    if (!_hasReceivedActionForContext) {
      _syncFromOption();
    }
  }

  @override
  HandleResult handleChartAction(Context c, ChartAction action) {
    if (action is LegendAction) {
      _hasReceivedActionForContext = true;
      final snapshot = action.snapshot;
      final nextItems = snapshot != null ? snapshot.discreteItems : action.result;
      final nextContinuous = snapshot != null ? snapshot.continuousItem : c.legendManager.continuousLegend;
      final nextType = snapshot != null ? snapshot.resolvedType : c.legendManager.resolvedType;

      if (!_sameItemList(_items.value, nextItems)) {
        _items.value = nextItems;
      }
      _continuousItem.value = nextContinuous;
      _resolvedType.value = nextType;

      _syncContinuousFilterValidity(nextType, nextContinuous);

      final page = (action.pageIndex ?? _pageIndex.value).clamp(
        0,
        _totalPage - 1,
      );
      if (_pageIndex.value != page) {
        _pageIndex.value = page;
      }
      return HandleResult.stopped;
    }
    return HandleResult.continuance;
  }

  @override
  void onChartContextDestroy() {
    _hasReceivedActionForContext = false;
    _activeContinuousSignature = null;
    _clearContinuousFilter();
  }

  void _syncContinuousFilterValidity(LegendType nextType, ContinuousLegendItem? nextContinuous) {
    final nextSignature = nextType == LegendType.continuous && nextContinuous != null
        ? (nextContinuous.dim, nextContinuous.min, nextContinuous.max)
        : null;
    if (_hasContinuousFilter && _activeContinuousSignature != nextSignature) {
      _clearContinuousFilter();
    }
    _activeContinuousSignature = nextSignature;
  }

  static bool _sameItemList(List<LegendItem> a, List<LegendItem> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  void _clearContinuousFilter() {
    final context = chartContext;
    if (!_hasContinuousFilter) {
      return;
    }
    _hasContinuousFilter = false;
    if (context == null || context.actionDispatcher.isDisposed) {
      return;
    }
    context.dispatchAction(
      context,
      ClearFilterAction(filterId: _continuousFilterId),
    );
  }

  void _filterContinuous(ContinuousLegendItem item, RangeValues selected) {
    final context = chartContext;
    if (context == null || context.actionDispatcher.isDisposed) return;
    final min = item.min as num;
    final max = item.max as num;
    if (selected.start == min && selected.end == max) {
      _clearContinuousFilter();
      return;
    }

    final dim = item.dim ?? Dim.style;
    final minSelected = selected.start == min
        ? double.negativeInfinity
        : selected.start;
    final maxSelected = selected.end == max ? double.infinity : selected.end;
    _hasContinuousFilter = true;
    _activeContinuousSignature = (item.dim, item.min, item.max);
    context.dispatchAction(
      context,
      SetFilterAction(
        filterId: _continuousFilterId,
        marks: context.marks.where((mark) {
          final encoder = context.encodeManager.get(mark, dim);
          return context.scaleManager
                  .get(mark, encoder)
                  ?.scaleType
                  .isContinuous ??
              false;
        }),
        filter: (_, _, datum) {
          final value = datum.rowDimData(dim);
          return value is! num ||
              (value >= minSelected && value <= maxSelected);
        },
      ),
    );
  }

  void _syncFromOption() {
    final token = captureLifecycleToken();
    if (!isActiveLifecycleToken(token)) return;
    final manager = chartContext!.legendManager;
    final values = manager.legends.toList();
    if (!_sameItemList(_items.value, values)) {
      _items.value = values;
    }
    _continuousItem.value = manager.continuousLegend;
    _resolvedType.value = manager.resolvedType;
    _syncContinuousFilterValidity(manager.resolvedType, manager.continuousLegend);
    final clampedPage = _pageIndex.value.clamp(0, _totalPage - 1);
    if (_pageIndex.value != clampedPage) {
      _pageIndex.value = clampedPage;
    }
  }

  void _dispatchHoverEvent(LegendItem item, bool enter) {
    dispatchEvent(
      LegendHoverEvent(item: item, enter: enter, legends: _items.value),
    );
  }

  void _dispatchClickEvent(LegendItem item) {
    dispatchEvent(LegendItemClickEvent(item: item, legends: _items.value));
  }

  void _dispatchPageChangedEvent() {
    dispatchEvent(
      LegendPageChangedEvent(
        pageIndex: _pageIndex.value,
        legends: _items.value,
      ),
    );
  }

  void _goPrevPage() {
    final idx = _pageIndex.value;
    if (idx <= 0) return;
    _pageIndex.value = idx - 1;
    _dispatchPageChangedEvent();
  }

  void _goNextPage() {
    final totalPage = _totalPage;
    final idx = _pageIndex.value;
    if (idx >= totalPage - 1) return;
    _pageIndex.value = idx + 1;
    _dispatchPageChangedEvent();
  }

  int get _totalPage {
    final legend = this.legend;
    if (legend == null || !legend.paged || legend.pageSize <= 0) return 1;
    final total = _items.value.length;
    if (total == 0) return 1;
    return (total / legend.pageSize).ceil();
  }

  int get _clampedPageIndex => _pageIndex.value.clamp(0, _totalPage - 1);

  List<LegendItem> get _visibleItems {
    final legend = this.legend;
    final list = _items.value;
    if (legend == null || !legend.paged || legend.pageSize <= 0) return list;
    final start = _clampedPageIndex * legend.pageSize;
    if (start >= list.length) return const [];
    final end = (start + legend.pageSize).clamp(0, list.length);
    return list.sublist(start, end);
  }

  @override
  Widget build(BuildContext context) {
    final legend = this.legend;
    if (legend == null || !legend.show) return const SizedBox.shrink();

    return ValueObsBuilder(
      valueListenable: _resolvedType,
      builder: (ctx, resolvedType, child) {
        if (resolvedType == LegendType.continuous) {
          return ValueObsBuilder(
            valueListenable: _continuousItem,
            builder: (ctx, continuousItem, child) {
              if (continuousItem == null) return const SizedBox.shrink();
              final content = ContinuousLegendView(
                item: continuousItem,
                spec: legend.continuous,
                direction: legend.direction,
                fallbackLabelStyle: widget.option.theme.legendTextStyle,
                onRangeChanged: legend.continuous.filterable
                    ? (range) => _filterContinuous(continuousItem, range)
                    : null,
              );
              return _wrapLegendBox(legend, content);
            },
          );
        }
        return ValueObsBuilder(
          valueListenable: _items,
          builder: (ctx, items, child) {
            if (items.isEmpty) return const SizedBox.shrink();
            if (!legend.paged) {
              return _wrapLegendBox(legend, _buildDiscreteLegendContent(legend));
            }
            return ValueObsBuilder(
              valueListenable: _pageIndex,
              builder: (ctx, pageIndex, child) {
                return _wrapLegendBox(legend, _buildDiscreteLegendContent(legend));
              },
            );
          },
        );
      },
    );
  }

  Widget _wrapLegendBox(Legend legend, Widget content) {
    final title = legend.title;
    final hasTitle = title != null && title.visible;
    return Container(
      constraints: _legendConstraints(legend),
      padding: legend.padding,
      decoration: legend.decoration,
      child: hasTitle
          ? LayoutBuilder(
              builder: (context, constraints) => _withTitle(context, legend, content, constraints),
            )
          : content,
    );
  }

  Widget _withTitle(
    BuildContext context,
    Legend legend,
    Widget content,
    BoxConstraints constraints,
  ) {
    final title = legend.title;
    if (title == null || !title.visible) return content;
    if (constraints.hasBoundedHeight) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title.build(context),
          SizedBox(height: title.gap),
          Flexible(child: content),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title.build(context),
        SizedBox(height: title.gap),
        content,
      ],
    );
  }

  Widget _buildDiscreteLegendContent(Legend legend) {
    final itemWidgets = _visibleItems
        .map((item) => _buildDiscreteLegendItem(legend, item))
        .toList(growable: false);

    if (legend.layout == LegendLayout.wrap) {
      return _buildWrappedItems(legend, itemWidgets);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        switch (legend.layout) {
          case LegendLayout.wrap:
            return _buildWrappedItems(legend, itemWidgets);
          case LegendLayout.scroll:
            return _buildScrollableItems(legend, itemWidgets, constraints);
          case LegendLayout.paged:
            final content = _buildWrappedItems(legend, itemWidgets);
            return _buildPagedItems(legend, content, constraints);
        }
      },
    );
  }

  Widget _buildDiscreteLegendItem(Legend legend, LegendItem item) {
    return ValueListenableBuilder<bool>(
      key: ValueKey(item.seriesKey),
      valueListenable: item.disabledObs,
      builder: (context, disabled, child) {
        final selected = !disabled;
        final content = legend.itemBuilder.build(
          context,
          LegendItemContext(
            item: item,
            selected: selected,
            option: widget.option,
            controller: widget.controller,
            legend: legend,
          ),
        );
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          opaque: false,
          onEnter: (_) {
            if (!item.disabled) _dispatchHoverEvent(item, true);
          },
          onExit: (_) => _dispatchHoverEvent(item, false),
          child: Semantics(
            button: true,
            selected: selected,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => _dispatchClickEvent(item),
              child: content,
            ),
          ),
        );
      },
    );
  }

  Widget _buildWrappedItems(Legend legend, List<Widget> children) {
    if (legend.direction == AxisDir.horizontal) {
      return Wrap(
        direction: Axis.horizontal,
        spacing: legend.hGap,
        runSpacing: legend.vGap,
        alignment: legend.hAlign,
        runAlignment: legend.vAlign,
        clipBehavior: Clip.hardEdge,
        children: children,
      );
    }
    return Wrap(
      direction: Axis.vertical,
      spacing: legend.vGap,
      runSpacing: legend.hGap,
      alignment: legend.vAlign,
      runAlignment: legend.hAlign,
      clipBehavior: Clip.hardEdge,
      children: children,
    );
  }

  Widget _buildScrollableItems(
    Legend legend,
    List<Widget> children,
    BoxConstraints constraints,
  ) {
    if (legend.direction == AxisDir.horizontal) {
      final content = Row(
        mainAxisSize: MainAxisSize.min,
        children: _withGap(children, legend.hGap, axis: AxisDim.x),
      );
      if (!constraints.hasBoundedWidth) return content;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: content,
      );
    }
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: _withGap(children, legend.vGap, axis: AxisDim.y),
    );
    if (!constraints.hasBoundedHeight) return content;
    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: content,
    );
  }

  Widget _buildPagedItems(
    Legend legend,
    Widget content,
    BoxConstraints constraints,
  ) {
    if (_totalPage <= 1) {
      return content;
    }
    final pager = _buildPager(legend);
    if (legend.direction == AxisDir.horizontal) {
      final children = <Widget>[
        content,
        SizedBox(width: legend.pagerGap),
        pager,
      ];
      if (!constraints.hasBoundedWidth) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        );
      }
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(child: content),
          SizedBox(width: legend.pagerGap),
          pager,
        ],
      );
    }
    final children = <Widget>[
      content,
      SizedBox(height: legend.pagerGap),
      pager,
    ];
    if (!constraints.hasBoundedHeight) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(child: content),
        SizedBox(height: legend.pagerGap),
        pager,
      ],
    );
  }

  BoxConstraints _legendConstraints(Legend legend) {
    if (legend.maxWidth == null && legend.maxHeight == null) {
      return const BoxConstraints();
    }

    return BoxConstraints(
      maxWidth: legend.maxWidth ?? double.infinity,
      maxHeight: legend.maxHeight ?? double.infinity,
    );
  }

  Widget _buildPager(Legend legend) {
    final total = _totalPage;
    if (total <= 1) return const SizedBox.shrink();
    final page = _clampedPageIndex;
    final pager = legend.pager;
    return pager.build(
      context,
      LegendPagerContext(
        pageIndex: page,
        pageCount: total,
        canPrevious: page > 0,
        canNext: page < total - 1,
        direction: legend.direction,
        option: widget.option,
        previous: _goPrevPage,
        next: _goNextPage,
      ),
    );
  }

  List<Widget> _withGap(
    List<Widget> children,
    double gap, {
    required AxisDim axis,
  }) {
    if (children.isEmpty) return const [];
    final result = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      if (i > 0) {
        result.add(
          axis == AxisDim.x ? SizedBox(width: gap) : SizedBox(height: gap),
        );
      }
      result.add(children[i]);
    }
    return result;
  }
}
