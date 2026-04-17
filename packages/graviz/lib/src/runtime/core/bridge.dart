import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

final class ComponentBridge implements Disposable {
  GlobalKey rootKey;
  final FocusNode keyFocusNode;
  final ValueObs<ChartLayoutData> viewLayoutObs;
  final ValueObs<MouseCursor> cursorStyleObs;
  final BroadcastObs<Object> brushNotifier = BroadcastObs();

  ComponentBridge({
    required this.rootKey,
    required this.viewLayoutObs,
    required this.keyFocusNode,
    required this.cursorStyleObs,
  });

  @override
  void dispose() {
    brushNotifier.dispose();
  }
}

final class ChartLayoutData {
  final Size chartSize;
  final Size canvasSize;
  final Offset canvasOffset;

  ChartLayoutData({required this.chartSize, required this.canvasSize, required this.canvasOffset});
}
