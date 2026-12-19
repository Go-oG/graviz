import 'dart:math' as math;

import 'package:graviz/graviz.dart' as g;
import 'package:graviz_constraint/graviz_constraint.dart' as c;
import 'package:graviz_graph/graviz_graph.dart';
import 'package:material_ui/material_ui.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

// 在 examples 目录运行 flutter run -t lib/src/examples/views/space/constraint_layout.dart
void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'NotoSansSC'),
    home: const Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(child: _ConstraintLab()),
    ),
  ),
);

final constraintLayoutExample = ExampleItem.of(
  '约束布局与关键帧',
  'assets/previews/views/space/constraint_layout.png',
  sourceCode: exampleSources['views/space/constraint_layout.dart']!,
  builder: (_) => const _ConstraintLab(),
);

const _ink = Color(0xff172c49);
const _muted = Color(0xff526982);
const _blue = Color(0xff315dd9);
const _line = Color(0xffdce5f1);
const _paper = Color(0xfff6f9fe);
const _board = Size(520, 440);
const _parent = c.constraintParent;
const _hub = '项目';
const _teams = ['策划', '设计', '开发', '测试', '发布', '运营'];
// 从十二点顺时针排列，转入上下两条水平链时，节点保持原有的左右顺序。
const _orbit = ['设计', '开发', '运营', '发布', '测试', '策划'];

class _Team extends c.ConstraintData {
  @override
  final String id;
  final IconData icon;
  final Color color;
  const _Team(this.id, this.icon, this.color);

  @override
  void configure(c.ConstraintNode node) {} // 每个场景独立决定尺寸和锚点。
}

const _items = [
  _Team(_hub, Icons.hub_rounded, Color(0xff203557)),
  _Team('策划', Icons.lightbulb_outline_rounded, Color(0xff4265d7)),
  _Team('设计', Icons.palette_outlined, Color(0xff8254c5)),
  _Team('开发', Icons.code_rounded, Color(0xffb74577)),
  _Team('测试', Icons.fact_check_outlined, Color(0xffc35b27)),
  _Team('发布', Icons.rocket_launch_outlined, Color(0xff087e78)),
  _Team('运营', Icons.insights_rounded, Color(0xff147bad)),
];

enum _Mode {
  orbit('环形', Icons.radar_rounded, '拖动外围节点，调整半径和起始角'),
  flow('流式', Icons.grid_view_rounded, 'Flow 按可用空间换行，也可按行列对齐'),
  chains('链式', Icons.link_rounded, '上排演示链样式，下排按权重分配宽度'),
  split('分栏', Icons.vertical_split_outlined, '蓝线是辅助线，橙线跟随两侧最低边界'),
  steps('阶梯', Icons.stairs_outlined, '相邻锚点依次连接，移除中间节点可观察替代边距'),
  focus('聚焦', Icons.filter_center_focus_rounded, '占位符接管项目节点，两个分组独立控制可见性');

  const _Mode(this.title, this.icon, this.hint);
  final String title, hint;
  final IconData icon;
}

class _Settings {
  double radius = 162, angle = 0;
  double gap = 16, bias = .5, weight = 2, guide = .5, ratio = 1.6;
  double indent = 50, goneGap = 24, slot = .48;
  int count = 3;
  bool vertical = false, aligned = true, skip = false;
  bool graph = true, rtl = false, guides = true, labels = true;
  bool keys = true, viaFlow = false, trails = false;
  double duration = 1000;
  Curve curve = Curves.easeInOut;
  c.ChainStyle style = c.ChainStyle.spreadInside;
  final groups = [c.Visibility.visible, c.Visibility.gone];
  TextDirection get direction => rtl ? TextDirection.rtl : TextDirection.ltr;

  // 所有场景共用相同的节点 ID。辅助对象只属于各自的约束集。
  c.ConstraintSet layout(_Mode mode) => switch (mode) {
    _Mode.orbit => c.ConstraintSet({
      _hub: (n) => n.size(106, 86).center(),
      for (final (i, id) in _orbit.indexed)
        id: (n) => n.size(90, 70).circularTo(_hub, radius: radius, angle: angle + i * 60),
    }),
    _Mode.flow => _flow(),
    _Mode.chains => _chains(),
    _Mode.split => _split(),
    _Mode.steps => _steps(),
    _Mode.focus => _focus(),
  };

