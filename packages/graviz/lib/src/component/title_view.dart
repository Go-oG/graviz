import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

class ChildTitleView extends StatelessWidget {
  final ChartOption option;

  const ChildTitleView(this.option, {super.key});

  @override
  Widget build(BuildContext context) {
    final title = option.title;
    if (title == null || !title.show) {
      return const SizedBox.shrink();
    }

    final showMain = title.text.isNotEmpty && title.textStyle.show;
    final showSub = title.subText.isNotEmpty && title.subTextStyle.show;
    if (!showMain && !showSub) {
      return const SizedBox.shrink();
    }

    final children = <Widget>[];
    if (showMain) {
      children.add(_buildText(title.text, title.textStyle));
    }
    if (showMain && showSub && title.gap > 0) {
      children.add(SizedBox(height: title.gap));
    }
    if (showSub) {
      children.add(_buildText(title.subText, title.subTextStyle));
    }

    final crossAlign = switch (title.textAlign) {
      Align.start => CrossAxisAlignment.start,
      Align.end => CrossAxisAlignment.end,
      Align.center => CrossAxisAlignment.center,
    };

    return Container(
      padding: title.padding,
      decoration: title.decoration,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAlign,
        children: children,
      ),
    );
  }

  Widget _buildText(String text, LabelStyle style) {
    return Text(
      text,
      style: style.textStyle,
      maxLines: style.maxLines,
      overflow: style.overFlow,
      textAlign: style.textAlign,
      textScaler: style.textScale != 1 ? TextScaler.linear(style.textScale) : null,
    );
  }
}
