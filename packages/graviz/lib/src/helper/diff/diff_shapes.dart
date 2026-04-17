import 'package:graviz/graviz.dart';

import 'diff_anim_helper.dart';

typedef DiffShapesAnimationFun<S extends Object> = AnimData? Function(S shape, DiffType type, int count);

typedef DiffShapesFrameFun<S extends Object, V> =
    Object? Function(S shape, DiffType type, V begin, V end, AnimData spec);

final class DiffShapes<S extends Object, K extends Object, V> {
  static const defaultAnimation = AnimData(
    animation: NoAnimation(),
    duration: Duration(milliseconds: 300),
  );

  final List<S> Function() oldDataFun;
  final List<S> Function() newDataFun;
  final K Function(S) keyFun;
  final V Function(S, DiffType type) startValueFun;
  final V Function(S, DiffType type) endValueFun;

  final void Function(S shape, V begin, V end, double t) applyFun;

  final Object? animation;
  final DiffShapesAnimationFun<S>? animationFun;
  final DiffShapesFrameFun<S, V>? frameFun;

  /// 第一个参数为动画进度
  /// 第二个参数为当前差异类型 [DiffType]
  /// 第三个参数为当前动画分组对应的节点
  /// 第四个参数为当前应参与渲染的所有节点（包含非动画节点，不含无退场动画的移除节点）
  final VoidFun4<double, DiffType, List<S>, List<S>> onOnceFrameUpdate;

  final Fun1<List<S>> onAnimateStart;
  final Fun1<List<S>> onAnimateEnd;

  /// ======== 布局 / 动画运行期状态 ========
  late final DiffResult<K> diffResult;
  late final ShapeDiffSnap<S, K, V> snap;

  List<S> _activeShapes = const [];
  bool _didLayout = false;
  bool _canceled = false;
  bool _didCallAnimateStart = false;
  bool _didCallAnimateEnd = false;

  DiffShapes({
    required this.oldDataFun,
    required this.newDataFun,
    required this.keyFun,
    required this.startValueFun,
    required this.endValueFun,
    required this.applyFun,
    required this.onOnceFrameUpdate,
    required this.onAnimateStart,
    required this.onAnimateEnd,
    this.animation = defaultAnimation,
    this.animationFun,
    this.frameFun,
  }) {
    if (animation != null && animation is! AnimData && animation is! AnimationSpec) {
      throw ArgumentError.value(
        animation,
        'animation',
        '只支持 AnimData、AnimationSpec 或 null',
      );
    }
  }

  /// 当前动画轮次实际参与渲染的图形集合（仅包含新图形与参与退场动画的旧图形）
  List<S> get activeShapes => _activeShapes;

  /// 显式取消当前差异动画，阻止后续帧更新与结束回调
  void cancel() {
    _canceled = true;
  }

  Map<K, S> _buildKMap(List<S> shapeList) {
    final Map<K, S> shapeMap = {};
    for (final s in shapeList) {
      shapeMap[keyFun(s)] = s;
    }
    return shapeMap;
  }

  bool _begin() {
    final oldShapeList = oldDataFun();
    final newShapeList = newDataFun();

    if (oldShapeList.isEmpty && newShapeList.isEmpty) {
      diffResult = Diff.diffData(<K>[], <K>[]);
      snap = ShapeDiffSnap(
        oldShapeList: oldShapeList,
        oldKMap: const {},
        oldKVMap: const {},
        newShapeList: newShapeList,
        newKMap: const {},
        newKVMap: const {},
      );
      return true;
    }

    final oldKMap = _buildKMap(oldShapeList);
    final newKMap = _buildKMap(newShapeList);
    diffResult = Diff.diffData(oldKMap.keys, newKMap.keys);

    final oldKVMap = <K, V>{};
    final newKVMap = <K, V>{};

    for (final key in diffResult.addSet) {
      final shape = newKMap[key]!;
      oldKVMap[key] = startValueFun(shape, DiffType.add);
      newKVMap[key] = endValueFun(shape, DiffType.add);
    }
    for (final key in diffResult.updateSet) {
      oldKVMap[key] = startValueFun(oldKMap[key]!, DiffType.update);
      newKVMap[key] = endValueFun(newKMap[key]!, DiffType.update);
    }
    for (final key in diffResult.removeSet) {
      final shape = oldKMap[key]!;
      oldKVMap[key] = startValueFun(shape, DiffType.remove);
      newKVMap[key] = endValueFun(shape, DiffType.remove);
    }

    snap = ShapeDiffSnap(
      oldShapeList: oldShapeList,
      oldKMap: oldKMap,
      oldKVMap: oldKVMap,
      newShapeList: newShapeList,
      newKMap: newKMap,
      newKVMap: newKVMap,
    );
    return false;
  }

