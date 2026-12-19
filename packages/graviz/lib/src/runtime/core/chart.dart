import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart' as md;
import 'package:material_ui/material_ui.dart' hide Align;

import 'capture.dart';

class Chart extends StatefulWidget {
  final ChartOption option;
  final ChartController? controller;

  const Chart(this.option, {super.key, this.controller});

  @override
  State<StatefulWidget> createState() => _ChartState();
}

class _ChartState extends State<Chart> {
  final rootKey = GlobalKey();
  final _captureKey = GlobalKey();
  late ChartOption option;
  late ChartController controller;
  ChartController? _ownedController;
  late ComponentBridge widgetBridge;

  @override
  void initState() {
    super.initState();
    option = widget.option;
    controller = _resolveController(widget.controller, option);
    chartScope.bindOption(option, controller);
    widgetBridge = controller.attach(option, rootKey, captureKey: _captureKey);
  }

  @override
  void dispose() {
    chartScope.unbindOption(option, controller);
    _ownedController?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant Chart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller || oldWidget.option != widget.option) {
      chartScope.unbindOption(oldWidget.option, controller);
      // 仅 option 变化时保留自有 controller，运行时等价的 option 才能复用 Context
      final controllerChanged = oldWidget.controller != widget.controller;
      if (controllerChanged && !identical(_ownedController, widget.controller)) {
        _ownedController?.dispose();
        _ownedController = null;
      }
      controller = _resolveController(widget.controller, widget.option);
      chartScope.bindOption(widget.option, controller);
      widgetBridge = controller.attach(widget.option, rootKey, captureKey: _captureKey);
    }
    option = widget.option;
  }

  @override
  md.Widget build(md.BuildContext context) {
    final chartView = _InnerChart(option, controller, widgetBridge);
    final titleView = _buildTitleView();
    final legendView = _buildLegendView();
    final content = _buildContent(chartView, legendView);
    return ChartCaptureBoundary(
      key: _captureKey,
      child: md.Padding(
        key: rootKey,
        padding: option.padding,
        child: md.Column(
          mainAxisSize: md.MainAxisSize.max,
          crossAxisAlignment: md.CrossAxisAlignment.stretch,
          children: [
            ?titleView,
            md.Expanded(child: content),
          ],
        ),
      ),
    );
  }

  md.Widget _buildContent(md.Widget chartView, md.Widget? legendView) {
    final legend = option.legend;
    if (legend == null || !legend.show || legendView == null) {
      return chartView;
    }

    switch (legend.position) {
      case Position.bottom:
        return md.Column(
          mainAxisSize: md.MainAxisSize.max,
          crossAxisAlignment: md.CrossAxisAlignment.stretch,
          children: [
            md.Expanded(child: chartView),
            _wrapHorizontalLegend(legendView, legend.align, legend.offset, legend.margin),
          ],
        );
      case Position.left:
        return md.Row(
          mainAxisSize: md.MainAxisSize.max,
          crossAxisAlignment: md.CrossAxisAlignment.stretch,
          children: [
            _wrapVerticalLegend(legendView, legend.align, legend.offset, legend.margin),
            md.Expanded(child: chartView),
          ],
        );
      case Position.right:
        return md.Row(
          mainAxisSize: md.MainAxisSize.max,
          crossAxisAlignment: md.CrossAxisAlignment.stretch,
          children: [
            md.Expanded(child: chartView),
            _wrapVerticalLegend(legendView, legend.align, legend.offset, legend.margin),
          ],
        );
      default:
        return md.Column(
          mainAxisSize: md.MainAxisSize.max,
          crossAxisAlignment: md.CrossAxisAlignment.stretch,
          children: [
            _wrapHorizontalLegend(legendView, legend.align, legend.offset, legend.margin),
            md.Expanded(child: chartView),
          ],
        );
    }
  }

  md.Widget? _buildTitleView() {
    final title = option.title;
    if (title == null || !title.show) {
      return null;
    }

    return md.Padding(
      padding: title.margin,
      child: md.SizedBox(
        width: double.infinity,
        child: _AlignedOffsetBox(
          alignment: _horizontalAlignment(title.align),
          offset: title.offset,
          child: ChildTitleView(option),
        ),
      ),
    );
  }

  md.Widget? _buildLegendView() {
    final legend = option.legend;
    if (legend == null || !legend.show) {
      return null;
    }
    return LegendView(option: option, controller: controller);
  }

  ChartController _resolveController(ChartController? explicit, ChartOption option) {
    if (explicit != null) {
      _ownedController = null;
      return explicit;
    }
    final current = _ownedController;
    if (current != null) {
      return current;
    }
    return _ownedController = ChartController();
  }

  md.Widget _wrapHorizontalLegend(md.Widget child, Align align, Offset offset, EdgeInsets margin) {
    return md.Padding(
      padding: margin,
      child: md.SizedBox(
        width: double.infinity,
        child: _AlignedOffsetBox(alignment: _horizontalAlignment(align), offset: offset, child: child),
      ),
    );
  }

  md.Widget _wrapVerticalLegend(md.Widget child, Align align, Offset offset, EdgeInsets margin) {
    return md.Padding(
      padding: margin,
      child: md.SizedBox(
        child: md.Align(
          alignment: _verticalAlignment(align),
          child: md.Transform.translate(offset: offset, child: child),
        ),
      ),
    );
  }

  md.Alignment _horizontalAlignment(Align align) {
    switch (align) {
      case Align.start:
        return md.Alignment.centerLeft;
      case Align.center:
        return md.Alignment.center;
      case Align.end:
        return md.Alignment.centerRight;
    }
  }

  md.Alignment _verticalAlignment(Align align) {
    switch (align) {
      case Align.start:
        return md.Alignment.topCenter;
      case Align.center:
        return md.Alignment.center;
      case Align.end:
        return md.Alignment.bottomCenter;
    }
  }
}

