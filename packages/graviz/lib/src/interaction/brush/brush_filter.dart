import 'dart:ui';

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:graviz/graviz.dart';

class BrushFilterInteraction extends AbstractBrushInteraction {
  BrushFilterInteraction({
    required super.brush,
    super.extentGetter,
    super.onBrushStart,
    super.onBrushUpdate,
    super.onBrushEnd,
    super.onBrushRemove,
    super.enable,
    super.events,
  });

  static const _selectionMapper = BrushSelectionMapper();

  // 数据域筛选包括端点。按中心命中时，回调和筛选均容许坐标换算带来的舍入误差。
  double get _tolerance => brush.strategy == BrushHitStrategy.center ? precisionErrorTolerance : 0;

  @override
  Rect hitRectOf(Rect selection) => _tolerance == 0 ? selection : selection.inflate(_tolerance);

  @override
  void didUpdateBrush(Context c, CoordView coord, Rect rect) {
    if (brush.emitChangeDuringUpdate) {
      _applyFilter(c, coord, rect);
    }
  }

  @override
  void didEndBrush(Context c, CoordView coord, Rect rect) {
    _applyFilter(c, coord, rect);
  }

  @override
  void didSyncBrush(Context c, CoordView coord, Rect rect) {
    _applyFilter(c, coord, rect);
  }

  @override
  void didCancelBrush(Context c, CoordView coord) {
    _clearFilter();
  }

  @override
  void didRemoveBrush(Context? c, CoordView? coord, bool emit) {
    _clearFilter();
  }

  @override
  void willDisposeBrush(CoordView? coord) => _clearFilter();

  void _applyFilter(Context c, CoordView coord, Rect rect) {
    // BrushMode 沿屏幕方向定义。反算每个图层自己的数据轴，不重复反转连续 Y。
    final useX = brush.mode == BrushMode.xy || coord.visualAxisOf(AxisDim.x).isX == (brush.mode == BrushMode.x);
    final useY = brush.mode == BrushMode.xy || !useX;
    final selections = Map<Mark, DomainRangeSelection>.identity();
    for (final view in coord.markViews) {
      if ((useX && view.xBinding == null) || (useY && view.yBinding == null)) continue;
      selections[view.mark] = _selectionMapper.selectionOf(c, coord, rect, view: view);
    }
    final marks = selections.keys;
    bool matches(Context context, Mark mark, Datum datum) {
      final selection = selections[mark]!;
      return (!useX || _matchesAxis(datum, context.scaleOf(mark, Dim.x), selection.domainX, isX: true)) &&
          (!useY || _matchesAxis(datum, context.scaleOf(mark, Dim.y), selection.domainY, isX: false));
    }

    if (marks.isEmpty) {
      _clearFilter();
      return;
    }

    if (!brush.series) {
      dispatchAction(
        SetFilterAction(
          filterId: this,
          marks: marks,
          filter: matches,
        ),
      );
      return;
    }

    final selectedSeries = Map<Mark, Set<({Dim dim, Object value})>>.identity();
    for (final mark in marks) {
      final keys = <({Dim dim, Object value})>{};
      for (final datum in c.dataManager.allMarkDatums(mark)) {
        if (matches(c, mark, datum)) {
          keys.add(InteractionUtil.seriesIdentityOfDatum(datum));
        }
      }
      selectedSeries[mark] = keys;
    }
    dispatchAction(
      SetFilterAction(
        filterId: this,
        marks: marks,
        filter: (_, mark, datum) =>
            selectedSeries[mark]?.contains(InteractionUtil.seriesIdentityOfDatum(datum)) ?? false,
      ),
    );
  }

  bool _matchesAxis(
    Datum datum,
    Scale? scale,
    NormalizedRange selection, {
    required bool isX,
  }) {
    final datumRange = PositionPicker.range(datum, scale, isX: isX);
    if (datumRange == null) {
      return false;
    }

    return BrushUtil.matchesRange(
      datumRange.minValue.value,
      datumRange.maxValue.value,
      selection.minValue.value - _tolerance,
      selection.maxValue.value + _tolerance,
      brush.strategy,
    );
  }

  void _clearFilter() {
    dispatchAction(ClearFilterAction(filterId: this));
  }
}