  c.ConstraintSet _flow() => c.ConstraintSet(
    {
      _hub: (n) =>
          n.widthPercent(.4).height(62).centerHorizontally().topToTopOf(_parent, margin: 18),
      for (final (i, id) in _teams.indexed)
        id: (n) => n.size(92 + 14.0 * (i % 3), i.isEven ? 78 : 62),
    },
    helpers: [
      c.ConstraintHelper(
        'flow',
        c.FlowConstraint(
          nodes: _teams,
          axis: vertical ? g.AxisDir.vertical : g.AxisDir.horizontal,
          wrapMode: aligned ? c.FlowWrapMode.aligned : c.FlowWrapMode.chain,
          maxElementsWrap: count,
          horizontalGap: gap,
          verticalGap: gap,
          horizontalStyle: c.ChainStyle.packed,
          verticalStyle: c.ChainStyle.packed,
        ),
        configure: (n) => n
            .startToStartOf(_parent, margin: 14)
            .endToEndOf(_parent, margin: 14)
            .matchConstraintWidth()
            .topToBottomOf(_hub, margin: 12)
            .bottomToBottomOf(_parent, margin: 12)
            .matchConstraintHeight(),
      ),
    ],
  );

  c.ConstraintSet _chains() {
    final top = _teams.take(3).toList();
    final bottom = _teams.skip(3).toList();
    c.ConstraintHelper chain(String id, List<String> ids, {bool weighted = false}) =>
        c.ConstraintHelper(
          id,
          c.ChainConstraint(
            nodes: ids,
            axis: g.AxisDir.horizontal,
            startAnchor: _parent,
            startSide: c.Anchor.start,
            endAnchor: _parent,
            endSide: c.Anchor.end,
            style: weighted ? c.ChainStyle.spread : style,
            bias: bias,
            weights: weighted ? [1, weight, 1] : null,
          ),
        );
    return c.ConstraintSet(
      {
        _hub: (n) => n.size(124, 76).center(),
        for (final id in top)
          id: (n) => n
              .size(104, 70)
              .topToTopOf(_parent, margin: 44)
              .startToStartOf(_parent, margin: 10)
              .endToEndOf(_parent, margin: 10),
        for (final id in bottom)
          id: (n) => n
              .matchConstraintWidth()
              .height(70)
              .bottomToBottomOf(_parent, margin: 44)
              .startToStartOf(_parent, margin: 8)
              .endToEndOf(_parent, margin: 8),
      },
      helpers: [chain('top', top), chain('bottom', bottom, weighted: true)],
    );
  }

  c.ConstraintSet _split() => c.ConstraintSet(
    {
      _hub: (n) => n
          .startToStartOf(_parent, margin: 24)
          .endToEndOf(_parent, margin: 24)
          .matchConstraintWidth()
          .height(54)
          .topToTopOf(_parent, margin: 12),
      '策划': (n) => n
          .startToStartOf(_parent, margin: 24)
          .endToStartOf('guide', margin: 8)
          .matchConstraintWidth()
          .matchConstraintHeight()
          .dimensionRatio(ratio)
          .maxHeight(166)
          .topToBottomOf(_hub, margin: 22),
      '设计': (n) => n
          .startToEndOf('guide', margin: 8)
          .endToEndOf(_parent, margin: 24)
          .matchConstraintWidth()
          .height(104)
          .topToBottomOf(_hub, margin: 22),
      '开发': (n) => n
          .widthPercent(.32)
          .height(62)
          .startToStartOf(_parent, margin: 24)
          .topToBottomOf('barrier', margin: 12)
          .baselineOffset(38),
      '测试': (n) => n
          .widthPercent(.5)
          .height(74)
          .endToEndOf(_parent, margin: 24)
          .baselineOffset(44)
          .baselineToBaselineOf('开发'),
      '发布': (n) => n
          .widthPercent(.44)
          .height(58)
          .startToStartOf(_parent, margin: 24)
          .topToBottomOf('测试', margin: 14),
      '运营': (n) => n
          .startToEndOf('发布', margin: 16)
          .endToEndOf(_parent, margin: 24)
          .matchConstraintWidth()
          .height(58)
          .topToTopOf('发布'),
    },
    helpers: [
      c.ConstraintHelper(
        'guide',
        c.GuidelineConstraint(
          axis: g.AxisDir.vertical,
          mode: c.GuidelineMode.percent,
          value: guide,
        ),
      ),
      const c.ConstraintHelper(
        'barrier',
        c.BarrierConstraint(nodes: ['策划', '设计'], direction: c.Anchor.bottom, margin: 10),
      ),
    ],
  );

