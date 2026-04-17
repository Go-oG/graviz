import 'dart:ui';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

const _animationData = AnimData(animation: NoAnimation(), duration: Duration(milliseconds: 100));
const _animation = AnimationSpec(enter: _animationData, update: _animationData, exit: _animationData);
const _spec = AxisSpec(isX: true, animation: _animation);

AxisLabelInfo _label(int index, double position, {String? text}) {
  return AxisLabelInfo(
    scaleData: ScaleData(index: index, allIndex: 10, pos: Normalized(position), value: index),
    value: index,
    label: text ?? 'L$index',
  );
}

class _Harness {
  List<AxisLabelInfo> labels;
  final AxisDim axisDim;
  final bool coordTransposed;
  final bool usePlacement;
  Offset shift = Offset.zero;
  LabelStyle style = const LabelStyle(textStyle: TextStyle(fontSize: 10));
  Alignment align = Alignment.center;
  int repaints = 0;
  AxisLabelShape Function(AxisLabelInfo)? buildLabel;
  final scale = LinearScale();
  List<AnimNode> _nodes = [];

  _Harness(this.labels, {this.axisDim = AxisDim.x, this.coordTransposed = false, this.usePlacement = false});

  late final buffer = AxisBuffer(
    coordTransposed: coordTransposed,
    axisDim: axisDim,
    tickFun: (_, _, _, tick) {
      final start = Offset(tick.tick.pos.value * 200, 0) + shift;
      return AxisTickShape(tick, start, start + const Offset(0, 5), value: tick.tick);
    },
    labelFun: (axisLabel, _, _, label) =>
        buildLabel?.call(label) ??
        AxisLabelShape(
          label,
          alignPoint: Offset(label.scaleData.pos.value * 200, 40) + shift,
          align: align,
          labelStyle: style.copyWith(rotate: axisLabel.rotate),
        ),
    placeLabel: usePlacement
        ? (axisLabel, _, _, label) => (
            position: Offset(label.scaleData.pos.value * 200, 40) + shift,
            align: align,
            style: style.copyWith(rotate: axisLabel.rotate),
          )
        : null,
    calculateFun: (_, _, _, _) => AxisShowData(
      scaleType: ScaleType.linear,
      visibleRange: NormalizedRange.full,
      queryRange: NormalizedRange.full,
      ticks: [for (final label in labels) AxisTickInfo(tick: label.scaleData, value: label.value, label: label.label)],
      labels: labels,
      bands: const [],
      splitLines: const [],
      splitAreas: const [],
    ),
    repaint: () => repaints++,
  );

  List<AnimNode> update({AxisSpec spec = _spec, bool animate = false}) {
    for (final node in _nodes) {
      node.dispose();
    }
    return _nodes = buffer.update(spec, NormalizedRange.full, scale, null, animate: animate);
  }

  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    _nodes = [];
    buffer.dispose();
  }
}

class _ParagraphCanvas extends Canvas2 {
  final paragraphs = <Paragraph>[];

  _ParagraphCanvas(Canvas canvas) : super.from(() {}, canvas, counter: CanvasCounter());

  @override
  void drawParagraph(Paragraph paragraph, Offset offset) {
    paragraphs.add(paragraph);
    super.drawParagraph(paragraph, offset);
  }
}

_ParagraphCanvas _draw(Text2 label) {
  final recorder = PictureRecorder();
  final canvas = _ParagraphCanvas(Canvas(recorder));
  label.draw(canvas, null);
  recorder.endRecording().dispose();
  return canvas;
}

Future<int> _maxAlpha(Text2 label) async {
  final recorder = PictureRecorder();
  label.draw(Canvas2.from(() {}, Canvas(recorder)), null);
  final picture = recorder.endRecording();
  final image = await picture.toImage(64, 64);
  final data = await image.toByteData(format: ImageByteFormat.rawRgba);
  var maxAlpha = 0;
  for (var i = 3; i < data!.lengthInBytes; i += 4) {
    final alpha = data.getUint8(i);
    if (alpha > maxAlpha) maxAlpha = alpha;
  }
  image.dispose();
  picture.dispose();
  return maxAlpha;
}

class _FixedLabel extends AxisLabelShape {
  final Rect rect;
  int disposals = 0;

  _FixedLabel(super.label, this.rect, {super.labelStyle});

