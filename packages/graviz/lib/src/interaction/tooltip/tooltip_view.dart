import 'dart:math' as math;

import 'package:graviz/graviz.dart' hide Align, Curve, Stack;
import 'package:material_ui/material_ui.dart' hide Tooltip;

/// 提示框浮层组件，监听 [TooltipAction] 并渲染提示框内容与定位过渡动画
final class TooltipWidget extends ComponentWidget {
  /// 相对整个图表定位时叠加画布偏移，挂在画布内部时设为 false
  final bool useCanvasOffset;

  const TooltipWidget({super.key, required super.option, super.controller, this.useCanvasOffset = true});

  @override
  State<StatefulWidget> createState() => TooltipWidgetState();
}

/// [TooltipWidget] 的状态管理类，负责响应菜单更新、缓存内容子树并协调浮层定位
final class TooltipWidgetState extends ComponentState<TooltipWidget> {
  final ValueObs<TooltipMenu?> tooltipObs = ValueObs(null);
  TooltipMenu? _contentMenu;
  ChartController? _contentController;
  Widget? _contentChild;

  @override
  List<Type> get chartActionTypes => const [TooltipAction];

  @override
  void didUpdateWidget(covariant TooltipWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.option != widget.option || oldWidget.controller != widget.controller) {
      _clearContentCache();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueObsBuilder<TooltipMenu?>(
      valueListenable: tooltipObs,
      builder: (context, menu, staticChild) {
        if (menu == null) {
          _clearContentCache();
          return const SizedBox.shrink();
        }
        final tooltip = menu.toolTip;
        final child = _resolveContentChild(menu);
        if (tooltip.transitionDuration.inMilliseconds <= 0) {
          return _buildAnchor(menu: menu, child: child);
        }
        final token = captureLifecycleToken();
        return _buildAnchor(
          menu: menu,
          child: child,
          duration: tooltip.transitionDuration,
          curve: tooltip.curve,
          isActive: () => isActiveLifecycleToken(token),
        );
      },
    );
  }

  Widget _resolveContentChild(TooltipMenu menu) {
    final controller = chartContext?.controller;
    final contentMenu = _contentMenu;
    final contentChild = _contentChild;
    if (contentMenu != null &&
        contentChild != null &&
        identical(controller, _contentController) &&
        contentMenu.contentEquals(menu)) {
      return contentChild;
    }

    final tooltip = menu.toolTip;
    final content = Padding(
      padding: tooltip.padding,
      child: _TooltipContent(menu: menu, controller: controller),
    );
    final child = RepaintBoundary(child: _decorateContent(tooltip, content));
    _contentMenu = menu;
    _contentController = controller;
    _contentChild = child;
    return child;
  }

  void _clearContentCache() {
    _contentMenu = null;
    _contentController = null;
    _contentChild = null;
  }

  Widget _buildAnchor({
    required TooltipMenu menu,
    required Widget child,
    Duration? duration,
    Curve? curve,
    bool Function()? isActive,
  }) {
    final layoutObs = widget.useCanvasOffset ? chartContext?.componentBridge.viewLayoutObs : null;
    if (layoutObs == null) {
      return _buildAnchorWithOffset(
        menu: menu,
        child: child,
        anchorOffset: Offset.zero,
        duration: duration,
        curve: curve,
        isActive: isActive,
      );
    }
    return ValueObsBuilder<ChartLayoutData>(
      valueListenable: layoutObs,
      builder: (context, layout, staticChild) {
        return _buildAnchorWithOffset(
          menu: menu,
          child: child,
          anchorOffset: layout.canvasOffset,
          duration: duration,
          curve: curve,
          isActive: isActive,
        );
      },
    );
  }

  Widget _buildAnchorWithOffset({
    required TooltipMenu menu,
    required Widget child,
    required Offset anchorOffset,
    Duration? duration,
    Curve? curve,
    bool Function()? isActive,
  }) {
    final anchor = duration == null || duration.inMilliseconds <= 0
        ? TooltipAnchor(menu: menu, anchorOffset: anchorOffset, child: child)
        : _ATooltipPositioner(
            menu: menu,
            anchorOffset: anchorOffset,
            duration: duration,
            curve: curve!,
            isActive: isActive,
            child: child,
          );
    if (menu.markers.isEmpty) return anchor;
    return CustomPaint(
      painter: MarkerPainter(menu.markers, offset: anchorOffset),
      child: anchor,
    );
  }

