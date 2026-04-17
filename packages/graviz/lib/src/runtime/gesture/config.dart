final class GestureConfig {
  final bool enableDoubleTap;
  final bool enableScroll;
  final bool enableZoom;
  final bool enableLongPress;

  /// 为 true 时，双击识别成功会忽略对应的单击回调
  final bool ignoreTapOnDoubleTap;

  /// 为 true 时，长按触发后的指针移动继续派发 longPressUpdate；为 false 时结束长按并转为拖拽
  final bool bypassScrollEventAfterLongPress;

  /// 为 true 时，鼠标按下仅响应主按键（左键）；触控等 buttons == 0 的事件不受影响
  final bool onlyPrimaryButton;

  final int doubleTapAckTime;
  final int longPressAckTime;

  /// 第一次触摸位置与长按事件发生时的位置之间的最大距离平方。默认值：25（5px）
  final int longPressMaxDistanceSquared;

  /// 触发拖拽（离开 pointerDown）前的最小移动距离平方。默认值：9（3px），避免触控微抖吞掉单击与长按
  final double dragSlopSquared;

  /// 两次单击被判定为双击的最大距离平方。默认值：900（30px）
  final double doubleTapSlopSquared;

  /// 连续 hover 位移过滤阈值平方（<= 0 时不过滤同点以外的移动）
  final double hoverMinDistanceSquared;

  const GestureConfig({
    this.enableDoubleTap = false,
    this.enableScroll = true,
    this.enableZoom = true,
    this.enableLongPress = false,
    this.bypassScrollEventAfterLongPress = false,
    this.ignoreTapOnDoubleTap = true,
    this.onlyPrimaryButton = true,
    this.doubleTapAckTime = 250,
    this.longPressAckTime = 350,
    this.longPressMaxDistanceSquared = 25,
    this.dragSlopSquared = 9.0,
    this.doubleTapSlopSquared = 900.0,
    this.hoverMinDistanceSquared = 0.25,
  }) : assert(doubleTapAckTime >= 0, 'doubleTapAckTime must be >= 0'),
       assert(longPressAckTime >= 0, 'longPressAckTime must be >= 0'),
       assert(longPressMaxDistanceSquared >= 0, 'longPressMaxDistanceSquared must be >= 0'),
       assert(dragSlopSquared >= 0, 'dragSlopSquared must be >= 0'),
       assert(doubleTapSlopSquared >= 0, 'doubleTapSlopSquared must be >= 0'),
       assert(hoverMinDistanceSquared >= 0, 'hoverMinDistanceSquared must be >= 0');

  GestureConfig copyWith({
    bool? enableDoubleTap,
    bool? enableScroll,
    bool? enableZoom,
    bool? enableLongPress,
    bool? bypassScrollEventAfterLongPress,
    bool? ignoreTapOnDoubleTap,
    bool? onlyPrimaryButton,
    int? doubleTapAckTime,
    int? longPressAckTime,
    int? longPressMaxDistanceSquared,
    double? dragSlopSquared,
    double? doubleTapSlopSquared,
    double? hoverMinDistanceSquared,
  }) {
    return GestureConfig(
      enableDoubleTap: enableDoubleTap ?? this.enableDoubleTap,
      enableScroll: enableScroll ?? this.enableScroll,
      enableZoom: enableZoom ?? this.enableZoom,
      enableLongPress: enableLongPress ?? this.enableLongPress,
      bypassScrollEventAfterLongPress: bypassScrollEventAfterLongPress ?? this.bypassScrollEventAfterLongPress,
      ignoreTapOnDoubleTap: ignoreTapOnDoubleTap ?? this.ignoreTapOnDoubleTap,
      onlyPrimaryButton: onlyPrimaryButton ?? this.onlyPrimaryButton,
      doubleTapAckTime: doubleTapAckTime ?? this.doubleTapAckTime,
      longPressAckTime: longPressAckTime ?? this.longPressAckTime,
      longPressMaxDistanceSquared: longPressMaxDistanceSquared ?? this.longPressMaxDistanceSquared,
      dragSlopSquared: dragSlopSquared ?? this.dragSlopSquared,
      doubleTapSlopSquared: doubleTapSlopSquared ?? this.doubleTapSlopSquared,
      hoverMinDistanceSquared: hoverMinDistanceSquared ?? this.hoverMinDistanceSquared,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GestureConfig &&
            runtimeType == other.runtimeType &&
            enableDoubleTap == other.enableDoubleTap &&
            enableScroll == other.enableScroll &&
            enableZoom == other.enableZoom &&
            enableLongPress == other.enableLongPress &&
            ignoreTapOnDoubleTap == other.ignoreTapOnDoubleTap &&
            bypassScrollEventAfterLongPress == other.bypassScrollEventAfterLongPress &&
            onlyPrimaryButton == other.onlyPrimaryButton &&
            doubleTapAckTime == other.doubleTapAckTime &&
            longPressAckTime == other.longPressAckTime &&
            longPressMaxDistanceSquared == other.longPressMaxDistanceSquared &&
            dragSlopSquared == other.dragSlopSquared &&
            doubleTapSlopSquared == other.doubleTapSlopSquared &&
            hoverMinDistanceSquared == other.hoverMinDistanceSquared;
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      enableDoubleTap,
      enableScroll,
      enableZoom,
      enableLongPress,
      ignoreTapOnDoubleTap,
      bypassScrollEventAfterLongPress,
      onlyPrimaryButton,
      doubleTapAckTime,
      longPressAckTime,
      longPressMaxDistanceSquared,
      dragSlopSquared,
      doubleTapSlopSquared,
      hoverMinDistanceSquared,
    );
  }
}

enum FlingBehavior { none, fling }
