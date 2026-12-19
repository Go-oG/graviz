import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';
import 'package:material_ui/material_ui.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

// 在 examples 下可直接运行 flutter run -t lib/src/examples/relationships/network/snake.dart
void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'NotoSansSC'),
    home: const Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(child: _SnakeExample()),
    ),
  ),
);

final snakeLayoutExample = ExampleItem.of(
  'Snake 蛇形布局',
  'assets/previews/relationships/network/snake.png',
  sourceCode: exampleSources['relationships/network/snake.dart']!,
  builder: (_) => const _SnakeExample(),
);

class _Settings {
  int count = 16;
  int? columns = 5;
  TextDirection firstRow = TextDirection.ltr;
  VerticalDirection direction = VerticalDirection.down;
  SnakeFitMode fit = SnakeFitMode.auto;
  SnakeLastRowAlign lastRow = SnakeLastRowAlign.start;
  double? rowGap;
  double? columnGap;
  double diameter = 30;
  double space = 0;
  double horizontalPadding = 36;
  double verticalPadding = 32;
  Alignment alignment = Alignment.center;
  bool preventOverlap = false;
  bool reverse = false;
  bool labels = true;

  GSnakeLayout<int, int> layout() => GSnakeLayout(
    nodesPerRow: columns,
    firstRowDirection: firstRow,
    verticalDirection: direction,
    fitMode: fit,
    lastRowAlignment: lastRow,
    rowSpacing: rowGap,
    columnSpacing: columnGap,
    padding: EdgeInsets.symmetric(
      horizontal: horizontalPadding,
      vertical: verticalPadding,
    ),
    alignment: alignment,
    preventOverlap: preventOverlap,
    nodeSizeFun: (_) => Size.square(diameter),
    nodeSpaceFun: (_) => space,
    sort: reverse
        ? (nodes) => {for (final node in nodes) node: -node.data!.toDouble()}
        : null,
  );
}

// 复用图表与已有节点，拖动滑块只重新执行布局。
class _PreviewLayout extends RectStaticGraphLayout<int, int> {
  GSnakeLayout<int, int> algorithm;

  _PreviewLayout(this.algorithm);

  @override
  void onLayout(
    CoreMarkView view,
    GRectRuntime<int, int> runtime,
    LayoutCallback callback,
  ) {
    for (final entry in runtime.vertexNodeMap.entries) {
      final size = algorithm.getNodeSize(entry.value, entry.key);
      runtime[entry.key]
        ..width = size.width
        ..height = size.height;
    }
    algorithm.onLayout(view, runtime, callback);
  }
}

class _ChainProvider extends GraphDataProvider<int, int> {
  int count;

  _ChainProvider(this.count);

  @override
  Graph<int, int> buildGraph() {
    final graph = Graph<int, int>(
      vertices: [for (var i = 0; i < count; i++) Vertex(id: '$i', data: i)],
    );
    for (var i = 1; i < count; i++) {
      graph.addEdge(id: 'e$i', fromVid: '${i - 1}', toVid: '$i');
    }
    return graph;
  }

  void resize(int next) {
    count = next;
    graph = buildGraph();
    setData(graph.vertexIterator);
  }
}

class _SnakeExample extends StatefulWidget {
  const _SnakeExample();

  @override
  State<_SnakeExample> createState() => _SnakeExampleState();
}