  c.ConstraintSet _steps() => c.ConstraintSet({
    _hub: (n) =>
        n.size(108, 50).topToTopOf(_parent, margin: 14).startToStartOf(_parent, margin: 20),
    for (final (i, id) in _teams.indexed)
      id: (n) {
        final previous = i == 0 ? _hub : _teams[i - 1];
        n
            .size(108, 50)
            .startToStartOf(previous, margin: indent, goneMargin: goneGap)
            .topToBottomOf(previous, margin: 10, goneMargin: goneGap);
        if (id == '开发' && skip) n.gone();
      },
  });

  c.ConstraintSet _focus() => c.ConstraintSet(
    {
      'slot': (n) => n.widthPercent(slot).height(98).center(),
      for (var i = 0; i < groups.length; i++) 'group$i': (n) => n.visibility(groups[i]),
      for (final (i, id) in _teams.indexed)
        id: (n) {
          n
              .size(108, 76)
              .startToStartOf(_parent)
              .endToEndOf(_parent)
              .horizontalBias(.09 + (i % 3) * .41);
          if (i < 3) {
            n.topToTopOf(_parent, margin: 38);
          } else {
            n.bottomToBottomOf(_parent, margin: 38);
          }
        },
    },
    helpers: [
      const c.ConstraintHelper('slot', c.PlaceholderConstraint(contentId: _hub)),
      for (var i = 0; i < groups.length; i++)
        c.ConstraintHelper('group$i', c.GroupConstraint(nodes: _teams.sublist(i * 3, i * 3 + 3))),
    ],
  );

  List<c.MotionKeyframe> get frames => [
    if (keys)
      const c.MotionKeyframe(
        .34,
        targets: {
          _hub: c.MotionKey(rotation: -8, scaleX: 1.12, scaleY: 1.12),
          '策划': c.MotionKey(position: c.MotionPosition.pathRelative, percentY: -.18),
          '运营': c.MotionKey(translationX: 22, opacity: .55),
        },
      ),
    if (viaFlow) c.MotionKeyframe(.5, constraintSet: _flow()),
    if (keys)
      const c.MotionKeyframe(
        .72,
        targets: {
          _hub: c.MotionKey(rotation: 5, scaleX: .9, scaleY: .9),
          '设计': c.MotionKey(
            position: c.MotionPosition.parentRelative,
            percentX: .57,
            percentY: .20,
          ),
          '测试': c.MotionKey(translationY: -22, opacity: .65),
        },
      ),
  ];
}

// 图形和 Flutter 标签共享一个时钟。仅在切换 Mark 类型或方向时重建图表。
class _Marks extends StatefulWidget {
  final c.MotionController motion;
  final bool graph;
  final TextDirection direction;

  _Marks(this.motion, this.graph, this.direction) : super(key: ValueKey((graph, direction)));

  @override
  State<_Marks> createState() => _MarksState();
}

class _MarksState extends State<_Marks> {
  static const tile = g.RectShapeSpec.radius(g.Corner.all(16));

  g.Mark _graphMark() {
    final graph = g.Graph<_Team, int>(
      vertices: [for (final item in _items) g.Vertex(id: item.id, data: item)],
    );
    for (final id in _teams) {
      graph.addEdge(id: '$_hub-$id', fromVid: _hub, toVid: id);
    }
    return GraphMark<_Team, int>(
      dataProvider: ConstGraphDataProvider(graph),
      layout: c.GraphConstraintLayout<_Team, int>(
        configure: (_, _) {},
        textDirection: widget.direction,
      ).animated(widget.motion),
      defaultShape: tile,
      encoders: [
        g.keyOf((v) => v.id),
        g.styleOf((v) => g.PaintStyle.fill(fillColor: v.data!.color)),
      ],
      edgeStyle: (_) => const g.PaintStyle.stroke(strokeColor: Color(0xff9bb1d3), strokeWidth: 2),
    );
  }