  Widget _decorateContent(Tooltip tooltip, Widget child) {
    final radius = tooltip.decoration.borderRadius;
    if (radius != null && radius != BorderRadius.zero) {
      child = ClipRRect(borderRadius: radius, clipBehavior: Clip.antiAlias, child: child);
    } else {
      child = ClipRect(clipBehavior: Clip.hardEdge, child: child);
    }
    return DecoratedBox(decoration: tooltip.decoration, child: child);
  }

  @override
  void onChartContextInit(Context context) {
    super.onChartContextInit(context);
    if (mounted) {
      setState(() {});
    }
  }

  @override
  HandleResult handleChartAction(Context c, ChartAction action) {
    if (action is TooltipAction) {
      tooltipObs.value = action.menu;
      return HandleResult.stopped;
    }
    return HandleResult.continuance;
  }

  @override
  void onChartContextDestroy() {
    tooltipObs.value = null;
    _clearContentCache();
  }

  @override
  void dispose() {
    _clearContentCache();
    tooltipObs.dispose();
    super.dispose();
  }
}

/// 提示框内部内容视图，负责渲染标题与各条目的列表布局
final class _TooltipContent extends StatelessWidget {
  final TooltipMenu menu;
  final ChartController? controller;

  const _TooltipContent({required this.menu, this.controller});

  @override
  Widget build(BuildContext context) {
    final tooltip = menu.toolTip;
    final widthBounds = TooltipUtil.sanitizeWidthBounds(tooltip, horizontalInset: tooltip.padding.horizontal);
    final titleWidget = _buildTitle(menu.title, menu.titleStyle);
    final items = menu.itemList;

    final itemBuilder = tooltip.itemBuilder;
    final itemChildren = List<Widget>.generate(items.length, (index) {
      if (itemBuilder != null) {
        return Padding(
          padding: EdgeInsets.only(top: index == 0 ? 0 : 6),
          child: itemBuilder(items[index], index),
        );
      }
      return _TooltipItemView(
        option: menu.option,
        controller: controller,
        tooltip: tooltip,
        item: items[index],
        index: index,
      );
    });

    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: widthBounds.minWidth, maxWidth: widthBounds.maxWidth),
      child: TooltipContentLayout(title: titleWidget, items: itemChildren),
    );
  }

  Widget? _buildTitle(String? title, TextStyle style) {
    if (title == null || title.isEmpty) {
      return null;
    }
    return Text(title, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
  }
}

/// 提示框默认单行条目视图，依次展示图元标记、条目名称与数值文本
final class _TooltipItemView extends StatelessWidget {
  final ChartOption option;
  final ChartController? controller;
  final Tooltip tooltip;
  final int index;
  final TooltipItem item;

  const _TooltipItemView({
    required this.option,
    this.controller,
    required this.tooltip,
    required this.item,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: index == 0 ? 0 : 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ShapeWidget(
              option: option,
              controller: controller,
              mark: item.mark,
              shape: item.shape,
              style: item.style,
            ),
          ),
          if (item.title.isNotEmpty)
            Flexible(
              child: Text(item.title, style: item.titleStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          if (item.title.isNotEmpty && item.desc.isNotEmpty) const SizedBox(width: 12),
          if (item.desc.isNotEmpty)
            Text(
              item.desc,
              style: item.descStyle,
              maxLines: 1,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}

/// 用于在两个 [Offset] 之间执行线性插值的补间对象
class OffsetTween extends Tween<Offset> {
  OffsetTween({super.begin, super.end});

  @override
  Offset lerp(double t) => Offset.lerp(begin!, end!, t)!;
}

/// 带位移动画的提示框定位组件，在目标锚点变化时平滑过渡浮层位置
final class _ATooltipPositioner extends StatefulWidget {
  final TooltipMenu menu;
  final Offset anchorOffset;
  final Duration duration;
  final Curve curve;
  final Widget child;
  final bool Function()? isActive;

  const _ATooltipPositioner({
    required this.menu,
    required this.anchorOffset,
    required this.duration,
    required this.curve,
    this.isActive,
    required this.child,
  });

  @override
  State<_ATooltipPositioner> createState() => _ATooltipPositionerState();
}

/// [_ATooltipPositioner] 的动画状态，测量浮层尺寸并在目标变化时驱动平移动画
final class _ATooltipPositionerState extends State<_ATooltipPositioner> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: widget.duration);
  Size? _childSize;
  Size? _parentSize;
  Offset? _currentOffset;
  Offset _animBegin = Offset.zero;
  Offset _animEnd = Offset.zero;
  late CurvedAnimation _curved = CurvedAnimation(parent: _controller, curve: widget.curve);

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onAnimationTick);
  }

