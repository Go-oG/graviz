import 'package:graviz/graviz.dart';

/// 跨帧插入或重排图层时应返回稳定的语义键
typedef KeyframeLayerKeyResolver = Object Function(KeyframeFrame frame, MarkView view, int index);
typedef KeyframeElementKeyResolver = Object Function(KeyframeFrame frame, MarkView view, MarkElement element);
typedef KeyframeGroupKeyResolver = Object? Function(KeyframeFrame frame, MarkView view, MarkElement element);

/// 一个关键帧对应的完整渲染子树
class KeyframeFrame {
  final Object key;
  final ViewNode root;

  const KeyframeFrame({required this.key, required this.root});

  Iterable<MarkView> get markViews sync* {
    yield* _collectMarkViews(root);
  }

  Iterable<MarkView> _collectMarkViews(ViewNode node) sync* {
    if (node is MarkView) {
      yield node;
      return;
    }
    if (node is ViewGroupNode) {
      for (final child in node.children) {
        yield* _collectMarkViews(child);
      }
    }
  }
}

/// 关键帧过渡期间使用的元素引用
class KeyframeVisualElement {
  final KeyframeFrame frame;
  final MarkView view;
  final MarkElement element;

  const KeyframeVisualElement({required this.frame, required this.view, required this.element});
}

/// 默认按图层位置关联，自定义图层顺序时使用 layerKeyOf 指定语义键
Object defaultKeyframeLayerKey(KeyframeFrame frame, MarkView view, int index) => index;

Object defaultKeyframeElementKey(KeyframeFrame frame, MarkView view, MarkElement element) {
  if (element is LeafElement) {
    final animationKey = element.datum.animationKey;
    if (animationKey != null && animationKey.isNotEmpty) {
      return animationKey;
    }
  }

  const marker = ':Mark:';
  final id = element.id;
  final markerIndex = id.indexOf(marker);
  if (markerIndex >= 0) {
    return id.substring(markerIndex + marker.length);
  }
  return id;
}

Object? defaultKeyframeGroupKey(KeyframeFrame frame, MarkView view, MarkElement element) => null;
