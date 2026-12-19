import 'dart:async';
import 'dart:ui' show TextDirection;

import 'package:flutter/rendering.dart' show BoxConstraints;
import 'package:graviz/graviz.dart';

import 'constraint_set.dart';
import 'engine/constraint_node.dart';
import 'engine/measurement.dart';
import 'engine/types.dart';
import 'motion.dart';

/// 基础模板只读。每个状态使用独立变量，允许同名辅助对象在状态之间改变配置。
List<ConstraintNode> nodesForState(
  Iterable<ConstraintNode> templates,
  ConstraintSet set,
) {
  final nodes = [for (final template in templates) template.copyWith()];
  for (final node in nodes) {
    set.applyTo(node);
  }
  return [
    ...nodes,
    for (final helper in set.allHelpers) createConstraintNode(helper, set),
  ];
}

/// 一个动态 Mark 布局任务。异步 Shape 构建期间合并进度，避免旧结果覆盖新帧。
class MotionBinding {
  final MotionController controller;
  final MotionSampler _sampler = MotionSampler();
  void Function()? _stop;

  MotionBinding(this.controller);

  void stop() {
    _stop?.call();
    _stop = null;
  }

  void start({
    required CoreMarkView view,
    required LayoutCallback callback,
    required List<ConstraintNode> templates,
    required Map<ConstraintNode, LeafElement> elements,
    required TextDirection textDirection,
    required SizeMode parentWidthMode,
    required SizeMode parentHeightMode,
    required void Function(MotionFrame) apply,
    void Function(MotionFrame)? afterBuild,
  }) {
    stop();
    _sampler.invalidate();
    var stopped = false;
    var pending = false;
    var busy = false;
    var ready = false;

    ConstraintLayoutResult measure(ConstraintSet set) => measureConstraintNodes(
      nodesForState(templates, set),
      constraints: BoxConstraints(maxWidth: view.width, maxHeight: view.height),
      textDirection: textDirection,
      parentWidthMode: parentWidthMode,
      parentHeightMode: parentHeightMode,
    );

    Future<void> render() async {
      if (busy) return;
      busy = true;
      try {
        while (pending && !stopped && callback.active) {
          pending = false;
          final frame = _sampler.sample(controller, measure);
          for (final node in elements.keys) {
            if (node.isVirtual) continue;
            final value = frame[node.id];
            node.xVar.value = value.rect.left;
            node.yVar.value = value.rect.top;
            node.widthVar.value = value.rect.width;
            node.heightVar.value = value.rect.height;
            node.resolveVisibility(
              value.isVisible
                  ? Visibility.visible
                  : value.visibility == Visibility.gone
                  ? Visibility.gone
                  : Visibility.invisible,
            );
          }
          apply(frame);
          await callback.rebuildShapes();
          if (stopped || !callback.active) return;
          for (final MapEntry(key: node, value: element) in elements.entries) {
            if (node.isVirtual || !node.isVisible) continue;
            final value = frame[node.id];
            element.shape
              ..alpha = (element.datum.opacity ?? 1) * value.opacity
              ..rotation = Angle.degrees(value.rotation)
              ..setScale(value.scaleX, value.scaleY);
            if (value.rotation != 0 || value.scaleX != 1 || value.scaleY != 1) {
              view.elementStore.update(element);
            }
          }
          afterBuild?.call(frame);
          if (!ready) {
            ready = true;
            callback.layoutEnd();
          }
          callback.repaint();
        }
      } catch (error, stack) {
        if (!stopped && callback.active) {
          stop();
          callback.layoutError(error, stack);
        }
      } finally {
        busy = false;
      }
    }

    void update() {
      pending = true;
      unawaited(render());
    }

    _stop = () {
      stopped = true;
      controller.removeListener(update);
    };
    controller.addListener(update);
    update();
  }
}