  @override
  void didUpdateWidget(covariant _ATooltipPositioner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.curve != widget.curve) {
      _curved.dispose();
      _curved = CurvedAnimation(parent: _controller, curve: widget.curve);
    }
    _retargetIfReady(allowAnimate: true);
  }

  @override
  void dispose() {
    _controller.removeListener(_onAnimationTick);
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onAnimationTick() {
    _currentOffset = Offset.lerp(_animBegin, _animEnd, _curved.value);
  }

  void _retargetIfReady({required bool allowAnimate}) {
    final parentSize = _parentSize;
    final childSize = _childSize;
    if (parentSize == null || childSize == null || !parentSize.width.isFinite || !parentSize.height.isFinite) {
      return;
    }
    final target = TooltipAnchor.resolvePosition(
      menu: widget.menu,
      anchorOffset: widget.anchorOffset,
      parentSize: parentSize,
      childSize: childSize,
    );
    if (_currentOffset == null || !allowAnimate) {
      _animBegin = target;
      _animEnd = target;
      _currentOffset = target;
      return;
    }
    if (target == _animEnd) {
      return;
    }
    final from = _currentOffset!;
    if (_isPositionJump(from, target, childSize) || widget.duration.inMilliseconds <= 0) {
      _controller.stop();
      _animBegin = target;
      _animEnd = target;
      _currentOffset = target;
      _controller.value = 1.0;
      return;
    }
    _animBegin = from;
    _animEnd = target;
    _controller.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final parentSize = constraints.biggest;
        final parentChanged = _parentSize != parentSize;
        _parentSize = parentSize;
        final childConstraints = TooltipAnchor.resolveChildConstraints(menu: widget.menu, constraints: constraints);
        final measuredChild = MeasureSize(
          onChange: _handleChildSizeChange,
          isActive: (_) => mounted && (widget.isActive?.call() ?? true),
          child: widget.child,
        );
        final childSize = _childSize;
        if (childSize != null &&
            parentSize.width.isFinite &&
            parentSize.height.isFinite &&
            (parentChanged || _currentOffset == null)) {
          _retargetIfReady(allowAnimate: false);
        }
        return AnimatedBuilder(
          animation: _controller,
          builder: (_, animatedChild) {
            final point = _currentOffset;
            if (point == null) {
              return TooltipAnchor(menu: widget.menu, anchorOffset: widget.anchorOffset, child: animatedChild!);
            }
            return SizedBox.expand(
              child: Align(
                alignment: Alignment.topLeft,
                child: Transform.translate(
                  offset: point,
                  child: ConstrainedBox(constraints: childConstraints, child: animatedChild!),
                ),
              ),
            );
          },
          child: measuredChild,
        );
      },
    );
  }

  void _handleChildSizeChange(Size size) {
    if (!mounted || _childSize == size) {
      return;
    }
    setState(() {
      _childSize = size;
      _retargetIfReady(allowAnimate: _currentOffset != null);
    });
  }

  bool _isPositionJump(Offset from, Offset to, Size childSize) {
    final delta = to - from;
    final gap = widget.menu.toolTip.gap;
    return delta.dx.abs() > math.max(childSize.width, gap.dx.abs() * 2) ||
        delta.dy.abs() > math.max(childSize.height, gap.dy.abs() * 2);
  }
}