  /// 只能调用一次
  List<AnimNode> layout(bool coordTransposed) {
    if (_didLayout) {
      throw StateError('DiffShapes.layout() can only be called once.');
    }
    _didLayout = true;
    if (_canceled) {
      return const [];
    }

    final isEmpty = _begin();
    if (isEmpty) {
      _activeShapes = const [];
      _callAnimationEnd();
      return const [];
    }

    final frameData = _buildFrameData(coordTransposed);
    _restoreShapes(frameData);

    final animNodeList = _createAnimNodes(frameData);
    if (animNodeList.isEmpty) {
      _callAnimationEnd();
      return const [];
    }
    return animNodeList;
  }

  _ShapeFrameDatas<S, K, V> _buildFrameData(bool coordTransposed) {
    final noAnimFrames = <_NoAnimShapeFrame<S, V>>[];

    List<_ShapeKeyFrame<S, K, V>> buildFrameSet(
      UniqueList<K> keys,
      DiffType type, {
      bool skipUnchanged = false,
    }) {
      if (keys.isEmpty) {
        return const [];
      }
      final pendingFrames = <_PendingShapeKeyFrame<S, K, V>>[];
      for (final key in keys) {
        final begin = snap.oldKVMap[key] as V;
        final end = snap.newKVMap[key] as V;
        if (skipUnchanged && begin == end) {
          continue;
        }
        pendingFrames.add(
          _PendingShapeKeyFrame(
            key: key,
            type: type,
            shape: _targetShapeOf(key, type),
            begin: begin,
            end: end,
          ),
        );
      }

      if (pendingFrames.isEmpty) {
        return const [];
      }

      final count = pendingFrames.length;
      final localAnimationFun = animationFun;
      final defaultSpec = localAnimationFun == null ? _defaultSpecOf(type) : null;
      List<_ShapeKeyFrame<S, K, V>>? result;

      for (final pending in pendingFrames) {
        final spec = localAnimationFun != null ? localAnimationFun(pending.shape, type, count) : defaultSpec;
        if (!shouldAnimateSpec(spec, count)) {
          noAnimFrames.add(
            _NoAnimShapeFrame(
              shape: pending.shape,
              begin: pending.begin,
              end: pending.end,
            ),
          );
          continue;
        }
        final animSpec = spec!;
        (result ??= <_ShapeKeyFrame<S, K, V>>[]).add(
          _ShapeKeyFrame(
            key: pending.key,
            type: pending.type,
            shape: pending.shape,
            begin: pending.begin,
            end: pending.end,
            spec: animSpec,
            frame: _createAnimFrame(coordTransposed, pending.shape, type, pending.begin, pending.end, animSpec),
          ),
        );
      }
      return result ?? const [];
    }

    final addFrames = buildFrameSet(diffResult.addSet, DiffType.add);
    final updateFrames = buildFrameSet(
      diffResult.updateSet,
      DiffType.update,
      skipUnchanged: true,
    );
    final removeFrames = buildFrameSet(diffResult.removeSet, DiffType.remove);

    return _ShapeFrameDatas<S, K, V>(
      addFrames: addFrames,
      updateFrames: updateFrames,
      removeFrames: removeFrames,
      noAnimFrames: noAnimFrames,
    );
  }

  S _targetShapeOf(K key, DiffType type) {
    if (type == DiffType.remove) {
      return snap.oldKMap[key]!;
    }
    return snap.newKMap[key] ?? snap.oldKMap[key]!;
  }

  AnimData? _defaultSpecOf(DiffType type) {
    return switch (animation) {
      final AnimData spec => spec,
      final AnimationSpec spec => spec.specOf(type),
      null => null,
      _ => throw ArgumentError.value(
        animation,
        'animation',
        '只支持 AnimData、AnimationSpec 或 null',
      ),
    };
  }

  AnimFrame? _createAnimFrame(bool coordTransposed, S shape, DiffType type, V begin, V end, AnimData spec) {
    final customFrame = frameFun?.call(shape, type, begin, end, spec);
    if (customFrame is AnimFrame) {
      return customFrame;
    }
    if (spec.animation is! NoAnimation && begin is Shape && end is Shape) {
      return spec.animation.createAnimaFrame(coordTransposed, spec, begin, end);
    }
    return null;
  }

  void _restoreShapes(_ShapeFrameDatas<S, K, V> frameData) {
    for (final frame in frameData.noAnimFrames) {
      applyFun(frame.shape, frame.begin, frame.end, 1);
    }
  }

