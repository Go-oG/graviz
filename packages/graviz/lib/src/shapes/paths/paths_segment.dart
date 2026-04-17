import 'package:dart_graph/dart_graph.dart';
import 'package:flutter/foundation.dart';

import 'model.dart';

/// 路径曲线片段的索引和长度信息
final class PathsSegment {
  /// 当前片段对应的曲线表示
  final Curve curve;

  /// 当前片段对应的片段组
  final List<Curve> group;

  /// 当前片段对应的片段组在所有片段组中的索引
  final int groupIndex;

  /// 当前片段在所有片段中的索引
  final int globalIndex;

  /// 当前片段在 [group] 中的索引
  final int index;

  /// 当前片段在全局路径上的起始偏移
  final double startLen;

  /// 当前片段在全局路径上的结束偏移
  final double endLen;

  final PathSampleRange? _sampleRange;
  final PathSampleRange? Function()? _sampleRangeResolver;
  final PathSampleRange? Function(int globalIndex)? _indexedSampleRangeResolver;

  /// 当前片段对应的采样点范围（未预采样时按需计算）
  PathSampleRange? get sampleRange =>
      _sampleRange ?? _indexedSampleRangeResolver?.call(globalIndex) ?? _sampleRangeResolver?.call();

  const PathsSegment({
    required this.group,
    required this.curve,
    required this.globalIndex,
    required this.groupIndex,
    required this.index,
    required this.startLen,
    required this.endLen,
    required PathSampleRange? sampleRange,
    PathSampleRange? Function()? sampleRangeResolver,
    @internal PathSampleRange? Function(int globalIndex)? indexedSampleRangeResolver,
  }) : _sampleRange = sampleRange,
       _sampleRangeResolver = sampleRangeResolver,
       _indexedSampleRangeResolver = indexedSampleRangeResolver;

  /// 当前片段的路径长度
  double get length => endLen - startLen;
}