class _AlignedOffsetBox extends StatelessWidget {
  final md.Alignment alignment;
  final md.Offset offset;
  final md.Widget child;

  const _AlignedOffsetBox({required this.alignment, required this.offset, required this.child});

  @override
  md.Widget build(md.BuildContext context) {
    return md.Align(
      alignment: alignment,
      child: md.Transform.translate(offset: offset, child: child),
    );
  }
}

///==================Content==============
class _InnerChart extends StatefulWidget {
  final ComponentBridge bridge;
  final ChartController controller;
  final ChartOption option;

  const _InnerChart(this.option, this.controller, this.bridge);

  @override
  State<StatefulWidget> createState() {
    return _InnerChartState();
  }
}

class _InnerChartState extends State<_InnerChart> with TickerProviderStateMixin {
  @override
  Widget build(BuildContext context) {
    List<Widget> wl = [];
    wl.add(
      Focus(
        focusNode: widget.bridge.keyFocusNode,
        child: _CanvasWidget(widget.option, widget.controller, this, widget.bridge),
      ),
    );

    wl.add(
      md.RepaintBoundary(
        child: ValueObsBuilder(
          valueListenable: widget.bridge.cursorStyleObs,
          builder: (ctx, v, old) {
            return md.MouseRegion(
              cursor: v,
              hitTestBehavior: HitTestBehavior.translucent,
              onExit: (event) {
                final chartContext = widget.controller.context;
                if (chartContext == null) {
                  return;
                }
                chartContext.gestureDispatcher.onHoverEnd(chartContext, event);
              },
            );
          },
        ),
      ),
    );

    List<OverlayWidget> overList = [];
    for (final interaction in widget.option.interactions) {
      final overlay = interaction.buildOverlay(widget.option, widget.controller);
      if (overlay != null) {
        overList.add(overlay);
      }
    }
    if (overList.isNotEmpty) {
      // Stack 后绘制的子节点在上层，优先级高的浮层放在最后。
      overList.sortBy((v) => v.level.value);
      wl.addAll(overList.map((v) => IgnorePointer(child: v.widget)));
    }
    return md.Stack(fit: StackFit.expand, children: wl);
  }
}

class _CanvasWidget extends LeafRenderObjectWidget {
  final ChartOption option;
  final ChartController controller;
  final TickerProvider tickerProvider;
  final ComponentBridge bridge;

  const _CanvasWidget(this.option, this.controller, this.tickerProvider, this.bridge);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderAdapter(tickerProvider, option, controller, bridge, _devicePixelRatioOf(context));

  @override
  void updateRenderObject(BuildContext context, covariant RenderAdapter renderObject) {
    renderObject.onUpdateRender(tickerProvider, option, controller, bridge, _devicePixelRatioOf(context));
  }

  double _devicePixelRatioOf(BuildContext context) {
    return MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
  }
}