  List<DiffAnimaNode> _createAnimNodes(_ShapeFrameDatas<S, K, V> frameData) {
    final hasRemoves = frameData.removeFrames.isNotEmpty;
    final List<S> allShapes = hasRemoves
        ? <S>[
            for (final key in diffResult.newSet) snap.getShape(key),
            for (final frame in frameData.removeFrames) frame.shape,
          ]
        : <S>[for (final key in diffResult.newSet) snap.getShape(key)];
    _activeShapes = allShapes;

    if (frameData.addFrames.isEmpty && !hasRemoves && frameData.updateFrames.isEmpty) {
      return const [];
    }

    final coordinator = DiffAnimCoordinator(
      isActive: () => !_canceled,
      onStart: _callAnimationStart,
      onEnd: _callAnimationEnd,
      onCancel: cancel,
      onAllRemovesComplete: hasRemoves
          ? () {
              allShapes
                ..clear()
                ..addAll(diffResult.newSet.map(snap.getShape));
            }
          : null,
    );

    final List<DiffAnimaNode> result = [];
    result.addAll(
      buildDiffAnimNodes<S, _ShapeKeyFrame<S, K, V>>(
        entries: [for (final frame in frameData.addFrames) (frame.shape, frame)],
        diffType: DiffType.add,
        allNodes: allShapes,
        specOf: (frame) => frame.spec,
        applyFrame: _applyFrame,
        onFrameUpdate: onOnceFrameUpdate,
        coordinator: coordinator,
      ),
    );
    result.addAll(
      buildDiffAnimNodes<S, _ShapeKeyFrame<S, K, V>>(
        entries: [for (final frame in frameData.removeFrames) (frame.shape, frame)],
        diffType: DiffType.remove,
        allNodes: allShapes,
        specOf: (frame) => frame.spec,
        applyFrame: _applyFrame,
        onFrameUpdate: onOnceFrameUpdate,
        coordinator: coordinator,
      ),
    );
    result.addAll(
      buildDiffAnimNodes<S, _ShapeKeyFrame<S, K, V>>(
        entries: [for (final frame in frameData.updateFrames) (frame.shape, frame)],
        diffType: DiffType.update,
        allNodes: allShapes,
        specOf: (frame) => frame.spec,
        applyFrame: _applyFrame,
        onFrameUpdate: onOnceFrameUpdate,
        coordinator: coordinator,
      ),
    );
    return result;
  }

  void _applyFrame(_ShapeKeyFrame<S, K, V> frame, double t) {
    final animFrame = frame.frame;
    if (animFrame != null) {
      animFrame.spec.animation.applyAnim(animFrame, t);
      return;
    }
    applyFun(frame.shape, frame.begin, frame.end, t);
  }

  void _callAnimationStart() {
    if (_didCallAnimateStart || _canceled) {
      return;
    }
    _didCallAnimateStart = true;

    onAnimateStart.call(List<S>.from(_activeShapes));
  }

  void _callAnimationEnd() {
    if (_didCallAnimateEnd || _canceled) {
      return;
    }
    _didCallAnimateEnd = true;

    onAnimateEnd.call([for (final key in diffResult.newSet) snap.getShape(key)]);
  }
}

final class ShapeDiffSnap<S extends Object, K extends Object, V> {
  final List<S> oldShapeList;
  final Map<K, S> oldKMap;
  final Map<K, V> oldKVMap;

  final List<S> newShapeList;
  final Map<K, S> newKMap;
  final Map<K, V> newKVMap;

  ShapeDiffSnap({
    required this.oldShapeList,
    required this.oldKMap,
    required this.oldKVMap,
    required this.newShapeList,
    required this.newKMap,
    required this.newKVMap,
  });

  S getShape(K key) {
    return (newKMap[key] ?? oldKMap[key])!;
  }
}

final class _ShapeFrameDatas<S extends Object, K extends Object, V> {
  final List<_ShapeKeyFrame<S, K, V>> addFrames;
  final List<_ShapeKeyFrame<S, K, V>> updateFrames;
  final List<_ShapeKeyFrame<S, K, V>> removeFrames;
  final List<_NoAnimShapeFrame<S, V>> noAnimFrames;

  const _ShapeFrameDatas({
    required this.addFrames,
    required this.updateFrames,
    required this.removeFrames,
    required this.noAnimFrames,
  });
}

final class _PendingShapeKeyFrame<S extends Object, K extends Object, V> {
  final K key;
  final DiffType type;
  final S shape;
  final V begin;
  final V end;

  const _PendingShapeKeyFrame({
    required this.key,
    required this.type,
    required this.shape,
    required this.begin,
    required this.end,
  });
}

final class _ShapeKeyFrame<S extends Object, K extends Object, V> {
  final K key;
  final DiffType type;
  final S shape;
  final V begin;
  final V end;
  final AnimData spec;
  final AnimFrame? frame;

  const _ShapeKeyFrame({
    required this.key,
    required this.type,
    required this.shape,
    required this.begin,
    required this.end,
    required this.spec,
    required this.frame,
  });
}

final class _NoAnimShapeFrame<S extends Object, V> {
  final S shape;
  final V begin;
  final V end;

  const _NoAnimShapeFrame({
    required this.shape,
    required this.begin,
    required this.end,
  });
}