  g.Mark _pointMark() => g.PointMark<_Team>(
    dataProvider: g.ConstDataProvider(_items, idGetter: (item) => item.id),
    layoutTransform: c.ConstraintLayout<_Team>(textDirection: widget.direction)
        .animated(widget.motion),
    defaultShape: tile,
    encoders: [
      g.keyOf((item) => item.id),
      g.styleOf((item) => g.PaintStyle.fill(fillColor: item.color)),
    ],
  );

  late final option = g.ChartOption.custom(
    marks: [widget.graph ? _graphMark() : _pointMark()],
    animation: g.AnimationSpec.none,
    legend: g.Legend.none,
    toolTip: null,
    theme: g.ChartTheme.light.copyWith(background: Colors.transparent),
    interactions: const [],
  );

  @override
  Widget build(BuildContext context) => IgnorePointer(child: g.Chart(option));

  @override
  void dispose() {
    for (final mark in option.marks) {
      mark.layoutTransform?.dispose();
      mark.dataProvider.dispose();
    }
    super.dispose();
  }
}

class _ConstraintLab extends StatefulWidget {
  const _ConstraintLab();

  @override
  State<_ConstraintLab> createState() => _ConstraintLabState();
}

class _ConstraintLabState extends State<_ConstraintLab> with SingleTickerProviderStateMixin {
  final boardKey = GlobalKey();
  var s = _Settings();
  var start = _Mode.orbit, end = _Mode.chains;
  var selected = _items.first;
  int tab = 0;
  bool interrupted = false;

  c.MotionTransition _transition() => c.MotionTransition(
    start: s.layout(start),
    end: s.layout(end),
    duration: Duration(milliseconds: s.duration.round()),
    curve: s.curve,
    keyframes: s.frames,
  );

  late final motion = c.MotionController(vsync: this, transition: _transition());
  // 坐标面板独立采样，只在约束或过渡变化时求解。
  late c.MotionTimeline timeline = _resolve();
  c.MotionTimeline _resolve([c.MotionFrame? from]) => motion.transition.resolve(
    (set) => c.ConstraintLayout<_Team>(
      constraintSet: set,
      textDirection: s.direction,
    ).measure(_items, constraints: BoxConstraints.tight(_board)),
    from: from,
  );

  _Mode get active => motion.progress == 0 && !interrupted ? start : end;

  void _choose(_Mode mode) {
    if (mode == end) {
      motion.forward();
    } else if (mode == start && !interrupted) {
      motion.reverse();
    } else {
      final from = motion.currentSet == null ? timeline.sample(motion.progress) : null;
      start = active;
      end = mode;
      _toEnd(from);
    }
    setState(() {});
  }

  void _toEnd(c.MotionFrame? from) {
    interrupted = from != null;
    motion.transitionTo(
      s.layout(end),
      duration: Duration(milliseconds: s.duration.round()),
      curve: s.curve,
      keyframes: s.frames,
    );
    timeline = _resolve(from);
  }

  void _change(VoidCallback edit, {bool reset = false}) {
    final progress = reset ? 0.0 : motion.progress;
    final resume = !reset && motion.isAnimating;
    final reversing = motion.animation.status == AnimationStatus.reverse;
    setState(() {
      edit();
      if (!reset && interrupted) {
        // 从快照起点更新目标，保留中断时的节点位置和变换。
        motion.progress = 0;
        _toEnd(timeline.sample(0));
      } else {
        interrupted = false;
        motion.play(_transition());
        timeline = _resolve();
      }
      motion.progress = progress;
      if (resume) {
        if (reversing) {
          motion.reverse();
        } else {
          motion.forward();
        }
      }
    });
  }

  void _reset() => _change(() {
    s = _Settings();
    start = _Mode.orbit;
    end = _Mode.chains;
    selected = _items.first;
    tab = 0;
  }, reset: true);

