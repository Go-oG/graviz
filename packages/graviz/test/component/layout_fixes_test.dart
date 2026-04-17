import 'dart:ui';

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

class _TestContext extends Fake implements Context {
  @override
  void dispose() {}
}

class _FixedNode extends ViewNode {
  final Size naturalSize;

  _FixedNode(super.context, this.naturalSize);

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    final w = widthSpec.mode.isExactly
        ? widthSpec.size
        : (widthSpec.mode.isAtMost ? naturalSize.width.clamp(0.0, widthSpec.size) : naturalSize.width);
    final h = heightSpec.mode.isExactly
        ? heightSpec.size
        : (heightSpec.mode.isAtMost ? naturalSize.height.clamp(0.0, heightSpec.size) : naturalSize.height);
    return Size(w, h);
  }
}

void main() {
  group('FrameLayout & LinearLayout 修复验证', () {
    test('FrameLayout 单个 match 子项在 atMost 下正确二次测量，不对称边距居中不溢出', () {
      final ctx = _TestContext();
      addTearDown(ctx.dispose);

      final frame = FrameLayout(ctx);
      final bg = ViewNode(ctx);
      final content = _FixedNode(ctx, const Size(120, 80));
      frame.addViewInner(bg, relayout: false, layoutParams: FrameLayoutParams.match());
      frame.addViewInner(content, relayout: false, layoutParams: FrameLayoutParams.wrap());

      frame.measure(LayoutReason.firstLayout, const MeasureSpec.atMost(300), const MeasureSpec.atMost(300));
      frame.layout(LayoutReason.firstLayout, 0, 0, frame.width, frame.height);
      expect(frame.size, const Size(120, 80));
      expect(bg.size, const Size(120, 80));

      // 不对称边距居中不应溢出右边界
      final centered = FrameLayout(ctx);
      final child = ViewNode(ctx);
      centered.addViewInner(
        child,
        relayout: false,
        layoutParams: FrameLayoutParams.match(leftMargin: 20, rightMargin: 0, gravity: Gravity.center),
      );
      centered.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(100), const MeasureSpec.exactly(60));
      centered.layout(LayoutReason.firstLayout, 0, 0, 100, 60);
      expect(child.width, 80);
      expect(child.left, 20);
      expect(child.right, 100);

      frame.dispose();
      centered.dispose();
    });

    test('LinearLayout 非 exactly 权重 0 尺寸不重复累加、极端权重不崩溃、alternativeMaxWidth 生效', () {
      final ctx = _TestContext();
      addTearDown(ctx.dispose);

      final ll = LinearLayout(ctx)..orientation = AxisDir.vertical;
      final c1 = _FixedNode(ctx, const Size(50, 60));
      final c2 = _FixedNode(ctx, const Size(50, 30));
      ll.addViewInner(
        c1,
        relayout: false,
        layoutParams: LinearLayoutParams(width: const SizeParams.wrap(), height: SizeParams.exactly(0), weight: 1),
      );
      ll.addViewInner(
        c2,
        relayout: false,
        layoutParams: LinearLayoutParams(width: const SizeParams.wrap(), height: SizeParams.exactly(0), weight: 2),
      );

      ll.measure(LayoutReason.firstLayout, const MeasureSpec.atMost(300), const MeasureSpec.atMost(300));
      expect(c1.height, closeTo(30, 1e-6));
      expect(c2.height, closeTo(60, 1e-6));
      expect(ll.height, closeTo(90, 1e-6));

      // 极端浮点权重差不崩溃
      final extreme = LinearLayout(ctx)..orientation = AxisDir.vertical;
      final e1 = ViewNode(ctx);
      final e2 = ViewNode(ctx);
      extreme.addViewInner(
        e1,
        relayout: false,
        layoutParams: LinearLayoutParams(height: SizeParams.exactly(0), weight: 1.0),
      );
      extreme.addViewInner(
        e2,
        relayout: false,
        layoutParams: LinearLayoutParams(height: SizeParams.exactly(0), weight: 1e-17),
      );
      extreme.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(100), const MeasureSpec.exactly(100));
      expect(e1.height, closeTo(100, 1e-6));
      expect(e2.height, closeTo(0, 1e-6));

      // alternativeMaxWidth 在存在权重子项时不被丢弃
      final alt = LinearLayout(ctx)..orientation = AxisDir.vertical;
      final fixed = _FixedNode(ctx, const Size(100, 40));
      final weighted = _FixedNode(ctx, const Size(300, 40));
      alt.addViewInner(
        fixed,
        relayout: false,
        layoutParams: LinearLayoutParams(width: SizeParams.exactly(100), height: SizeParams.exactly(40)),
      );
      alt.addViewInner(
        weighted,
        relayout: false,
        layoutParams: LinearLayoutParams(width: const SizeParams.match(), height: SizeParams.exactly(0), weight: 1),
      );
      alt.measure(LayoutReason.firstLayout, const MeasureSpec.atMost(500), const MeasureSpec.exactly(200));
      expect(alt.width, 100);

      ll.dispose();
      extreme.dispose();
      alt.dispose();
    });
  });

  group('GridLayoutGroup / WrapLayout / WrapColumn / MeasureSize 修复验证', () {
    test('GridLayoutGroup 权重溢出不暴涨，动态修改 columnCount 不崩溃，hMargin 不为 NaN', () {
      final ctx = _TestContext();
      addTearDown(ctx.dispose);

      final grid = GridLayoutGroup(ctx)..columnCount = 2;
      final a = _FixedNode(ctx, const Size(150, 40));
      final b = _FixedNode(ctx, const Size(150, 40));
      grid.addViewInner(
        a,
        relayout: false,
        layoutParams: GridLayoutParams(columnSpec: GridSpec(weight: 1), width: const SizeParams.wrap(), height: const SizeParams.wrap()),
      );
      grid.addViewInner(
        b,
        relayout: false,
        layoutParams: GridLayoutParams(columnSpec: GridSpec(weight: 1), width: const SizeParams.wrap(), height: const SizeParams.wrap()),
      );
      grid.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(200), const MeasureSpec.exactly(100));
      grid.layout(LayoutReason.firstLayout, 0, 0, 200, 100);
      expect(a.width, lessThanOrEqualTo(150));
      expect(b.width, lessThanOrEqualTo(150));

      // 默认 GridLayoutParams hMargin/vMargin 不应为 NaN
      final lp = GridLayoutParams();
      expect(lp.hMargin, 0);
      expect(lp.vMargin, 0);

      // 自动排布 4 个子节点后动态缩减 columnCount 不抛 ArgumentError
      final dynamicGrid = GridLayoutGroup(ctx)..columnCount = 4;
      for (var i = 0; i < 4; i++) {
        dynamicGrid.addViewInner(_FixedNode(ctx, const Size(30, 30)), relayout: false);
      }
      dynamicGrid.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(200), const MeasureSpec.exactly(100));
      dynamicGrid.columnCount = 2;
      dynamicGrid.measure(LayoutReason.forceLayout, const MeasureSpec.exactly(200), const MeasureSpec.exactly(100));
      dynamicGrid.layout(LayoutReason.forceLayout, 0, 0, 200, 100);
      expect(dynamicGrid.childCount, 4);

      grid.dispose();
      dynamicGrid.dispose();
    });

    test('WrapLayout 支持 exactly 约束下换行、清空缓存及负 spacing 防护', () {
      final ctx = _TestContext();
      addTearDown(ctx.dispose);

      final wrap = WrapLayout(ctx)..spacing = -10;
      expect(wrap.spacing, 0);
      final c1 = _FixedNode(ctx, const Size(80, 20));
      final c2 = _FixedNode(ctx, const Size(80, 20));
      wrap.addViewInner(c1, relayout: false);
      wrap.addViewInner(c2, relayout: false);
      wrap.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(120), const MeasureSpec.atMost(200));
      wrap.layout(LayoutReason.firstLayout, 0, 0, 120, wrap.height);
      // 120px 宽放下 1 个 80px 子项后应换行到第二行
      expect(c2.top, 20);
      wrap.clearChildren();
      wrap.onLayout(LayoutReason.other, false, const Rect.fromLTWH(0, 0, 120, 40));
      wrap.dispose();
    });

    testWidgets('WrapColumn 兼容 LayoutBuilder 子项且不强行拉伸居中短文本', (tester) async {
      await tester.pumpWidget(
        fw.Directionality(
          textDirection: fw.TextDirection.ltr,
          child: fw.Align(
            alignment: fw.Alignment.topLeft,
            child: WrapColumn(
              minWidth: 200,
              maxWidth: 300,
              crossAxisAlignment: fw.CrossAxisAlignment.center,
              children: [
                const fw.SizedBox(key: fw.ValueKey('short'), width: 40, height: 20),
                fw.LayoutBuilder(
                  builder: (_, constraints) => const fw.SizedBox(width: 60, height: 20),
                ),
              ],
            ),
          ),
        ),
      );
      final boxRect = tester.getRect(find.byKey(const fw.ValueKey('short')));
      expect(boxRect.width, 40);
      expect(boxRect.left, 80); // (200 - 40) / 2
    });
  });
}
