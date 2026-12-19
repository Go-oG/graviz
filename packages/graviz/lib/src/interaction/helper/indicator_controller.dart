import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 坐标系指示器 / Crosshair 状态控制器：统一去重、跨坐标系切换与安全隐藏
class CoordIndicatorController {
  CoordView? _lastCoord;
  Offset? _lastPosition;

  CoordView? get lastCoord => _lastCoord;

  Offset? get lastPosition => _lastPosition;

  bool get hasActive => _lastCoord != null;

  /// 显示指示器；若位置与坐标系均未变化或配置为空则返回 false
  bool show(Context context, CoordView coord, List<Indicator> config, Offset globalPosition) {
    if (config.isEmpty) {
      hide(context);
      return false;
    }
    if (identical(_lastCoord, coord) && _lastPosition == globalPosition) {
      return false;
    }
    if (!identical(_lastCoord, coord)) {
      hide(context);
    }
    _lastCoord = coord;
    _lastPosition = globalPosition;
    if (!context.actionDispatcher.isDisposed) {
      context.dispatchAction(
        context,
        CoordIndicatorAction.show(coord: coord.coord, config: config, position: globalPosition),
      );
    }
    return true;
  }

  void hide(Context? context) {
    final prev = _lastCoord;
    _lastCoord = null;
    _lastPosition = null;
    if (prev == null || context == null || context.actionDispatcher.isDisposed) {
      return;
    }
    context.dispatchAction(context, CoordIndicatorAction.hide(coord: prev.coord));
  }

  void reset() {
    _lastCoord = null;
    _lastPosition = null;
  }
}
