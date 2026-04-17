import 'dart:ui';

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  final mark = _FakeMark();
  final xBinding = ScaleBinding(
    mark: mark,
    encoder: const NoneEncoder(dim: Dim.x),
  );
  final yBinding = ScaleBinding(
    mark: mark,
    encoder: const NoneEncoder(dim: Dim.y),
  );

  test('Polar 默认保持角度和半径映射', () {
    final view = PolarCoordView(_FakeContext(), Polar())..radius = const CoordRadius(0, 100);

    expect(view.visualAxisOf(AxisDim.x), AxisDim.angle);
    expect(view.visualAxisOf(AxisDim.y), AxisDim.radius);
    final point = view.pixelPosOf(xBinding, const Normalized(0.25), yBinding, const Normalized(0.5), transform: false);
    expect(point.dx, closeTo(50, kAccuracy));
    expect(point.dy, closeTo(0, kAccuracy));
  });

  test('Polar transposed 交换角度和半径映射', () {
    final view = PolarCoordView(_FakeContext(), Polar(transposed: true))..radius = const CoordRadius(0, 100);

    expect(view.visualAxisOf(AxisDim.x), AxisDim.radius);
    expect(view.visualAxisOf(AxisDim.y), AxisDim.angle);
    final point = view.pixelPosOf(xBinding, const Normalized(0.25), yBinding, const Normalized(0.5), transform: false);
    expect(point.dx, closeTo(0, kAccuracy));
    expect(point.dy, closeTo(25, kAccuracy));

    final copied = view.coord.copyWith(id: 'copied') as Polar;
    expect(copied.transposed, true);
  });

  test('Polar可见内容使用投影后的笛卡尔像素范围', () {
    final view = PolarCoordView(_FakeContext(), Polar());

    view.layout(LayoutReason.firstLayout, 0, 0, 400, 300);

    expect(view.viewport, isA<ProjectedCoordViewport>());
    expect(view.visibleContentRect, Offset.zero & view.windowBox.size);
    expect(view.visibleContentRect.contains(const Offset(200, 100)), true);
    expect(view.contentToView(const Offset(200, 100)), const Offset(200, 100));
    expect(view.viewToContent(const Offset(200, 100)), const Offset(200, 100));
    expect(
      view.transformContentDirtyRect(const Rect.fromLTRB(180, 80, 220, 120)),
      const Rect.fromLTRB(180, 80, 220, 120),
    );
  });

  test('Theta 默认转置并允许显式关闭', () {
    final view = ThetaCoordView(_FakeContext(), Theta());
    final normalView = ThetaCoordView(_FakeContext(), Theta(transposed: false));

    expect(view.coord.transposed, true);
    expect(normalView.coord.transposed, false);
    expect((view.coord.copyWith(id: 'copied') as Theta).transposed, true);
    expect(view.onBuildAxisView(xBinding), isA<RadiusAxisView>());
    expect(view.onBuildAxisView(yBinding), isA<AngleAxisView>());
    expect(view.resolveNormalizedRange(xBinding, const Normalized(0.2), const Normalized(0.4)), NormalizedRange.full);
    expect(
      view.resolveNormalizedRange(yBinding, const Normalized(0.2), const Normalized(0.4)),
      const NormalizedRange(Normalized(0.2), Normalized(0.4)),
    );
    expect(
      normalView.resolveNormalizedRange(yBinding, const Normalized(0.2), const Normalized(0.4)),
      NormalizedRange.full,
    );
  });

  testWidgets('Polar transposed 按角度和半径方向构建坐标轴', (tester) async {
    final controller = ChartController();
    final option = ChartOption(
      coord: [Polar(transposed: true)],
      marks: [
        PointMark<Map<String, Object>>(
          encoders: [
            Encoder.of(dim: Dim.x, fieldName: 'radius', accessor: (row, _) => row['radius']),
            Encoder.of(dim: Dim.y, fieldName: 'angle', accessor: (row, _) => row['angle']),
          ],
          dataProvider: ConstDataProvider([
            {'radius': 10, 'angle': 20},
            {'radius': 20, 'angle': 40},
          ]),
        ),
      ],
      interactions: const [],
    );

    await tester.pumpWidget(
      fw.Directionality(
        textDirection: fw.TextDirection.ltr,
        child: fw.SizedBox(width: 400, height: 300, child: Chart(option, controller: controller)),
      ),
    );
    await tester.pump();

    final coord = controller.context!.viewManager.coordView!;
    final logicalX = coord.axisViewList.singleWhere((axis) => axis.encoder.dim.isX);
    final logicalY = coord.axisViewList.singleWhere((axis) => axis.encoder.dim.isY);
    expect(logicalX, isA<RadiusAxisView>());
    expect(logicalY, isA<AngleAxisView>());
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('Theta 扇区的瓦片裁剪覆盖整个圆盘', (tester) async {
    final controller = ChartController();
    final option = ChartOption(
      coord: [Theta()],
      marks: [
        IntervalMark<Map<String, Object>>(
          encoders: [
            Encoder.of(dim: Dim.x, fieldName: 'ring', accessor: (row, _) => row['ring']),
            Encoder.of(dim: Dim.y, fieldName: 'value', accessor: (row, _) => row['value']),
          ],
          dataProvider: ConstDataProvider([
            {'ring': 'all', 'value': 10},
          ]),
        ),
      ],
      interactions: const [],
    );

    await tester.pumpWidget(
      fw.Directionality(
        textDirection: fw.TextDirection.ltr,
        child: fw.SizedBox(width: 400, height: 300, child: Chart(option, controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    final markView = controller.context!.viewManager.markViewMap.values.single;
    final element = markView.getAllElements().whereType<MarkElement>().single;
    expect(element.shape, isA<ArcShape>());
    expect(element.boundary.asRect.isEmpty, false);

    final plot = markView.coord.windowBox;
    final recorder = PictureRecorder();
    final canvas = _UnderreportedClipCanvas(
      Canvas(recorder),
      Rect.fromLTWH(12, 0, plot.width - 12, plot.height - 10),
    );
    markView.draw(canvas);
    recorder.endRecording().dispose();

    final tileClip = canvas.lastClip!;
    expect(tileClip.left, lessThanOrEqualTo(plot.left));
    expect(tileClip.top, lessThanOrEqualTo(plot.top));
    expect(tileClip.right, greaterThanOrEqualTo(plot.right));
    expect(tileClip.bottom, greaterThanOrEqualTo(plot.bottom));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('Theta 仅角度维度时使用完整坐标半径', (tester) async {
    final controller = ChartController();
    final option = ChartOption(
      coord: [Theta(innerRadius: const Num.percent(0.25))],
      marks: [
        IntervalMark<Map<String, Object>>(
          encoders: [Encoder.of(dim: Dim.y, fieldName: 'value', accessor: (row, _) => row['value'])],
          dataProvider: ConstDataProvider([
            {'value': 10},
          ]),
        ),
      ],
      interactions: const [],
    );

    await tester.pumpWidget(
      fw.Directionality(
        textDirection: fw.TextDirection.ltr,
        child: fw.SizedBox(width: 400, height: 300, child: Chart(option, controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    final coord = controller.context!.viewManager.coordView! as ThetaCoordView;
    final markView = controller.context!.viewManager.markViewMap.values.single;
    final element = markView.getAllElements().whereType<MarkElement>().single;
    final attr = element.attr as NormalizedArcAttr;
    final shape = element.shape as ArcShape;
    expect(attr.innerRadius, Normalized.zero);
    expect(attr.outerRadius, Normalized.one);
    expect(shape.innerRadius, coord.radius.inner);
    expect(shape.outRadius, coord.radius.outer);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });
}

final class _FakeContext extends Fake implements Context {}

final class _FakeMark extends Fake implements Mark<dynamic> {}

final class _UnderreportedClipCanvas extends Canvas2 {
  final Rect reportedClip;
  Rect? lastClip;

  _UnderreportedClipCanvas(Canvas canvas, this.reportedClip) : super.from(() {}, canvas);

  @override
  Rect getLocalClipBounds() => reportedClip;

  @override
  void clipRect(Rect rect, {ClipOp clipOp = ClipOp.intersect, bool doAntiAlias = true}) {
    final transform = getTransform();
    lastClip = rect.shift(Offset(transform[12], transform[13]));
    super.clipRect(rect, clipOp: clipOp, doAntiAlias: doAntiAlias);
  }
}
