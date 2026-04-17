import 'dart:async';
import 'dart:math' as math;

import 'package:d_sample/d_sample.dart';
import 'package:graviz/graviz.dart';

enum SampleStrategy { lttb, median, max, min, first, last }

class SampleTransform<T> implements DataTransform<T> {
  final Accessor<T, int> order;
  final Accessor<T, Object> value;
  final SampleStrategy strategy;
  final int thresholds;

  const SampleTransform({
    required this.order,
    required this.value,
    this.strategy = SampleStrategy.lttb,
    this.thresholds = 2000,
  });

  @override
  FutureOr<List<T>> transform(List<T> input) {
    if (input.length <= thresholds || thresholds <= 0) return input;
    return _sampleGroup(input);
  }

  List<T> _sampleGroup(List<T> group) {
    if (group.length <= thresholds) return group;
    if (strategy == SampleStrategy.lttb) {
      return _lttbSample(group);
    }
    final frameSize = math.max(1, (group.length / thresholds).ceil());
    final result = <T>[];
    var start = 0;
    while (start < group.length) {
      final end = math.min(group.length, start + frameSize);
      final frame = group.sublist(start, end);
      result.add(_pickFrame(frame));
      start = end;
    }
    return result;
  }

  List<T> _lttbSample(List<T> group) {
    final wraps = group
        .map((row) {
          final ov = order.get(row);
          final vv = (asNum(value.get(row), allowDateTime: true) ?? 0).toDouble();
          return _SampleNode(row, ov, vv);
        })
        .where((wrap) => wrap.valid)
        .toList();

    return DSAlgorithms.lttb().process(wraps, thresholds).map((item) => (item as _SampleNode<T>).rawData).toList();
  }

  T _pickFrame(List<T> frame) {
    if (frame.isEmpty) throw StateError('Cannot sample an empty frame.');
    if (strategy == SampleStrategy.first) return frame.first;
    if (strategy == SampleStrategy.last) return frame.last;
    final sorted = [...frame]
      ..sort((a, b) {
        final av = value.get(a);
        final bv = value.get(b);
        return CompareUtil.compareObj(av, bv);
      });
    return switch (strategy) {
      SampleStrategy.min => sorted.first,
      SampleStrategy.max => sorted.last,
      SampleStrategy.median => sorted[sorted.length ~/ 2],
      SampleStrategy.lttb || SampleStrategy.first || SampleStrategy.last => frame.first,
    };
  }
}

final class _SampleNode<T> implements SamplingData {
  final T rawData;
  late final int order;
  late final double value;
  late final bool valid;

  _SampleNode(this.rawData, this.order, this.value);

  @override
  int get samplingOrder => order;

  @override
  double get samplingValue => value;
}
