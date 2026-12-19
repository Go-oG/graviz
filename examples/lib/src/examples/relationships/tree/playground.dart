import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import 'controls.dart';
import 'layout_controls.dart';
import 'link_controls.dart';

/// 每次进入页面都创建独立的调节状态，示例目录中的默认配置保持不变。
class TreePlayground<D> extends StatefulWidget {
  final ChartOption option;
  final Size size;
  final bool dense;
  final Widget Function(ChartOption, Size)? canvas;
  final VoidCallback? onReset;

  const TreePlayground({
    super.key,
    required this.option,
    required this.size,
    this.dense = false,
    this.canvas,
    this.onReset,
  });

  @override
  State<TreePlayground<D>> createState() => _TreePlaygroundState<D>();
}

class _TreePlaygroundState<D> extends State<TreePlayground<D>> {
  final _zoom = TransformationController();
  late final _source = widget.option.marks.single as TreeMark<D>;
  late final _initial = _source.transformLayout as RectTreeLayout<D>;
  late final _mark = _PreviewMark<D>(_source, _initial);
  late final _option = widget.option.copyWith(marks: [_mark]);
  late LayoutControls<D> _layout = _defaults();
  late LinkControls _links = LinkControls(_initial.lineStyle as TreeLinkStyle);

  LayoutControls<D> _defaults() =>
      LayoutControls<D>(_initial, dense: widget.dense, comparison: widget.canvas != null);

  void _update(VoidCallback edit, {bool geometry = false}) {
    setState(edit);
    if (geometry) {
      _mark.current = _layout.layout();
    }
    final style = _links.style;
    _mark.customStyle = identical(style, _links.defaults) ? null : style;
    _option.requestLayout(_mark.id);
  }

  void _reset() {
    _zoom.value = Matrix4.identity();
    _update(() {
      _layout = _defaults();
      _links = LinkControls(_initial.lineStyle as TreeLinkStyle);
      _mark.current = _initial;
    });
    widget.onReset?.call();
  }

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = _layout.canvasSize(
      widget.size,
      (_source.dataProvider as TreeDataProvider<D>).tree,
      widget.option.padding,
    );
    return TreePanel(
      onReset: _reset,
      controls: [
        ..._links.controls(_update),
        ..._layout.controls((edit) => _update(edit, geometry: true)),
      ],
      child:
          widget.canvas?.call(_option, size) ??
          InteractiveViewer(
            transformationController: _zoom,
            maxScale: 8,
            child: SizedBox.expand(
              child: FittedBox(
                child: SizedBox.fromSize(size: size, child: Chart(_option)),
              ),
            ),
          ),
    );
  }
}

// ChartOption 和数据源保持稳定。布局和边样式在每帧重新布局时一起读取，
// 避免拖动滑块时重新读入 JSON、初始化图表或丢失当前视野。
class _PreviewMark<D> extends TreeMark<D> {
  RectTreeLayout<D> current;
  TreeLinkStyle? customStyle;

  _PreviewMark(TreeMark<D> source, this.current)
    : super(
        id: source.id,
        coordId: source.coordId,
        dataProvider: source.dataProvider as TreeDataProvider<D>,
        layout: current,
        edgeStyle: source.edgeStyle,
        encoders: source.encoders,
        label: source.label,
        clip: source.clip,
        tileCache: source.tileCache,
        defaultShape: source.defaultShape,
      );

  @override
  RectTreeLayout<D> get transformLayout => current;

  @override
  RectTreeLayout<D> get layoutTransform => current;

  @override
  LineStyle get lineStyle => customStyle ?? current.lineStyle;
}

Direction treeDirection(Mark mark) => switch (mark.layoutTransform) {
  TidyTreeLayout l => l.direction,
  ClusterLayout l => l.direction,
  _ => Direction.ltr,
};
