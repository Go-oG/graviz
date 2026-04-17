import 'dart:ui';

import 'package:graviz/graviz.dart';

final class PathPoint {
  /// 当前点在画布上的坐标
  final Offset position;

  /// 当前点处的单位切向量
  final Offset tangent;

  /// 当前点处的单位法向量
  ///
  /// 屏幕坐标 y 轴向下时，该方向为行进方向的右侧。
  final Offset normal;

  /// 当前点在整条路径上的累计长度
  final double globalLen;

  /// 当前点在当前曲线片段上的累计长度
  final double localLen;

  /// 当前点所属子路径的索引
  final int subPathIndex;

  /// 当前点所属曲线片段的索引
  final int curveIndex;

  const PathPoint({
    required this.position,
    required this.tangent,
    required this.normal,
    required this.globalLen,
    required this.localLen,
    required this.subPathIndex,
    required this.curveIndex,
  });

  PathPoint copyWith({
    Offset? position,
    Offset? tangent,
    Offset? normal,
    double? globalLen,
    double? localLen,
    int? subPathIndex,
    int? curveIndex,
  }) {
    return PathPoint(
      position: position ?? this.position,
      tangent: tangent ?? this.tangent,
      normal: normal ?? this.normal,
      globalLen: globalLen ?? this.globalLen,
      localLen: localLen ?? this.localLen,
      subPathIndex: subPathIndex ?? this.subPathIndex,
      curveIndex: curveIndex ?? this.curveIndex,
    );
  }
}

/// 将向量归一化为单位向量
///
/// 零向量或非有限向量返回 [fallback]。
Offset normalizeVector(Offset value, {Offset fallback = const Offset(1, 0)}) {
  final distance = value.distance;
  if (distance <= kAccuracy || !distance.isFinite) {
    return fallback;
  }
  return Offset(value.dx / distance, value.dy / distance);
}

/// 路径范围信息
final class PathSampleRange {
  /// 范围起点在采样点列表中的索引
  final int startIndex;

  /// 范围终点在采样点列表中的索引
  final int endIndex;

  /// 范围起点在整条路径上的累计长度
  final double startLen;

  /// 范围终点在整条路径上的累计长度
  final double endLen;

  /// 范围内采样点的包围盒
  final Rect bounds;

  /// 当前范围是否对应完整的闭合子路径
  final bool isClosed;

  const PathSampleRange({
    required this.startIndex,
    required this.endIndex,
    required this.startLen,
    required this.endLen,
    required this.bounds,
    this.isClosed = false,
  });
}
