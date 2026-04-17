import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart';

enum SliderWheelDirection { always, never, shift, ctrl, alt }

class SliderWheel extends Interaction {
  final double minRange;
  final double wheelSensitivity;
  final SliderWheelDirection x;
  final SliderWheelDirection y;
  final bool transposed;

  late final FrameCoalescer<_WheelBatch> _wheelCoalescer = FrameCoalescer(
    callback: _applyWheelBatch,
    merge: (prev, next) => prev.mergeWith(next),
  );

  SliderWheel({
    super.enable,
    super.events = const [TriggerEvent.drag],
    this.minRange = 0.01,
    this.wheelSensitivity = 0.05,
    this.x = SliderWheelDirection.always,
    this.y = SliderWheelDirection.always,
    this.transposed = false,
  });

  @override
  void onEnableChanged(bool enabled) {
    if (!enabled) {
      _wheelCoalescer.cancel();
    }
  }

  @override
  void onDetach(Context context) {
    _wheelCoalescer.cancel();
    super.onDetach(context);
  }

  double get _safeMinRange => minRange.clamp(0.000001, 1).toDouble();

  @override
  bool hitTest(Context c, Offset globalOffset) => _findWheelCoord(c, globalOffset) != null;

  @override
  void onScrollUpdate(Context c, GestureEvent event) {
    if (!_isWheelEvent(event.rawEvent)) {
      return;
    }

    final coord = _findWheelCoord(c, event.position);
    if (coord == null) {
      return;
    }

    final delta = event.delta.dy != 0 ? event.delta.dy : event.delta.dx;
    if (delta == 0 || !delta.isFinite) {
      return;
    }

    _wheelCoalescer.call(
      _WheelBatch.single(_WheelPayload(coord: coord, position: event.position, deltaDy: delta)),
    );
  }

  void _applyWheelBatch(_WheelBatch batch) {
    if (isDisposed || !enable) {
      return;
    }
    for (final payload in batch.entries.values) {
      _applyWheelPayload(payload);
    }
  }

  void _applyWheelPayload(_WheelPayload payload) {
    if (isDisposed || payload.coord.isDisposed) {
      return;
    }
    final coord = payload.coord;
    final activeAxes = _activeAxes(coord);
    if (activeAxes.isEmpty) {
      return;
    }

    // X/Y 双轴缩放在同一 viewport.batch 内提交，合并为一次重排与重绘
    coord.viewport.batch(() {
      for (final axis in activeAxes) {
        final action = _buildZoomAction(coord, payload.position, payload.deltaDy, axis);
        if (action != null) {
          dispatchAction(action);
        }
      }
    });
  }

  bool _isWheelEvent(PointerEvent event) {
    return event is PointerScrollEvent || (event is PointerMoveEvent && !event.down);
  }

  CoordView? _findWheelCoord(Context c, Offset globalOffset) {
    return findTopCoord(c, globalOffset, useContainerBox: true);
  }

  List<AxisDim> _activeAxes(CoordView coord) {
    final result = <AxisDim>[];
    if (_isModifierKeyActive(x)) {
      result.add(InteractionUtil.resolveInteractionAxis(coord, AxisDim.x, transposed: transposed));
    }
    if (_isModifierKeyActive(y)) {
      result.add(InteractionUtil.resolveInteractionAxis(coord, AxisDim.y, transposed: transposed));
    }
    return result;
  }

  bool _isModifierKeyActive(SliderWheelDirection config) {
    final keyboard = HardwareKeyboard.instance;
    final shift = keyboard.isShiftPressed;
    final ctrl = keyboard.isControlPressed;
    final alt = keyboard.isAltPressed;

    return switch (config) {
      SliderWheelDirection.always => true,
      SliderWheelDirection.never => false,
      SliderWheelDirection.shift => shift && !ctrl && !alt,
      SliderWheelDirection.ctrl => ctrl && !shift && !alt,
      SliderWheelDirection.alt => alt && !shift && !ctrl,
    };
  }

  CoordZoomToRangeAction? _buildZoomAction(CoordView coord, Offset position, double deltaDy, AxisDim axis) {
    final viewport = coord.viewportOf(axis);
    final range = viewport.dataRange;
    final v0 = range.start.value;
    final v1 = range.end.value;
    final currentRange = v1 - v0;
    if (currentRange <= 0) {
      return null;
    }

    final content = coord.windowBox;
    final trackLength = axis == AxisDim.x ? content.width : content.height;
    if (trackLength <= 0) {
      return null;
    }

    final local = coord.globalToLocal(position, includeScroll: false);
    final mousePos = axis == AxisDim.x ? local.dx : local.dy;
    final sliderPos = axis == AxisDim.x ? content.left : content.top;
    final center = _calculateZoomCenter(
      mousePos: mousePos,
      sliderPos: sliderPos,
      trackLength: trackLength,
      v0: v0,
      v1: v1,
    );

    // 使用指数缩放保证因子恒正、高倍率下灵敏度稳定且等量放大/缩小可逆
    final exponent = (deltaDy * wheelSensitivity * 0.1).clamp(-4.0, 4.0);
    final zoomFactor = math.exp(exponent);
    final newRange = math.max(_safeMinRange, math.min(1.0, currentRange * zoomFactor));

    final leftRatio = (center - v0) / currentRange;
    final rightRatio = (v1 - center) / currentRange;

    var newV0 = center - newRange * leftRatio;
    var newV1 = center + newRange * rightRatio;

    if (newV0 < 0) {
      newV0 = 0;
      newV1 = math.min(1.0, newRange);
    } else if (newV1 > 1) {
      newV1 = 1;
      newV0 = math.max(0.0, 1 - newRange);
    }

    if (newV1 <= newV0) {
      return null;
    }

    return CoordZoomToRangeAction(coord: coord.coord, direction: axis, range: NormalizedRange.of(newV0, newV1));
  }

  double _calculateZoomCenter({
    required double mousePos,
    required double sliderPos,
    required double trackLength,
    required double v0,
    required double v1,
  }) {
    final relativePos = mousePos - sliderPos;
    final normalizedPosition = (relativePos / trackLength).clamp(0.0, 1.0).toDouble();
    return v0 + normalizedPosition * (v1 - v0);
  }
}

final class _WheelPayload {
  final CoordView coord;
  final Offset position;
  final double deltaDy;

  const _WheelPayload({required this.coord, required this.position, required this.deltaDy});
}

/// 同帧内按坐标系分别累计滚轮增量，避免跨坐标系切换时覆盖丢失前一个坐标系的输入
final class _WheelBatch {
  final Map<CoordView, _WheelPayload> entries;

  _WheelBatch._(this.entries);

  factory _WheelBatch.single(_WheelPayload payload) {
    final map = Map<CoordView, _WheelPayload>.identity();
    map[payload.coord] = payload;
    return _WheelBatch._(map);
  }

  _WheelBatch mergeWith(_WheelBatch other) {
    for (final entry in other.entries.entries) {
      final coord = entry.key;
      final next = entry.value;
      final prev = entries[coord];
      if (prev == null) {
        entries[coord] = next;
      } else {
        entries[coord] = _WheelPayload(
          coord: coord,
          position: next.position,
          deltaDy: prev.deltaDy + next.deltaDy,
        );
      }
    }
    return this;
  }
}
