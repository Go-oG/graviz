import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:go_router/go_router.dart';
import 'package:graviz/graviz.dart';

import '../utils.dart';

class DetailPage extends StatelessWidget {
  final ChartOption option;
  final WidgetBuilder? builder;
  final String title;
  final String groupTitle;

  const DetailPage({
    super.key,
    required this.option,
    this.builder,
    required this.title,
    required this.groupTitle,
  });

  @override
  Widget build(BuildContext context) {
    final compact = isCompact(MediaQuery.of(context).size.width);
    final pad = isMobile(MediaQuery.of(context).size.width) ? 10.0 : 28.0;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(pad, compact ? 12 : 24, pad, pad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context, compact),
              SizedBox(height: compact ? 12 : 18),
              Expanded(child: _buildChartContainer(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool compact) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 18 : 24,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xff111827),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                groupTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Color(0xff667085)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChartContainer(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xffe5e8ef)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: builder?.call(context) ?? Chart(option),
    );
  }
}
