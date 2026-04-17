import 'dart:ui';

import 'package:graviz/graviz.dart';

class BrushFilterInteraction extends AbstractBrushInteraction {
  BrushFilterInteraction({required super.brush, super.extentGetter, super.enable, super.events});

  static const _selectionMapper = BrushSelectionMapper();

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
  void willDisposeBrush(CoordView? coord) {
    if (hasContext && !context.actionDispatcher.isDisposed) {
      _clearFilter();
    }
  }

  void _applyFilter(Context c, CoordView coord, Rect rect) {
    final selection = _selectionMapper.selectionOf(c, coord, rect);
    final marks = Set<Mark>.identity();
    final markScales = Map<Mark, (Scale?, Scale?)>.identity();
    for (final mark in c.marks) {
      if (identical(c.viewManager.coordViewOfMark(mark), coord) && _supportsPosition(c, mark)) {
        marks.add(mark);
        markScales[mark] = (
          brush.mode == BrushMode.y ? null : c.scaleOf(mark, Dim.x),
          brush.mode == BrushMode.x ? null : c.scaleOf(mark, Dim.y),
        );
      }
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
          filter: (context, mark, datum) {
            final scales = markScales[mark];
            final xScale = scales != null ? scales.$1 : context.scaleOf(mark, Dim.x);
            final yScale = scales != null ? scales.$2 : context.scaleOf(mark, Dim.y);
            return _matchesDatum(datum, selection, xScale: xScale, yScale: yScale);
          },
        ),
      );
      return;
    }

    final selectedSeries = Map<Mark, Set<_BrushSeriesKey>>.identity();
    for (final mark in marks) {
      final scales = markScales[mark]!;
      final keys = <_BrushSeriesKey>{};
      for (final datum in c.dataManager.allMarkDatums(mark)) {
        if (_matchesDatum(datum, selection, xScale: scales.$1, yScale: scales.$2)) {
          keys.add(_seriesKeyOf(datum));
        }
      }
      selectedSeries[mark] = keys;
    }
    dispatchAction(
      SetFilterAction(
        filterId: this,
        marks: marks,
        filter: (_, mark, datum) => selectedSeries[mark]?.contains(_seriesKeyOf(datum)) ?? false,
      ),
    );
  }

  bool _supportsPosition(Context context, Mark mark) {
    return switch (brush.mode) {
      BrushMode.x => context.encoderOf(mark, Dim.x) != null,
      BrushMode.y => context.encoderOf(mark, Dim.y) != null,
      BrushMode.xy => context.encoderOf(mark, Dim.x) != null && context.encoderOf(mark, Dim.y) != null,
    };
  }

  bool _matchesDatum(Datum datum, DomainRangeSelection selection, {required Scale? xScale, required Scale? yScale}) {
    final matchesX = brush.mode == BrushMode.y || _matchesAxis(datum, xScale, selection.domainX, isX: true);
    if (!matchesX) {
      return false;
    }
    return brush.mode == BrushMode.x || _matchesAxis(datum, yScale, selection.domainY, isX: false);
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

    final datumStart = datumRange.minValue.value;
    final datumEnd = datumRange.maxValue.value;
    final selectionStart = selection.minValue.value;
    final selectionEnd = selection.maxValue.value;
    return switch (brush.strategy) {
      BrushHitStrategy.intersect => datumEnd >= selectionStart && datumStart <= selectionEnd,
      BrushHitStrategy.contain => datumStart >= selectionStart && datumEnd <= selectionEnd,
      BrushHitStrategy.center =>
        (datumStart + datumEnd) / 2 >= selectionStart && (datumStart + datumEnd) / 2 <= selectionEnd,
    };
  }

  _BrushSeriesKey _seriesKeyOf(Datum datum) {
    for (final dim in const [Dim.series, Dim.style, Dim.shape]) {
      final value = datum.rowDimData(dim);
      if (value is SeriesKey) {
        return _BrushSeriesKey(value.dim, value.value);
      }
      if (value != null) {
        return _BrushSeriesKey(dim, value);
      }
    }
    final key = datum.series;
    return key == null ? const _BrushSeriesKey(Dim.series, '') : _BrushSeriesKey(key.dim, key.value);
  }

  void _clearFilter() {
    dispatchAction(ClearFilterAction(filterId: this));
  }
}

final class _BrushSeriesKey {
  final Dim dim;
  final Object value;

  const _BrushSeriesKey(this.dim, this.value);

  @override
  bool operator ==(Object other) {
    return identical(this, other) || other is _BrushSeriesKey && dim == other.dim && value == other.value;
  }

  @override
  int get hashCode => Object.hash(dim, value);
}
