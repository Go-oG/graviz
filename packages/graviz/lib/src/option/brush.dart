import 'dart:ui';

import 'package:equatable/equatable.dart';
import 'package:graviz/graviz.dart';

typedef BrushMaskPainter = void Function(Canvas2 canvas, Rect bounds, Rect selectionRect, Brush brush);

typedef BrushHandlesPainter = void Function(Canvas2 canvas, Rect selectionRect, Brush brush);

enum BrushMode { xy, x, y }

enum BrushHitStrategy {
  /// 元素包围盒与 brushRect 相交即命中
  intersect,

  /// 元素包围盒完全落入 brushRect 才命中
  contain,

  /// 元素中心点落入 brushRect 才命中
  center,
}

class Brush extends Equatable {
  final BrushMode mode;
  final bool supportMulti;
  final BrushHitStrategy strategy;
  final bool series;

  /// 最小触发尺寸，小于该尺寸则 end 时不提交 commit
  final double minSelectionSize;

  /// 是否在拖动过程中持续发 BrushChangeEvent
  final bool emitChangeDuringUpdate;

  ///supportMulti 为 false 的情况下，是否支持『单击清除所有选框』。
  final bool removeOnClick;

  /// 点击背景是否移除已有 brush
  final bool removeOnTapOutside;
  final bool allowMove;

  ///默认情况，刷选或者移动选区的时候，会不断得发brushSelected事件，从而告诉外界选中的内容。
  /// 但是频繁的事件可能导致性能问题，或者动画效果很差。所以 brush 组件提供了 brush.throttleType，brush.throttleDelay 来解决这个问题。
  /// true：表示只有停止动作了（即一段时间没有操作了），才会触发事件。时间阈值由 brush.throttleDelay 指定
  /// false：表示按照一定的频率触发事件，时间间隔由 brush.throttleDelay 指定
  final bool throttleDebounce;
  final int throttleDelay;
  final double handleRadius;
  final PaintStyle style;

  /// 自定义蒙层绘制函数，为空时使用默认绘制
  final BrushMaskPainter? maskPainter;

  /// 自定义控制点绘制函数，为空时使用默认绘制
  final BrushHandlesPainter? handlesPainter;

  /// 最小框宽高
  final double minWidth;
  final double minHeight;
  final Set<BrushHitPart> selectedHandles;

  const Brush({
    this.supportMulti = true,
    this.allowMove = true,
    this.throttleDebounce = false,
    this.throttleDelay = 0,
    this.removeOnClick = true,
    this.style = const PaintStyle(fillColor: Color(0x4D2196F3)),
    this.mode = BrushMode.xy,
    this.strategy = BrushHitStrategy.intersect,
    this.minSelectionSize = 2,
    this.emitChangeDuringUpdate = false,
    this.handleRadius = 16,
    this.maskPainter,
    this.handlesPainter,
    this.minWidth = 2,
    this.minHeight = 2,
    this.removeOnTapOutside = true,
    this.selectedHandles = const {
      BrushHitPart.top,
      BrushHitPart.left,
      BrushHitPart.right,
      BrushHitPart.bottom,
      BrushHitPart.bottomLeft,
      BrushHitPart.bottomRight,
      BrushHitPart.topLeft,
      BrushHitPart.topRight,
    },
    this.series = false,
  });

  @override
  List<Object?> get props => [
    mode,
    supportMulti,
    strategy,
    series,
    minSelectionSize,
    emitChangeDuringUpdate,
    removeOnClick,
    removeOnTapOutside,
    allowMove,
    throttleDebounce,
    throttleDelay,
    handleRadius,
    style,
    maskPainter,
    handlesPainter,
    minWidth,
    minHeight,
    selectedHandles,
  ];
}
