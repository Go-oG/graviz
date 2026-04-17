import 'dart:async';

import 'package:material_ui/material_ui.dart' hide Tooltip;
import 'package:graviz/graviz.dart';

/// 统一管理播放状态、图表实例和数据源，场景只负责初始化与逐帧更新
abstract class SceneExampleState<T extends StatefulWidget> extends State<T> {
  final _providerDisposers = <VoidCallback>[];
  Timer? _timer;
  int _currentFrame = 0;
  bool _playing = true;
  late final Widget chart;

  int get frameCount;
  Duration get frameDuration;
  int get currentFrame => _currentFrame;
  String get frameLabel => '${_currentFrame + 1} / $frameCount';

  @protected
  ChartOption createChartOption();

  @protected
  void updateFrame(int frame);

  @protected
  void reset() => updateFrame(0);

  @protected
  DataProvider<D> createProvider<D>(List<D> rows, {required String Function(D) idGetter}) {
    final provider = DataProvider.of(rows, idGetter: idGetter);
    _providerDisposers.add(provider.dispose);
    return provider;
  }

  @override
  void initState() {
    super.initState();
    chart = Chart(createChartOption());
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final disposeProvider in _providerDisposers.reversed) {
      disposeProvider();
    }
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    if (_playing) {
      _timer = Timer.periodic(frameDuration, (_) => _jumpTo(_currentFrame + 1));
    }
  }

  void _jumpTo(int frame) {
    setState(() {
      _currentFrame = frame % frameCount;
      updateFrame(_currentFrame);
    });
  }

  void _togglePlaying() {
    setState(() => _playing = !_playing);
    _startTimer();
  }

  void _replay() {
    setState(() {
      _currentFrame = 0;
      reset();
      _playing = true;
    });
    _startTimer();
  }

  @protected
  Widget buildControls({
    Color? color,
    Color? activeColor,
    Color? inactiveColor,
    String? label,
    double labelWidth = 58,
    Widget? status,
  }) {
    final text = label ?? frameLabel;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          IconButton(
            tooltip: _playing ? '暂停' : '播放',
            color: color,
            onPressed: _togglePlaying,
            icon: Icon(_playing ? Icons.pause_circle_filled : Icons.play_circle_fill),
          ),
          IconButton(
            tooltip: '重新播放',
            color: color,
            onPressed: _replay,
            icon: const Icon(Icons.replay),
          ),
          if (status != null) ...[
            const SizedBox(width: 12),
            Expanded(child: status),
          ] else ...[
            Expanded(
              child: Slider(
                value: _currentFrame.toDouble(),
                min: 0,
                max: (frameCount - 1).toDouble(),
                divisions: frameCount - 1,
                activeColor: activeColor,
                inactiveColor: inactiveColor,
                label: text,
                onChanged: (value) => _jumpTo(value.round()),
              ),
            ),
            SizedBox(
              width: labelWidth,
              child: Text(
                text,
                textAlign: TextAlign.end,
                style: TextStyle(color: color),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class SceneLayout extends StatelessWidget {
  const SceneLayout({
    super.key,
    required this.chart,
    required this.controls,
    this.legend,
    this.backgroundColor,
    this.square = false,
  });

  final Widget chart;
  final Widget controls;
  final Widget? legend;
  final Color? backgroundColor;
  final bool square;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?legend,
        Expanded(
          child: square ? Center(child: AspectRatio(aspectRatio: 1, child: chart)) : chart,
        ),
        controls,
      ],
    );
    return backgroundColor == null ? content : ColoredBox(color: backgroundColor!, child: content);
  }
}

class SceneLegend extends StatelessWidget {
  const SceneLegend({super.key, required this.items});

  final List<SceneLegendItem> items;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Wrap(spacing: 16, runSpacing: 8, children: items),
    );
  }
}

class SceneLegendItem extends StatelessWidget {
  const SceneLegendItem({
    super.key,
    required this.label,
    required this.color,
    this.width = 10,
    this.height = 10,
    this.borderRadius = BorderRadius.zero,
  });

  final String label;
  final Color color;
  final double width;
  final double height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: width,
          height: height,
          decoration: BoxDecoration(color: color, borderRadius: borderRadius),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

typedef SceneTooltipContent = ({String title, String desc, Object? value});

/// 场景只生成提示文案，元素信息与文字样式由公共逻辑补齐
Tooltip sceneTooltip({
  required SceneTooltipContent Function(Map<String, Object?> row) describe,
  String title = '',
  bool dark = false,
  double itemSpacing = 6,
}) {
  return Tooltip(
    title: title,
    padding: EdgeInsets.all(dark ? 12 : 5),
    decoration: dark
        ? BoxDecoration(
            color: const Color(0xff141b2d),
            border: Border.all(color: const Color(0xff2a344d)),
            borderRadius: BorderRadius.circular(8),
          )
        : const Tooltip().decoration,
    itemBuilder: (item, index) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.title, style: item.titleStyle),
        if (itemSpacing > 0) SizedBox(height: itemSpacing),
        Text(item.desc, style: item.descStyle),
      ],
    ),
    item: TooltipItemSpec.mapper((context, view, element, tooltip) {
      final node = element as LeafElement;
      final content = describe(node.datum.origin as Map<String, Object?>);
      return TooltipItem(
        title: content.title,
        desc: content.desc,
        value: content.value,
        element: node,
        markIndex: node.datum.markIndex,
        shape: node.generateShapeType(),
        style: node.style,
        titleStyle: tooltip.getTitleStyle(context),
        descStyle: tooltip.getItemDescStyle(context),
      );
    }),
  );
}

/// 仅命中指定标记，避免装饰网格、连线和尾迹产生空白提示
class SceneMarkTooltipInteraction extends TooltipInteraction {
  SceneMarkTooltipInteraction(this.markId);

  final String markId;

  @override
  Iterable<MarkView> markViewsOfCoord(CoordView coord) {
    return super.markViewsOfCoord(coord).where((view) => view.mark.id == markId);
  }
}