  void _drag(_Team item, DragUpdateDetails details) {
    if (motion.currentSet == null || active != _Mode.orbit) return;
    final box = boardKey.currentContext!.findRenderObject()! as RenderBox;
    final offset = box.globalToLocal(details.globalPosition) - _board.center(Offset.zero);
    _change(() {
      selected = item;
      s.radius = offset.distance.clamp(124, 174);
      s.angle =
          (math.atan2(offset.dx, -offset.dy) * 180 / math.pi - _orbit.indexOf(item.id) * 60) % 360;
    });
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final wide = bounds.maxWidth >= 710 || (bounds.maxWidth >= 510 && bounds.maxHeight < 440);
      final minHeight = wide ? 210.0 : 380.0;
      if (bounds.maxHeight < minHeight) {
        return SingleChildScrollView(
          child: SizedBox(height: minHeight, child: _content(bounds.maxWidth, minHeight, wide)),
        );
      }
      return _content(bounds.maxWidth, bounds.maxHeight, wide);
    },
  );

  Widget _content(double width, double height, bool wide) {
    final padding = wide ? 14.0 : 6.0;
    return Material(
      color: Colors.white,
      child: SliderTheme(
        data: SliderTheme.of(context).copyWith(
          activeTrackColor: _blue,
          inactiveTrackColor: _line,
          thumbColor: _blue,
          trackHeight: 4,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
        ),
        child: Padding(
          padding: EdgeInsets.all(padding),
          child: Flex(
            direction: wide ? Axis.horizontal : Axis.vertical,
            spacing: padding,
            children: [
              Expanded(child: _canvas()),
              SizedBox(
                width: wide ? math.min(width * .44, 306) : null,
                height: wide ? null : height * .42,
                child: _controls(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _canvas() => Container(
    decoration: BoxDecoration(
      color: _paper,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _line),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(
                s.graph ? Icons.hub_outlined : Icons.scatter_plot_outlined,
                color: _blue,
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(s.graph ? '项目协作图' : '项目节点', style: _title)),
              ListenableBuilder(
                listenable: motion,
                builder: (_, _) =>
                    Text('${interrupted ? "当前帧" : start.title}  →  ${end.title}', style: _caption),
              ),
            ],
          ),
        ),
        Expanded(
          child: FittedBox(
            child: SizedBox.fromSize(
              key: boardKey,
              size: _board,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (s.guides)
                    ListenableBuilder(
                      listenable: motion,
                      builder: (_, _) => motion.currentSet == null
                          ? const SizedBox.shrink()
                          : CustomPaint(
                              painter: _Guides(active, s, timeline.sample(motion.progress)),
                            ),
                    ),
                  if (s.trails)
                    RepaintBoundary(child: CustomPaint(painter: _Trails(timeline, selected))),
                  _Marks(motion, s.graph, s.direction),
                  c.MotionLayout.controlled(
                    controller: motion,
                    textDirection: s.direction,
                    parentWidthMode: c.SizeMode.fixed,
                    parentHeightMode: c.SizeMode.fixed,
                    children: [
                      for (final item in _items)
                        c.ConstraintChild(id: item.id, child: _label(item)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        ListenableBuilder(listenable: motion, builder: (_, _) => _transport()),
      ],
    ),
  );

  Widget _label(_Team item) => GestureDetector(
    key: ValueKey('节点-${item.id}'),
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => selected = item),
    onPanUpdate: item.id == _hub ? null : (details) => _drag(item, details),
    child: Container(
      margin: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: selected == item ? Border.all(color: Colors.white70, width: 1.6) : null,
      ),
      padding: const EdgeInsets.all(4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(item.icon, color: Colors.white, size: item.id == _hub ? 30 : 24),
            if (s.labels)
              Text(
                item.id,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _transport() {
    final frame = timeline.sample(motion.progress)[selected.id];
    final rect = frame.rect;
    final playing = motion.isAnimating;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(selected.icon, color: selected.color, size: 18),
                const SizedBox(width: 6),
                Text(selected.id, style: _title),
                const SizedBox(width: 12),
                Text(
                  'X  ${rect.left.round()}     Y  ${rect.top.round()}      ${rect.width.round()} × ${rect.height.round()}',
                  style: _caption,
                ),
                if (!frame.isVisible) Text('    ${frame.visibility.name}', style: _caption),
              ],
            ),
          ),
        ),
        const Divider(height: 1, color: _line),
        ColoredBox(
          color: Colors.white,
          child: Row(
            children: [
              IconButton(
                tooltip: '起点',
                onPressed: () => motion.progress = 0,
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: _blue),
                tooltip: playing ? '暂停' : '播放',
                onPressed: () => setState(() {
                  if (motion.isAnimating) {
                    motion.stop();
                  } else {
                    if (motion.progress == 1) motion.progress = 0;
                    motion.forward();
                  }
                }),
                icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
              ),
              Expanded(
                child: Slider(
                  key: const ValueKey('动画进度'),
                  value: motion.progress,
                  onChanged: (value) => motion.progress = value,
                ),
              ),
              Text('${(motion.progress * 100).round()}%', style: _caption),
              IconButton(
                tooltip: '终点',
                onPressed: () => motion.progress = 1,
                icon: const Icon(Icons.skip_next_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _controls() => Container(
    decoration: BoxDecoration(
      border: Border.all(color: _line),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, right: 4),
          child: Row(
            spacing: 4,
            children: [
              for (final (index, label) in ['布局', '动画', '显示'].indexed)
                Expanded(
                  child: _button(label, () => setState(() => tab = index), active: tab == index),
                ),
              IconButton(
                tooltip: '重置',
                icon: const Icon(Icons.refresh_rounded, color: _muted),
                onPressed: _reset,
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: _line),
        Expanded(
          child: SingleChildScrollView(
            key: ValueKey(tab),
            padding: const EdgeInsets.all(16),
            child: tab == 0
                ? ListenableBuilder(listenable: motion, builder: (_, _) => _layouts())
                : tab == 1
                ? _animation()
                : _display(),
          ),
        ),
      ],
    ),
  );

  Widget _layouts() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final row in [0, 3])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            spacing: 8,
            children: [
              for (final mode in _Mode.values.skip(row).take(3))
                Expanded(
                  child: _button(
                    mode.title,
                    () => _choose(mode),
                    active: active == mode,
                    icon: mode.icon,
                  ),
                ),
            ],
          ),
        ),
      const SizedBox(height: 12),
      Text('${active.title}约束', style: _title),
      const SizedBox(height: 6),
      Text(active.hint, style: _caption),
      const SizedBox(height: 18),
      ...switch (active) {
        _Mode.orbit => [
          _slider('半径', s.radius, 124, 174, (v) => s.radius = v, unit: ' px'),
          _slider('起始角', s.angle, 0, 360, (v) => s.angle = v, unit: '°'),
          _row([
            for (final angle in [0, 30, 60, 90])
              _button(
                '$angle°',
                () => _change(() => s.angle = angle.toDouble()),
                active: s.angle == angle,
              ),
          ]),
        ],
        _Mode.flow => [
          _slider(
            s.vertical ? '每列最多' : '每行最多',
            s.count.toDouble(),
            2,
            4,
            (v) => s.count = v.round(),
            divisions: 2,
          ),
          _slider('节点间距', s.gap, 4, 24, (v) => s.gap = v, unit: ' px'),
          _toggle('纵向排列', s.vertical, (v) => s.vertical = v),
          _toggle('行列对齐', s.aligned, (v) => s.aligned = v),
        ],
        _Mode.chains => [
          _row([
            for (final (i, style) in c.ChainStyle.values.indexed)
              _button(
                ['均分', '两端', '紧凑'][i],
                () => _change(() => s.style = style),
                active: s.style == style,
              ),
          ]),
          const SizedBox(height: 16),
          if (s.style == c.ChainStyle.packed)
            _slider('上排偏移', s.bias, 0, 1, (v) => s.bias = v, digits: 2),
          _slider('发布节点权重', s.weight, .5, 4, (v) => s.weight = v, digits: 1),
        ],
        _Mode.split => [
          _slider('辅助线位置', s.guide * 100, 30, 70, (v) => s.guide = v / 100, unit: '%'),
          _slider('策划宽高比', s.ratio, 1, 3, (v) => s.ratio = v, digits: 2),
          const Text('开发跟随屏障，测试与开发基线对齐。下排演示百分比宽度和剩余空间填充。', style: _caption),
        ],
        _Mode.steps => [
          _slider('水平缩进', s.indent, 12, 62, (v) => s.indent = v, unit: ' px'),
          _toggle('移除开发节点', s.skip, (v) => s.skip = v),
          if (s.skip) _slider('替代边距', s.goneGap, 0, 48, (v) => s.goneGap = v, unit: ' px'),
        ],
        _Mode.focus => [
          _slider('占位符宽度', s.slot * 100, 24, 86, (v) => s.slot = v / 100, unit: '%'),
          for (final (index, label) in ['上排', '下排'].indexed) ...[
            Text(label, style: _title),
            const SizedBox(height: 6),
            _row([
              for (final (i, visibility) in c.Visibility.values.indexed)
                _button(
                  ['可见', '隐藏', '移除'][i],
                  () => _change(() => s.groups[index] = visibility),
                  active: s.groups[index] == visibility,
                ),
            ]),
            const SizedBox(height: 10),
          ],
          const Text('先选中节点再隐藏，观察保留尺寸与移除的区别。', style: _caption),
        ],
      },
      const Divider(height: 32, color: _line),
      Row(
        children: [
          const Icon(Icons.touch_app_outlined, size: 17, color: _muted),
          const SizedBox(width: 6),
          const Expanded(child: Text('点节点查坐标，切换布局看过渡', style: _caption)),
        ],
      ),
    ],
  );

  Widget _animation() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _slider('过渡时长', s.duration, 300, 3000, (v) => s.duration = v, unit: ' ms', divisions: 27),
      const Text('分段缓动', style: _title),
      const SizedBox(height: 8),
      _row([
        for (final (label, curve) in [
          ('线性', Curves.linear),
          ('缓入出', Curves.easeInOut),
          ('减速', Curves.decelerate),
        ])
          _button(label, () => _change(() => s.curve = curve), active: s.curve == curve),
      ]),
      const Divider(height: 32, color: _line),
      _toggle('运动轨迹', s.trails, (v) => s.trails = v, visual: true),
      _toggle('节点关键帧', s.keys, (v) => s.keys = v),
      _toggle('中途经过流式布局', s.viaFlow, (v) => s.viaFlow = v),
      if (s.keys || s.viaFlow)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text('跳转到关键帧', style: _title),
        ),
      for (final (p, title) in [
        if (s.keys) (.34, '34%   路径偏移 · 放大 · 旋转'),
        if (s.viaFlow) (.5, '50%   完整流式约束集'),
        if (s.keys) (.72, '72%   相对定位 · 缩小 · 淡化'),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: _button(title, () => motion.progress = p),
        ),
      _row([
        _button(
          '反向播放',
          () => setState(() {
            if (motion.progress == 0) motion.progress = 1;
            motion.reverse();
          }),
        ),
        _button(
          '重新播放',
          () => setState(() {
            motion.progress = 0;
            motion.forward();
          }),
        ),
      ]),
      const SizedBox(height: 12),
      const Text('拖动时间轴可逐帧查看。播放中切换到第三种布局，会从当前帧接续。', style: _caption),
    ],
  );

  Widget _display() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('Graviz 渲染方式', style: _title),
      const SizedBox(height: 10),
      _row([
        for (final graph in [true, false])
          _button(
            graph ? '关系图' : '普通 Mark',
            () => setState(() => s.graph = graph),
            active: s.graph == graph,
          ),
      ]),
      const SizedBox(height: 12),
      Text(
        s.graph ? 'GraphConstraintLayout 同步更新顶点和连线。' : 'ConstraintLayout 单独排列 PointMark。',
        style: _caption,
      ),
      const Divider(height: 32, color: _line),
      _toggle('从右向左布局（RTL）', s.rtl, (v) => s.rtl = v),
      _toggle('辅助线', s.guides, (v) => s.guides = v, visual: true),
      _toggle('节点名称', s.labels, (v) => s.labels = v, visual: true),
      const SizedBox(height: 12),
      const Text('点击节点查看左上角坐标和尺寸。图表和 Flutter 标签共享 520 × 440 的逻辑画布，随窗口等比缩放。', style: _caption),
    ],
  );

  Widget _row(List<Widget> children) =>
      Row(spacing: 6, children: [for (final child in children) Expanded(child: child)]);

  Widget _button(String label, VoidCallback onTap, {bool active = false, IconData? icon}) {
    final color = active ? Colors.white : _ink;
    return Material(
      borderRadius: BorderRadius.circular(10),
      color: active ? _blue : _paper,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: SizedBox(
          height: icon == null ? 36 : 68,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 23, color: active ? color : _muted),
                  const SizedBox(height: 4),
                ],
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _slider(
    String title,
    double value,
    double min,
    double max,
    ValueChanged<double> edit, {
    String unit = '',
    int digits = 0,
    int? divisions,
  }) => Column(
    children: [
      Row(
        children: [
          Expanded(child: Text(title, style: _title)),
          Text('${value.toStringAsFixed(digits)}$unit', style: _title.copyWith(color: _blue)),
        ],
      ),
      Slider(
        key: ValueKey(title),
        value: value.clamp(min, max),
        min: min,
        max: max,
        divisions: divisions,
        onChanged: (v) => _change(() => edit(v)),
      ),
    ],
  );

  Widget _toggle(String title, bool value, ValueChanged<bool> edit, {bool visual = false}) => Row(
    children: [
      Expanded(child: Text(title, style: _title)),
      Switch(
        key: ValueKey(title),
        value: value,
        activeThumbColor: _blue,
        onChanged: (v) {
          if (visual) {
            setState(() => edit(v));
          } else {
            _change(() => edit(v));
          }
        },
      ),
    ],
  );
}

const _title = TextStyle(color: _ink, fontWeight: FontWeight.w600, fontSize: 14);
const _caption = TextStyle(color: _muted, fontSize: 13, height: 1.5);

class _Guides extends CustomPainter {
  final _Mode mode;
  final _Settings settings;
  final c.MotionFrame frame;

  _Guides(this.mode, this.settings, this.frame);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xffc9d7eb);
    void horizontal(double y) => canvas.drawLine(Offset(0, y), Offset(size.width, y), pen);
    void vertical(double x) => canvas.drawLine(Offset(x, 0), Offset(x, size.height), pen);
    switch (mode) {
      case _Mode.orbit:
        canvas.drawCircle(center, settings.radius, pen..strokeWidth = 2);
        pen.strokeWidth = 1;
        for (var i = 0; i < 90; i++) {
          final angle = i * math.pi / 45;
          final dir = Offset(math.cos(angle), math.sin(angle));
          canvas.drawLine(
            center + dir * (settings.radius - 14),
            center + dir * (settings.radius - 10),
            pen,
          );
        }
      case _Mode.split:
        pen.color = _blue;
        vertical((settings.rtl ? 1 - settings.guide : settings.guide) * size.width);
        pen.color = const Color(0xffe58532);
        horizontal(math.max(frame['策划'].rect.bottom, frame['设计'].rect.bottom) + 10);
      case _Mode.chains || _Mode.focus:
        if (frame['策划'].isVisible) horizontal(frame['策划'].rect.center.dy);
        if (frame['测试'].isVisible) horizontal(frame['测试'].rect.center.dy);
      case _Mode.flow || _Mode.steps:
        for (final id in _teams) {
          if (!frame[id].isVisible) continue;
          final rect = frame[id].rect;
          canvas.drawRect(rect.inflate(3), pen);
        }
    }
  }

  @override
  bool shouldRepaint(_Guides oldDelegate) => true;
}

// 对同一条时间轴等间隔采样。路径只随约束和选中项变化，不需要逐帧重绘。
class _Trails extends CustomPainter {
  final c.MotionTimeline timeline;
  final _Team selected;

  _Trails(this.timeline, this.selected);

  @override
  void paint(Canvas canvas, Size size) {
    final frames = [for (var i = 0; i <= 40; i++) timeline.sample(i / 40)];
    for (final item in _items) {
      final points = [
        for (final frame in frames)
          if (frame[item.id].isVisible) frame[item.id].rect.center,
      ];
      if (points.isEmpty) continue;
      final pen = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected == item ? 3 : 1.5
        ..color = item.color.withValues(alpha: selected == item ? .82 : .45);
      canvas.drawPath(Path()..addPolygon(points, false), pen);
      pen.style = PaintingStyle.fill;
      for (final point in [points.first, points.last]) {
        canvas.drawCircle(point, 4, pen);
      }
    }
  }

  @override
  bool shouldRepaint(_Trails oldDelegate) =>
      oldDelegate.timeline != timeline || oldDelegate.selected != selected;
}
