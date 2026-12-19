import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

mixin KeyFrameMixin on ViewNode {
  /// 关键帧内容或就绪状态发生变化时需要通知的监听器
  final Set<VoidCallback> _keyframeListeners = {};

  /// 视觉状态变更版本，每次发出关键帧变更通知时递增
  int _visualVersion = 0;

  /// 批量提交期间延后通知，避免监听器读取中间状态
  bool _batchingChanges = false;

  /// 本次批量提交是否产生了视觉变化
  bool _pendingChange = false;

  /// 供关键帧快照检测元素集合和布局变化
  int get visualVersion => _visualVersion;

  /// 当前视图是否具备可捕获的关键帧状态，默认要求已有尺寸且不在动画中
  /// 空元素集合也可以是合法关键帧，子类可补充布局完成条件
  bool get isKeyframeReady => hasSize && !isInAnimation;

  /// 注册关键帧变更监听器，同一个回调只保存一次
  void addKeyframeListener(VoidCallback listener) => _keyframeListeners.add(listener);

  /// 移除关键帧变更监听器，未注册的回调不产生影响
  void removeKeyframeListener(VoidCallback listener) => _keyframeListeners.remove(listener);

  /// 递增视觉版本并通知当前监听器，复制集合以允许回调中增删监听器
  @protected
  void notifyKeyframeChanged() {
    if (_batchingChanges) {
      _pendingChange = true;
      return;
    }
    _visualVersion++;
    if (_keyframeListeners.isEmpty) return;
    for (final listener in _keyframeListeners.toList(growable: false)) {
      listener();
    }
  }

  /// 将同步提交中的多次关键帧变更合并为一次通知
  @protected
  void batchKeyframeChanges(VoidCallback update) {
    final wasBatching = _batchingChanges;
    _batchingChanges = true;
    try {
      update();
    } finally {
      _batchingChanges = wasBatching;
      if (!wasBatching && _pendingChange) {
        _pendingChange = false;
        notifyKeyframeChanged();
      }
    }
  }

  @override
  @mustCallSuper
  void dispose() {
    _keyframeListeners.clear();
    super.dispose();
  }
}
