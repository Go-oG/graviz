import 'dart:math' as math;

import 'package:d_sample/d_sample.dart';
import 'package:graviz/graviz.dart';

class SampleMarkTransform extends MarkTransform {
  final SampleStrategy strategy;
  final int thresholds;
  final List<Dim> groupBy;
  final Dim xDim;
  final Dim yDim;

  const SampleMarkTransform({
    this.strategy = SampleStrategy.lttb,
    this.thresholds = 2000,
    this.groupBy = const [Dim.series, Dim.style],
    this.xDim = Dim.x,
    this.yDim = Dim.y,
  });

  @override
  Set<Dim> get dataDimSets => Set.unmodifiable([...groupBy, xDim, yDim]);

  @override
  List<DataRow> onPreBuild(context, mark, List<DataRow> input) {
    if (input.length <= thresholds || thresholds <= 0) return input;
    final groups = TransformUtil.groupRows(input, groupBy);
    return groups.values.expand(_sampleGroup).toList();
  }

  List<DataRow> _sampleGroup(List<DataRow> group) {
    if (group.length <= thresholds) return group;
    if (strategy == SampleStrategy.lttb) {
      return _sampleLttb(group);
    }
    final frameSize = math.max(1, (group.length / thresholds).ceil());
    final result = <DataRow>[];
    var start = 0;
    while (start < group.length) {
      final end = math.min(group.length, start + frameSize);
      final frame = group.sublist(start, end);
      result.add(_pickFrame(frame));
      start = end;
    }
    return result;
  }

  List<DataRow> _sampleLttb(List<DataRow> group) {
    _SampleWrap.stringOrder.clear();
    final wraps = group.map((row) => _SampleWrap(row, xDim, yDim)).where((wrap) => wrap.valid).toList();
    if (wraps.length <= thresholds) return group;
    return DSAlgorithms.lttb().process(wraps, thresholds).map((item) => (item as _SampleWrap).row).toList();
  }

  DataRow _pickFrame(List<DataRow> frame) {
    if (frame.isEmpty) throw StateError('Cannot sample an empty frame.');
    if (strategy == SampleStrategy.first) return frame.first;
    if (strategy == SampleStrategy.last) return frame.last;
    final sorted = [...frame]
      ..sort((a, b) {
        final av = a.getNumber(yDim) ?? 0;
        final bv = b.getNumber(yDim) ?? 0;
        return av.compareTo(bv);
      });
    return switch (strategy) {
      SampleStrategy.min => sorted.first,
      SampleStrategy.max => sorted.last,
      SampleStrategy.median => sorted[sorted.length ~/ 2],
      SampleStrategy.lttb || SampleStrategy.first || SampleStrategy.last => frame.first,
    };
  }

  @override
  List<Object?> get props => [strategy, thresholds, groupBy, xDim, yDim];
}

final class _SampleWrap implements SamplingData {
  static final Map<Object?, int> stringOrder = {};

  final DataRow row;
  late final int order;
  late final double value;
  late final bool valid;

  _SampleWrap(this.row, Dim xDim, Dim yDim) {
    final y = row.getNumber(yDim);
    valid = y != null;
    value = y ?? 0;
    final x = row[xDim];
    if (x is int) {
      order = x;
    } else if (x is double) {
      order = x.round();
    } else if (x is DateTime) {
      order = x.millisecondsSinceEpoch;
    } else {
      order = stringOrder.putIfAbsent(x, () => stringOrder.length);
    }
  }

  @override
  int get samplingOrder => order;

  @override
  double get samplingValue => value;
}
