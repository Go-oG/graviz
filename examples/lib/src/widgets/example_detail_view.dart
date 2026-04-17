import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart' show Chart;

import '../../utils.dart';
import '../model/base.dart';
import 'example_source_view.dart';

class ExampleDetailView extends StatefulWidget {
  final ExampleCatalog catalog;
  final ExampleGroup group;
  final ExampleItem? item;

  const ExampleDetailView({super.key, required this.catalog, required this.group, required this.item});

  @override
  State<ExampleDetailView> createState() => _ExampleDetailViewState();
}

class _ExampleDetailViewState extends State<ExampleDetailView> {
  static const _dividerWidth = 16.0;
  static const _minPaneWidth = 280.0;

  bool _showSource = false;
  double _chartWidthFraction = 0.5;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = isCompact(constraints.maxWidth);
        final pad = isMobile(constraints.maxWidth) ? 8.0 : 16.0;
        final sourceCode = widget.item?.sourceCode ?? '';
        final sideBySide = constraints.maxWidth >= Breakpoints.desktop && sourceCode.isNotEmpty;
        final showToggle = !sideBySide && sourceCode.isNotEmpty;
        return Container(
          color: Colors.white,
          padding: EdgeInsets.fromLTRB(pad, 16, pad, pad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(compact, showToggle),
              SizedBox(height: compact ? 12 : 18),
              Expanded(
                child: sideBySide
                    ? _buildSplitView(sourceCode)
                    : showToggle && _showSource
                    ? _buildSourceCode(sourceCode)
                    : _buildChartContainer(context),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSplitView(String sourceCode) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth - _dividerWidth;
        final minFraction = _minPaneWidth / availableWidth;
        final maxFraction = 1 - minFraction;
        final chartFraction = _chartWidthFraction.clamp(minFraction, maxFraction);
        final dragDirection = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: availableWidth * chartFraction, child: _buildChartContainer(context)),
            MouseRegion(
              cursor: SystemMouseCursors.resizeColumn,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: (details) {
                  final currentFraction = _chartWidthFraction.clamp(minFraction, maxFraction);
                  final deltaFraction = details.delta.dx * dragDirection / availableWidth;
                  setState(() {
                    _chartWidthFraction = (currentFraction + deltaFraction).clamp(minFraction, maxFraction);
                  });
                },
                child: Tooltip(
                  message: '拖拽调整视图宽度',
                  child: SizedBox(
                    width: _dividerWidth,
                    child: Center(
                      child: Container(
                        width: 4,
                        height: 32,
                        decoration: BoxDecoration(
                          color: const Color(0xffd1d5db),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(child: _buildSourceCode(sourceCode)),
          ],
        );
      },
    );
  }

  Widget _buildHeader(bool compact, bool showToggle) {
    final current = widget.item;
    return Row(
      children: [
        Expanded(
          child: Text(
            current?.title ?? widget.group.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: compact ? 18 : 24, fontWeight: FontWeight.w800, color: const Color(0xff111827)),
          ),
        ),
        if (showToggle) ...[
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: () => setState(() => _showSource = !_showSource),
            icon: Icon(_showSource ? Icons.bar_chart : Icons.code, size: 18),
            label: Text(_showSource ? '查看图表' : '查看源码'),
          ),
        ],
      ],
    );
  }

  Widget _buildChartContainer(BuildContext context) {
    final current = widget.item;
    return SizedBox(
      width: double.infinity,
      child: current == null
          ? const Center(child: Text('暂无示例'))
          : current.builder?.call(context) ?? Chart(current.option!),
    );
  }

  Widget _buildSourceCode(String sourceCode) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xfff8fafc),
        border: Border.all(color: const Color(0xffe5e8ef)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ExampleSourceView(sourceCode: sourceCode, title: widget.item?.title, key: ObjectKey(widget.item)),
    );
  }
}
