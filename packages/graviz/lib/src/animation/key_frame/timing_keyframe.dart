import 'package:flutter/animation.dart' as animation;
import 'package:graviz/graviz.dart';

/// TimingKeyframe 中的一帧 Composition
class TimingKeyframeItem {
  final Object key;
  final Composition composition;

  const TimingKeyframeItem({required this.key, required this.composition});
}

/// 按时间顺序播放多个完整 Composition 的关键帧组合
class TimingKeyframe extends Composition {
  final List<TimingKeyframeItem> children;

  /// 单段过渡时长，循环和换向共用同一个播放时钟
  final Duration duration;
  final animation.Curve curve;
  final KeyframeDirection direction;
  final int? iterationCount;
  final bool autoPlay;
  final KeyframeLayerKeyResolver layerKeyOf;
  final KeyframeElementKeyResolver elementKeyOf;
  final KeyframeGroupKeyResolver groupKeyOf;
  final void Function(int index)? onFrameChanged;

  TimingKeyframe({
    required List<TimingKeyframeItem> children,
    this.duration = const Duration(milliseconds: 1000),
    this.curve = animation.Curves.easeInOutSine,
    this.direction = KeyframeDirection.normal,
    this.iterationCount = 1,
    this.autoPlay = true,
    this.layerKeyOf = defaultKeyframeLayerKey,
    this.elementKeyOf = defaultKeyframeElementKey,
    this.groupKeyOf = defaultKeyframeGroupKey,
    this.onFrameChanged,
    super.id,
    super.padding,
  }) : assert(children.isNotEmpty),
       children = List.unmodifiable(children);

  @override
  ViewNode buildCompositionTree(Context context, Map<String, ViewNode> coordViewMap) {
    final frames = [
      for (final child in children)
        KeyframeFrame(key: child.key, root: child.composition.buildCompositionTree(context, coordViewMap)),
    ];
    final view = TimingKeyframeView(
      context,
      frames: frames,
      duration: duration,
      curve: curve,
      direction: direction,
      iterationCount: iterationCount,
      autoPlay: autoPlay,
      layerKeyOf: layerKeyOf,
      elementKeyOf: elementKeyOf,
      groupKeyOf: groupKeyOf,
      onFrameChanged: onFrameChanged,
    );
    view.setPadding(left: padding.left, top: padding.top, right: padding.right, bottom: padding.bottom);
    return view;
  }
}