class _SnakeExampleState extends State<_SnakeExample> {
  var _settings = _Settings();
  late final _provider = _ChainProvider(_settings.count);
  late final _layout = _PreviewLayout(_settings.layout());
  final _zoom = CoordZoomInteraction(enableY: true, allowLessOne: true);
  late final _option = ChartOption.custom(
    animation: AnimationSpec.none,
    legend: Legend.none,
    toolTip: null,
    interactions: [
      _zoom,
      CoordPanInteraction(enableXDrag: true, enableYDrag: true),
    ],
    marks: [
      GraphMark<int, int>(
        id: 'snake',
        layout: _layout,
        dataProvider: _provider,
        encoders: [
          keyOf((node) => node.id),
          styleValue(const PaintStyle.fill(fillColor: Color(0xFF1677FF))),
        ],
        edgeStyle: (_) => const PaintStyle.stroke(
          strokeColor: Color(0xFFABC9F6),
          strokeWidth: 1.5,
        ),
        label: DataLabel.fixed<Vertex<int>>(
          formatter: (node) => _settings.labels ? node.id : null,
          position: LabelPosition.center,
          style: LabelStyle.text(
            color: Colors.white,
            fontFamily: 'NotoSansSC',
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );

  void _change(VoidCallback update) {
    setState(update);
    _layout.algorithm = _settings.layout();
    if (_provider.count != _settings.count) {
      _provider.resize(_settings.count);
    } else {
      _option.requestLayout('snake');
    }
  }

  void _reset() {
    _zoom.resetZoom();
    _change(() => _settings = _Settings());
  }

  @override
  void dispose() {
    for (final interaction in _option.interactions) {
      interaction.dispose();
    }
    _layout.dispose();
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 720;
      return Flex(
        direction: wide ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: ClipRect(child: Chart(_option))),
          SizedBox(
            width: wide ? 304 : null,
            height: wide ? null : constraints.maxHeight * .46,
            child: _panel(),
          ),
        ],
      );
    },
  );

  Widget _panel() => Theme(
    data: Theme.of(context).copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF1677FF),
        primary: const Color(0xFF1265DC),
      ),
    ),
    child: DefaultTabController(
      length: 2,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFD),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE4EAF2)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(
                  child: TabBar(
                    tabs: [
                      Tab(text: '布局'),
                      Tab(text: '细节'),
                    ],
                    dividerColor: Colors.transparent,
                  ),
                ),
                TextButton.icon(
                  onPressed: _reset,
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: const Text('重置'),
                ),
              ],
            ),
            const Divider(height: 1, color: Color(0xFFE4EAF2)),
            Expanded(
              child: TabBarView(
                physics: const NeverScrollableScrollPhysics(),
                children: [_layoutControls(), _detailControls()],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _layoutControls() {
    final s = _settings;
    final fillWidth =
        s.fit == SnakeFitMode.stretch || s.fit == SnakeFitMode.fitWidth;
    final fillHeight =
        s.fit == SnakeFitMode.stretch || s.fit == SnakeFitMode.fitHeight;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        _slider(
          '节点总数',
          s.count.toDouble(),
          (v) => s.count = v.toInt(),
          min: 1,
          max: 60,
        ),
        _slider(
          '每行节点数',
          s.columns?.toDouble(),
          (v) => s.columns = v.toInt(),
          min: 1,
          max: 16,
          manualValue: 5,
          onAuto: () => s.columns = null,
        ),
        _choice('首行方向', s.firstRow, const {
          TextDirection.ltr: '从左到右',
          TextDirection.rtl: '从右到左',
        }, (v) => s.firstRow = v),
        _choice('换行方向', s.direction, const {
          VerticalDirection.down: '向下',
          VerticalDirection.up: '向上',
        }, (v) => s.direction = v),
        _dropdown('填充模式', s.fit, const {
          SnakeFitMode.auto: '自动',
          SnakeFitMode.stretch: '铺满宽高',
          SnakeFitMode.fitWidth: '铺满宽度',
          SnakeFitMode.fitHeight: '铺满高度',
          SnakeFitMode.contain: '等比适配',
          SnakeFitMode.none: '固定间距',
        }, (v) => s.fit = v),
        _slider(
          '行间距',
          s.fit == SnakeFitMode.auto ? s.rowGap : s.rowGap ?? 24,
          (v) => s.rowGap = v,
          disabled: fillHeight,
          onAuto: s.fit == SnakeFitMode.auto ? () => s.rowGap = null : null,
        ),
        _slider(
          '列间距',
          s.fit == SnakeFitMode.auto ? s.columnGap : s.columnGap ?? 24,
          (v) => s.columnGap = v,
          disabled: fillWidth && s.columns != null,
          onAuto: s.fit == SnakeFitMode.auto ? () => s.columnGap = null : null,
        ),
        _dropdown('末行对齐', s.lastRow, const {
          SnakeLastRowAlign.start: '从转弯处开始',
          SnakeLastRowAlign.center: '居中',
          SnakeLastRowAlign.end: '靠行尾',
          SnakeLastRowAlign.spaceBetween: '两端对齐',
        }, (v) => s.lastRow = v),
        _toggle('防止重叠', s.preventOverlap, (v) => s.preventOverlap = v),
        const SizedBox(height: 8),
        const Text(
          '拖动画布可平移，用滚轮或双指缩放。',
          style: TextStyle(fontSize: 12, color: Color(0xFF63738A)),
        ),
      ],
    );
  }

  Widget _detailControls() {
    final s = _settings;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        _slider('节点直径', s.diameter, (v) => s.diameter = v, min: 18, max: 56),
        _slider('节点留白', s.space, (v) => s.space = v, max: 24),
        _slider(
          '水平内边距',
          s.horizontalPadding,
          (v) => s.horizontalPadding = v,
          max: 80,
        ),
        _slider(
          '垂直内边距',
          s.verticalPadding,
          (v) => s.verticalPadding = v,
          max: 80,
        ),
        _dropdown('整体对齐', s.alignment, {
          Alignment.topLeft: '左上',
          Alignment.topCenter: '顶部居中',
          Alignment.topRight: '右上',
          Alignment.centerLeft: '左侧居中',
          Alignment.center: '居中',
          Alignment.centerRight: '右侧居中',
          Alignment.bottomLeft: '左下',
          Alignment.bottomCenter: '底部居中',
          Alignment.bottomRight: '右下',
        }, (v) => s.alignment = v),
        _choice('节点顺序', s.reverse, const {
          false: '升序',
          true: '降序',
        }, (v) => s.reverse = v),
        _toggle('显示编号', s.labels, (v) => s.labels = v),
      ],
    );
  }

  Widget _slider(
    String label,
    double? value,
    ValueChanged<double> update, {
    double min = 0,
    double max = 120,
    VoidCallback? onAuto,
    double manualValue = 24,
    bool disabled = false,
  }) => Column(
    children: [
      SizedBox(
        height: 32,
        child: Row(
          children: [
            Text(label),
            const Spacer(),
            if (disabled)
              const Text(
                '随视图填充',
                style: TextStyle(color: Colors.black45, fontSize: 12),
              )
            else ...[
              if (value != null)
                Text(
                  '${value.round()}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              if (onAuto != null) ...[
                const SizedBox(width: 8),
                TextButton.icon(
                  key: ValueKey('$label-自动'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(56, 32),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: value == null
                        ? null
                        : const Color(0xFF63738A),
                  ),
                  onPressed: () => _change(
                    value == null ? () => update(manualValue) : onAuto,
                  ),
                  icon: Icon(
                    value == null
                        ? Icons.check_box
                        : Icons.check_box_outline_blank,
                    size: 16,
                  ),
                  label: const Text('自动', style: TextStyle(fontSize: 12)),
                ),
              ],
            ],
          ],
        ),
      ),
      SizedBox(
        height: 32,
        child: Slider(
          key: ValueKey(label),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          min: min,
          max: max,
          value: disabled ? min : value ?? min,
          semanticFormatterCallback: (v) => disabled
              ? '$label 随视图填充'
              : value == null
              ? '$label 自动'
              : '$label ${v.round()}',
          onChanged: disabled
              ? null
              : (v) => _change(() => update(v.roundToDouble())),
        ),
      ),
    ],
  );

  Widget _choice<T>(
    String label,
    T value,
    Map<T, String> items,
    ValueChanged<T> update,
  ) => _row(
    label,
    SegmentedButton<T>(
      segments: [
        for (final e in items.entries)
          ButtonSegment(value: e.key, label: Text(e.value)),
      ],
      selected: {value},
      showSelectedIcon: false,
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        textStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 12, fontFamily: 'NotoSansSC'),
        ),
        backgroundColor: WidgetStateProperty.fromMap({
          WidgetState.selected: Color(0xFFDCEBFF),
          WidgetState.any: Colors.white,
        }),
      ),
      onSelectionChanged: (values) => _change(() => update(values.single)),
    ),
  );

  Widget _dropdown<T>(
    String label,
    T value,
    Map<T, String> items,
    ValueChanged<T> update,
  ) => _row(
    label,
    DropdownButton<T>(
      value: value,
      isDense: true,
      underline: const SizedBox.shrink(),
      items: [
        for (final e in items.entries)
          DropdownMenuItem(value: e.key, child: Text(e.value)),
      ],
      onChanged: (v) {
        if (v != null) _change(() => update(v));
      },
    ),
  );

  Widget _toggle(String label, bool value, ValueChanged<bool> update) => _row(
    label,
    Switch(value: value, onChanged: (v) => _change(() => update(v))),
  );

  Widget _row(String label, Widget control) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Row(children: [Text(label), const Spacer(), control]),
  );
}
