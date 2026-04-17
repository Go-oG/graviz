import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:val_highlight/languages/dart.dart';
import 'package:val_highlight_flutter/val_highlight_flutter.dart' show CodeView;

import '../model/example_source.dart';

class ExampleSourceView extends StatefulWidget {
  final String sourceCode;
  final String? title;

  const ExampleSourceView({super.key, required this.sourceCode, this.title});

  @override
  State<ExampleSourceView> createState() => _ExampleSourceViewState();
}

class _ExampleSourceViewState extends State<ExampleSourceView> {
  late String _source;

  @override
  void initState() {
    super.initState();
    _source = formatExampleSource(widget.sourceCode, title: widget.title);
  }

  @override
  void didUpdateWidget(covariant ExampleSourceView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sourceCode != widget.sourceCode || oldWidget.title != widget.title) {
      _source = formatExampleSource(widget.sourceCode, title: widget.title);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, right: 8),
          child: Row(
            children: [
              const Expanded(
                child: Text('示例源码 · Dart', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
              IconButton(
                tooltip: '复制源码',
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () => Clipboard.setData(ClipboardData(text: _source)),
              ),
            ],
          ),
        ),
        Expanded(
          child: CodeView(
            _source,
            language: dartLanguage,
            lineNumbers: true,
            // 始终使用按行列表，保留纵向滚动并限制长源码布局开销
            virtualizeAbove: 0,
            textStyle: const TextStyle(fontFamily: 'monospace', fontSize: 13, height: 1.6),
            padding: const EdgeInsets.all(16),
          ),
        ),
      ],
    );
  }
}
