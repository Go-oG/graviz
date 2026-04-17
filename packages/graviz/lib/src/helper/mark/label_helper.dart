import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

final class LabelHelper {
  LabelHelper._();

  static void updateLabel(MarkElement node) {
    final mark = node.mark;
    final config = mark.label;
    final shape = node.shape;
    final labelList = node.labels;
    if (config == null || shape is EmptyShape) {
      disposeList(labelList);
      node.labels = const [];
      return;
    }
    final pos = mark.getLabelPosition(node);

    final offset = config.offset(node);

    final res = shape.labelPosition(pos);

    final newLabelSet = _resolveLabelData(config, node);

    if (newLabelSet == null) {
      disposeList(labelList);
      node.labels = const [];
      return;
    }

    final labelPosition = res.position.translate2(offset);
    final items = newLabelSet.items;
    if (labelList.length == items.length &&
        Iterable<int>.generate(items.length).every((i) => labelList[i].text == items[i].text)) {
      for (var i = 0; i < items.length; i++) {
        _updateLabel(labelList[i], config, node, items[i], labelPosition, res.align);
      }
      return;
    }
    final oldKeys = _labelKeysOf(labelList.map((e) => e.text));
    final newKeys = _labelKeysOf(newLabelSet.items.map((e) => e.text));
    final diffResult = Diff.diffData(oldKeys, newKeys);

    final oldLabelMap = <_LabelDiffKey, Text2>{};
    for (var i = 0; i < oldKeys.length; i++) {
      oldLabelMap[oldKeys[i]] = labelList[i];
    }
    final newItemMap = <_LabelDiffKey, LabelItem>{};
    for (var i = 0; i < newKeys.length; i++) {
      newItemMap[newKeys[i]] = newLabelSet.items[i];
    }

    for (final key in diffResult.removeSet) {
      oldLabelMap[key]?.dispose();
    }

    final labels = newKeys.map((key) {
      final item = newItemMap[key]!;
      final label = oldLabelMap[key];
      if (label != null && !diffResult.addSet.contains(key)) {
        _updateLabel(label, config, node, item, labelPosition, res.align);
        return label;
      }
      return _createLabel(config, node, item, labelPosition, res.align);
    }).toList();
    node.labels = labels;
  }

  /// 统一执行候选筛选、数量限制、标签清理和布局变换
  static Set<MarkElement> updateLabels(
    MarkView view,
    Iterable<MarkElement>? values, {
    Iterable<MarkElement> previous = const [],
  }) {
    if (values == null) return Set<MarkElement>.identity();
    final nodeList = values is List<MarkElement> ? values : values.toList();
    final config = view.mark.label;
    var candidates = nodeList;
    if (config != null && (config.maxVisibleCount != null || config.minVisibleScale > 0)) {
      final scale = view.coord.contentScale;
      final viewport = view.visibleContentBox;
      candidates = math.min(scale.dx.abs(), scale.dy.abs()) < config.minVisibleScale
          ? <MarkElement>[]
          : nodeList.where((e) => e.shape.boundary.asRect.inflate(1).overlaps(viewport)).toList();
      candidates.sort((a, b) => a.drawOrder.compareTo(b.drawOrder));
    }
    final selected = Set<MarkElement>.identity();
    if (config != null) {
      final selection = config.selector.selectDrawLabel(candidates);
      selected.addAll(config.maxVisibleCount == null ? selection : selection.take(config.maxVisibleCount!));
    }
    final stale = Set<MarkElement>.identity()
      ..addAll(previous)
      ..addAll(nodeList);
    for (final element in stale) {
      if (!selected.contains(element)) element.disposeLabel();
    }
    for (final element in selected) {
      updateLabel(element);
    }
    final transform = config?.transform;
    if (transform != null && selected.isNotEmpty) {
      final boundary = view.coord.paintBoundary ?? RectBoundary.fromRect(view.visibleContentBox);
      transform.transform(view, selected, boundary);
    }
    return selected;
  }

  /// 给定boundary 和文本相对对齐方式，计算出绘制文本需要的对齐点和对齐方式
  /// 例如当pos 为top时表示文本的底部在boundary顶部，
  /// pos 为center right 时，文本的left等于boundary.right ,返回的结果中 position 为boundary 的centerRight，
  /// 实际结果需参考Text2 的绘制说明
  static LabelResult computeOfShape(Shape shape, LabelPosition pos, [Offset offset = Offset.zero]) {
    final boundary = shape.clipBox ?? shape.boundary;
    final result = pos.apply(boundary);
    final origin = shape.transformOrigin ?? shape.boundary.boxCenter;
    final position = Offset(
      origin.dx + (result.position.dx - origin.dx) * shape.scaleX,
      origin.dy + (result.position.dy - origin.dy) * shape.scaleY,
    );
    return LabelResult(position + offset, result.align);
  }

  static List<_LabelDiffKey> _labelKeysOf(Iterable<String> texts) {
    final textCountMap = <String, int>{};
    final keys = <_LabelDiffKey>[];
    for (final text in texts) {
      final count = textCountMap[text] ?? 0;
      textCountMap[text] = count + 1;
      keys.add(_LabelDiffKey(text, count));
    }
    return keys;
  }

  static LabelData? _resolveLabelData(DataLabel config, MarkElement node) {
    if (config.text != null) {
      return config.text!(node);
    }
    if (node is LeafElement && node.hasOriginData(Dim.label)) {
      final value = node.datum.rowDimData(Dim.label);
      return LabelData([LabelItem(const ObjectFormatter().format(value))]);
    }
    if (node is LeafElement) {
      for (final dim in const [Dim.y, Dim.x]) {
        final value = node.datum.rowDimData(dim);
        if (value is num) {
          return LabelData([LabelItem(const ObjectFormatter().format(value))]);
        }
      }
    }
    logW('未找到标签文本，请设置 DataLabel.text 或 Dim.label 维度数据');
    return null;
  }

  static Text2 _createLabel(DataLabel config, MarkElement node, LabelItem item, Offset position, Alignment align) {
    return Text2(
      text: item.text,
      labelStyle: item.style ?? config.resolveStyle(node),
      labelLine: config.labelLine,
      align: align,
      alignPoint: _labelPositionOf(position, item),
    )..show = true;
  }

  static void _updateLabel(
    Text2 label,
    DataLabel config,
    MarkElement node,
    LabelItem item,
    Offset position,
    Alignment align,
  ) {
    label
      ..show = true
      ..alpha = 1
      ..labelLine = config.labelLine
      ..labelLinePath = null
      ..update(
        style: item.style ?? config.resolveStyle(node),
        position: _labelPositionOf(position, item),
        align: align,
      );
  }

  static Offset _labelPositionOf(Offset position, LabelItem item) {
    final offset = item.offset;
    if (offset == null) {
      return position;
    }
    return position.translate2(offset);
  }
}

final class _LabelDiffKey {
  final String text;
  final int index;

  const _LabelDiffKey(this.text, this.index);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is _LabelDiffKey && text == other.text && index == other.index;

  @override
  int get hashCode => Object.hash(text, index);
}