  @override
  Rect get boundary => rect;

  @override
  void dispose() {
    disposals++;
    super.dispose();
  }
}

void _advance(List<AnimNode> nodes, int micros) {
  for (final node in nodes) {
    node.advanceFrame(micros);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('标签透明度变化复用文字布局，仅半透明绘制创建合成图层', () {
    const style = LabelStyle(textStyle: TextStyle(color: Color(0x80000000), fontSize: 12));
    final label = AxisLabelShape(_label(0, 0), labelStyle: style);
    final first = _draw(label);
    final paragraph = first.paragraphs.single;
    expect(first.counter!.saveLayerCount, 0);
    for (final alpha in [0.25, 0.5, 1.0]) {
      label.setOpacity(alpha);
      final frame = _draw(label);
      expect(frame.paragraphs.single, same(paragraph));
      expect(label.labelStyle, same(style));
      expect(frame.counter!.saveLayerCount, alpha < 1 ? 1 : 0);
    }
    label.setOpacity(0);
    final hidden = _draw(label);
    expect(hidden.paragraphs, isEmpty);
    expect(hidden.counter!.saveLayerCount, 0);
    label.dispose();
  });

  test('标签淡出保留原有文字和装饰透明度，恢复后像素一致', () async {
    final label = AxisLabelShape(
      _label(0, 0),
      alignPoint: const Offset(32, 32),
      labelStyle: const LabelStyle(
        textStyle: TextStyle(color: Color(0x80000000), fontSize: 12),
        decoration: BoxDecoration(color: Color(0x80FF0000)),
      ),
    );
    final original = await _maxAlpha(label);
    expect(original, greaterThan(0));
    label.setOpacity(0.5);
    expect(await _maxAlpha(label), closeTo(original / 2, 1));
    label.setOpacity(1);
    expect(await _maxAlpha(label), original);
    label.dispose();
  });

  test('平移和对齐变化复用标签与刻度，并保留碰撞测量使用的文字缓存', () {
    final harness = _Harness([_label(0, 0.2)]);
    addTearDown(harness.dispose);
    const spec = AxisSpec(isX: true, label: AxisLabel(hideOverLap: true));
    harness.update(spec: spec);
    final label = harness.buffer.labelBuffers.single;
    final tick = harness.buffer.tickBuffers.single;
    final paragraph = _draw(label).paragraphs.single;
    harness.shift = const Offset(20, 10);
    harness.align = Alignment.topLeft;
    harness.update(spec: spec);
    expect(harness.buffer.labelBuffers.single, same(label));
    expect(harness.buffer.tickBuffers.single, same(tick));
    expect(label.boundary.topLeft, const Offset(60, 50));
    expect(tick.start, const Offset(60, 10));
    expect(_draw(label).paragraphs.single, same(paragraph));
  });

  test('标签位置数据变化更新元数据，排版参数变化重建对象', () {
    final harness = _Harness([_label(0, 0.2)]);
    addTearDown(harness.dispose);
    harness.update();
    final label = harness.buffer.labelBuffers.single;
    final paragraph = _draw(label).paragraphs.single;
    final target = _label(0, 0.6);
    harness.labels = [target];
    harness.update();
    expect(harness.buffer.labelBuffers.single, same(label));
    expect(label.label, same(target));
    expect(label.offset.dx, 120);
    expect(_draw(label).paragraphs.single, same(paragraph));
    harness.style = const LabelStyle(textStyle: TextStyle(fontSize: 20));
    harness.update();
    final replacement = harness.buffer.labelBuffers.single;
    expect(replacement, isNot(same(label)));
    expect(_draw(replacement).paragraphs.single, isNot(same(paragraph)));
  });

  test('碰撞筛选使用复用标签的目标位置，离场标签保持旧位置', () {
    final harness = _Harness([_label(0, 0.2), _label(1, 0.8)], usePlacement: true);
    addTearDown(harness.dispose);
    harness.update();
    final first = harness.buffer.labelBuffers.first;
    final departing = harness.buffer.labelBuffers.last;
    final paragraph = _draw(first).paragraphs.single;
    harness.labels = [_label(0, 0.4), _label(1, 0.4)];
    final nodes = harness.update(animate: true);
    expect(departing.offset.dx, 160);
    _advance(nodes, 0);
    _advance(nodes, 100000);
    expect(harness.buffer.labelBuffers, [first]);
    expect(first.offset.dx, 80);
    expect(_draw(first).paragraphs.single, same(paragraph));
  });

  test('复用对象的动画保留起点且按进度更新，下一轮更新清理上一轮动画', () {
    final harness = _Harness([_label(0, 0.2)]);
    addTearDown(harness.dispose);
    harness.update();
    final label = harness.buffer.labelBuffers.single;
    final tick = harness.buffer.tickBuffers.single;
    harness.shift = const Offset(40, 0);
    final nodes = harness.update(animate: true);
    expect(nodes, hasLength(2));
    expect(harness.buffer.labelBuffers.single, same(label));
    expect(harness.buffer.tickBuffers.single, same(tick));
    expect(label.offset.dx, 40);
    expect(tick.start.dx, 40);
    _advance(nodes, 0);
    _advance(nodes, 50000);
    expect(label.offset.dx, 60);
    expect(tick.start.dx, 60);
    harness.shift = const Offset(80, 0);
    final nextNodes = harness.update(animate: true);
    expect(label.offset.dx, 60);
    _advance(nextNodes, 0);
    _advance(nextNodes, 100000);
    expect(label.offset.dx, 120);
    expect(tick.start.dx, 120);
    expect(harness.buffer.labelBuffers.single, same(label));
  });

  test('相邻标签边界接触仍然显示，真正重叠的标签被释放', () {
    final harness = _Harness([_label(0, 0), _label(1, 0.5), _label(2, 1)]);
    addTearDown(harness.dispose);
    final built = <_FixedLabel>[];
    harness.buildLabel = (info) {
      final left = [0.0, 10.0, 19.0][info.scaleData.index];
      final label = _FixedLabel(info, Rect.fromLTWH(left, 0, 10, 10));
      built.add(label);
      return label;
    };
    harness.update(spec: const AxisSpec(isX: true, label: AxisLabel(hideOverLap: true)));
    expect(harness.buffer.labelBuffers.map((s) => s.label.value), [0, 1]);
    expect(built[2].disposals, 1);
    harness.labels = [];
    harness.update();
    expect(built.map((s) => s.disposals), [1, 1, 1]);
  });

  for (final axisDim in AxisDim.values) {
    test('${axisDim.name} 轴按绘制方向选择更多不重叠的短标签并保留绘制顺序', () {
      final harness = _Harness(
        [_label(0, 0), _label(3, 0.6), _label(1, 0.2), _label(2, 0.4), _label(4, 0.8)],
        axisDim: axisDim,
        coordTransposed: axisDim == AxisDim.y,
      );
      addTearDown(harness.dispose);
      harness.buildLabel = (info) {
        final index = info.scaleData.index;
        final start = index == 0 ? 0.0 : (index - 1) * 10.0;
        final length = index == 0 ? 40.0 : 10.0;
        return _FixedLabel(
          info,
          axisDim.isX ? Rect.fromLTWH(start, 0, length, 10) : Rect.fromLTWH(0, start, 10, length),
        );
      };

      harness.update();
      expect(harness.buffer.labelBuffers.map((s) => s.label.value), [3, 1, 2, 4]);
      expect(harness.buffer.tickBuffers.map((s) => s.tickInfo.value), [0, 3, 1, 2, 4]);

      harness.update(spec: const AxisSpec(isX: true, label: AxisLabel(hideOverLap: false)));
      expect(harness.buffer.labelBuffers.map((s) => s.label.value), [1, 2, 3, 4]);
      expect(harness.buffer.tickBuffers.map((s) => s.tickInfo.value), [3, 1, 2, 4]);
    });
  }

  test('自动避让提高端点权重并同步刻度，设置独立刻度间隔后恢复各自筛选', () {
    final harness = _Harness([_label(3, 1), _label(0, 0), _label(1, 0.3), _label(2, 0.6)]);
    addTearDown(harness.dispose);
    harness.buildLabel = (info) {
      final index = info.scaleData.index;
      return _FixedLabel(info, Rect.fromLTWH([0.0, 8.0, 14.0, 17.0][index], 0, 10, 10));
    };

    harness.update(spec: const AxisSpec(isX: true, label: AxisLabel(hideOverLap: false)));
    expect(harness.buffer.labelBuffers.map((s) => s.label.value), [0, 3]);
    expect(harness.buffer.tickBuffers.map((s) => s.tickInfo.value), [3, 0]);

    harness.update(
      spec: const AxisSpec(
        isX: true,
        label: AxisLabel(hideOverLap: false),
        tick: AxisTick(tick: MainTick(interval: 1)),
      ),
    );
    expect(harness.buffer.labelBuffers.map((s) => s.label.value), [3, 0, 1, 2]);
    expect(harness.buffer.tickBuffers.map((s) => s.tickInfo.value), [0, 2]);
  });

  test('显式显示的末端标签优先于多个与其冲突的普通标签', () {
    final harness = _Harness([_label(0, 0), _label(1, 0.3), _label(2, 0.6), _label(3, 1)]);
    addTearDown(harness.dispose);
    harness.buildLabel = (info) {
      final index = info.scaleData.index;
      return _FixedLabel(info, index == 3 ? const Rect.fromLTWH(0, 0, 30, 10) : Rect.fromLTWH(index * 10.0, 0, 10, 10));
    };

    harness.update(spec: const AxisSpec(isX: true, label: AxisLabel(showMaxLabel: true)));
    expect(harness.buffer.labelBuffers.map((s) => s.label.value), [3]);
  });

  test('错行标签按二维边界避让，旋转后的空标签不参与碰撞', () {
    final harness = _Harness([_label(0, 0), _label(1, 0.3), _label(2, 0.6), _label(3, 1)]);
    addTearDown(harness.dispose);
    harness.buildLabel = (info) {
      final index = info.scaleData.index;
      final bounds = [
        const Rect.fromLTWH(0, 0, 10, 10),
        const Rect.fromLTWH(0, 10, 10, 10),
        const Rect.fromLTWH(1, 1, 3, 3),
        const Rect.fromLTWH(5, 1, 0, 6),
      ][index];
      final style = index == 3 ? const LabelStyle(rotate: Angle.degrees(45)) : const LabelStyle();
      return _FixedLabel(info, bounds, labelStyle: style);
    };

    harness.update();
    expect(harness.buffer.labelBuffers.map((s) => s.label.value), [0, 1, 3]);
  });

  test('目标位置重叠时保留旧标签的离场位置和元数据', () {
    final harness = _Harness([_label(0, 0.2), _label(1, 0.8)]);
    addTearDown(harness.dispose);
    const spec = AxisSpec(isX: true, animation: _animation, label: AxisLabel(hideOverLap: true));
    harness.update(spec: spec);
    final leaving = harness.buffer.labelBuffers.last;
    harness.labels = [_label(0, 0.2), _label(1, 0.21)];
    final nodes = harness.update(spec: spec, animate: true);
    expect(harness.buffer.labelBuffers, contains(same(leaving)));
    expect(leaving.offset.dx, 160);
    expect(leaving.label.scaleData.pos.value, 0.8);
    _advance(nodes, 0);
    _advance(nodes, 50000);
    expect(leaving.alpha, 0.5);
    expect(leaving.offset.dx, 160);
    _advance(nodes, 100000);
    expect(harness.buffer.labelBuffers, hasLength(1));
    expect(harness.buffer.labelBuffers, isNot(contains(same(leaving))));
  });

  test('动画开始前释放已被替代的对象，离场标签在动画结束时只释放一次', () {
    final harness = _Harness([_label(0, 0), _label(1, 0.5)]);
    addTearDown(harness.dispose);
    harness.buildLabel = (info) {
      final position = Offset(info.scaleData.pos.value * 200, 40) + harness.shift;
      return _FixedLabel(info, Rect.fromLTWH(position.dx, position.dy, 10, 10))..update(position: position);
    };
    harness.update();
    final replaced = harness.buffer.labelBuffers.first as _FixedLabel;
    final leaving = harness.buffer.labelBuffers.last as _FixedLabel;
    harness.labels = [_label(0, 0), _label(2, 1)];
    harness.shift = const Offset(20, 0);
    final nodes = harness.update(animate: true);
    expect(replaced.disposals, 1);
    expect(leaving.disposals, 0);
    _advance(nodes, 0);
    _advance(nodes, 100000);
    expect(replaced.disposals, 1);
    expect(leaving.disposals, 1);
    expect(harness.buffer.labelBuffers.map((s) => s.label.value), [0, 2]);
  });

  test('旋转后的包围盒参与避让，自定义标签保持自己的构建和释放逻辑', () {
    final harness = _Harness([_label(0, 0), _label(1, 1)]);
    addTearDown(harness.dispose);
    for (final (degrees, expected) in [(0.0, 1), (45.0, 1), (90.0, 2)]) {
      final built = <_FixedLabel>[];
      harness.buildLabel = (info) {
        final label = _FixedLabel(
          info,
          Rect.fromCenter(center: Offset(info.scaleData.index * 15, 0), width: 20, height: 4),
          labelStyle: LabelStyle(rotate: Angle.degrees(degrees)),
        );
        built.add(label);
        return label;
      };
      const spec = AxisSpec(isX: true, label: AxisLabel(hideOverLap: true));
      harness.update(spec: spec);
      expect(harness.buffer.labelBuffers, hasLength(expected));
      final previous = harness.buffer.labelBuffers.first;
      harness.update(spec: spec);
      expect(harness.buffer.labelBuffers.first, isNot(same(previous)));
      expect((previous as _FixedLabel).disposals, 1);
    }
  });

  test('首尾过滤基于位置且保留输入顺序，指定显示首尾时仍跳过间隔过滤', () {
    final harness = _Harness([_label(0, 0.5), _label(1, 1), _label(2, 0.7), _label(3, 0)]);
    addTearDown(harness.dispose);
    harness.update(
      spec: const AxisSpec(isX: true, label: AxisLabel(interval: 1, showMinLabel: false, showMaxLabel: true)),
    );
    expect(harness.buffer.labelBuffers.map((s) => s.label.value), [0, 1, 2]);
  });

  test('次刻度插值复用绘制列表且快照不会随后续帧变化', () {
    final info = _label(0, 0);
    final tick = AxisTickShape(
      AxisTickInfo(tick: info.scaleData, value: info.value, label: info.label),
      Offset.zero,
      const Offset(0, 5),
      value: info.scaleData,
    );
    addTearDown(tick.dispose);
    const a = Pair(Offset.zero, Offset(0, 5));
    const b = Pair(Offset(10, 0), Offset(10, 5));
    const c = Pair(Offset(40, 0), Offset(40, 5));
    const begin = AxisTickFrame(start: Offset.zero, end: Offset(0, 5), micro: [a, b], alpha: 1);
    const end = AxisTickFrame(start: Offset.zero, end: Offset(0, 5), micro: [c], alpha: 1);
    AxisTickFrame.lerp(tick, begin, end, 0.25);
    final buffer = tick.microTick;
    final snapshot = tick.pickSnap();
    expect(snapshot.micro!.first.first.dx, 10);
    AxisTickFrame.lerp(tick, begin, end, 0.75);
    expect(tick.microTick, same(buffer));
    expect(tick.microTick!.first.first.dx, 30);
    expect(tick.microTick!.last.first.dx, 32.5);
    expect(snapshot.micro!.first.first.dx, 10);
    AxisTickFrame.lerp(tick, snapshot, end, 0.5);
    expect(tick.microTick!.first.first.dx, 25);
    AxisTickFrame.lerp(tick, begin, end, 1);
    expect(tick.microTick, [c, c]);
    AxisTickFrame.lerp(tick, begin.copyWith(micro: () => null), end, 0.5);
    expect(tick.microTick, [c]);
  });

  test('刻度和标签的多个动画分组合并重绘通知，释放后丢弃待执行通知', () async {
    final harness = _Harness([_label(0, 0), _label(1, 0.5)]);
    addTearDown(harness.dispose);
    harness.update();
    harness.labels = [_label(1, 0.5), _label(2, 1)];
    harness.shift = const Offset(20, 0);
    final nodes = harness.update(animate: true);
    expect(nodes, hasLength(6));
    _advance(nodes, 0);
    _advance(nodes, 25000);
    expect(harness.repaints, 0);
    await Future<void>.value();
    expect(harness.repaints, 1);
    _advance(nodes, 50000);
    await Future<void>.value();
    expect(harness.repaints, 2);
    _advance(nodes, 75000);
    harness.dispose();
    await Future<void>.value();
    expect(harness.repaints, 2);
    expect(harness.buffer.labelBuffers, isEmpty);
    expect(harness.buffer.tickBuffers, isEmpty);
  });
}
