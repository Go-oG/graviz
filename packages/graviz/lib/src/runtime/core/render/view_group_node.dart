import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

/// ViewGroup
class ViewGroupNode extends ViewNode implements ViewParent {
  ViewGroupNode(super.context);

  @protected
  final SortedList<ViewNode> _children = SortedList((a, b) => a.zIndex.compareTo(b.zIndex));
  final List<ViewNode> _childrenInLayoutOrder = [];

  Iterable<ViewNode> get children => _children;

  /// 允许时间组合仅测量和布局当前需要的子树
  @protected
  Iterable<ViewNode> get layoutChildren => _childrenInLayoutOrder;

  @internal
  ViewNode layoutChildAt(int index) => _childrenInLayoutOrder[index];

  @override
  ViewParent? getParent() => mParent;

  @override
  void onCreated() {
    super.onCreated();
    for (var c in _children) {
      if (!c.isCreated) {
        c.created(attachInfo);
      }
    }
  }

  @override
  void themeChange(ChartTheme oldTheme, ChartTheme newTheme) {
    super.themeChange(oldTheme, newTheme);
    for (var c in _children) {
      c.themeChange(oldTheme, newTheme);
    }
  }

  @override
  void memoryPressure() {
    super.memoryPressure();
    for (var c in _children) {
      c.memoryPressure();
    }
  }

  @override
  void onGlobalOffsetChanged(Offset delta) {
    for (final c in _children) {
      c.propagateGlobalOffset(delta);
    }
  }

  @override
  void propagateGlobalOffset(Offset delta) {
    super.propagateGlobalOffset(delta);
    for (final c in _children) {
      c.propagateGlobalOffset(delta);
    }
  }

  @override
  void dispose() {
    if (_children.isNotEmpty) {
      final oldChildren = _children.toList(growable: false);
      _children.clear();
      _childrenInLayoutOrder.clear();
      for (final c in oldChildren) {
        c.dispose();
        c.parent = null;
      }
    }
    super.dispose();
  }

  ///=========布局测量相关============
  ///(模拟FrameLayout)
  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    final widthNotExact = widthSpec.mode != SpecMode.exactly;
    final heightNotExact = heightSpec.mode != SpecMode.exactly;
    List<ViewNode>? matchParentChildren;
    double maxHeight = 0;
    double maxWidth = 0;
    for (var child in layoutChildren) {
      measureChildWithMargins(reason, child, widthSpec, 0, heightSpec, 0);
      final lp = child.layoutParams;
      maxWidth = max(maxWidth, child.width + lp.hMargin);
      maxHeight = max(maxHeight, child.height + lp.vMargin);
      if ((widthNotExact && lp.width.isMatch) || (heightNotExact && lp.height.isMatch)) {
        (matchParentChildren ??= []).add(child);
      }
    }

    final hPadding = layoutParams.hPadding;
    final vPadding = layoutParams.vPadding;
    final measuredWidth = resolveSize(maxWidth + hPadding, widthSpec);
    final measuredHeight = resolveSize(maxHeight + vPadding, heightSpec);

    if (matchParentChildren != null && matchParentChildren.isNotEmpty) {
      for (var child in matchParentChildren) {
        final lp = child.layoutParams;
        final MeasureSpec childWidthMeasureSpec;
        if (lp.width.isMatch) {
          final ww = max(0.0, measuredWidth - hPadding - lp.hMargin);
          childWidthMeasureSpec = MeasureSpec.exactly(ww);
        } else {
          childWidthMeasureSpec = getChildMeasureSpec(widthSpec, lp.width, padding: hPadding + lp.hMargin);
        }

        final MeasureSpec childHeightMeasureSpec;
        if (lp.height.isMatch) {
          final hh = max(0.0, measuredHeight - vPadding - lp.vMargin);
          childHeightMeasureSpec = MeasureSpec.exactly(hh);
        } else {
          childHeightMeasureSpec = getChildMeasureSpec(heightSpec, lp.height, padding: vPadding + lp.vMargin);
        }
        child.measure(reason, childWidthMeasureSpec, childHeightMeasureSpec);
      }
    }

    return Size(measuredWidth, measuredHeight);
  }

  double resolveSize(double desiredSize, MeasureSpec spec) {
    final safeDesired = desiredSize.isNaN || desiredSize < 0 ? 0.0 : desiredSize;
    if (spec.mode == SpecMode.exactly) {
      return spec.size;
    }
    if (spec.mode == SpecMode.atMost) {
      return min(safeDesired, spec.size);
    }
    return safeDesired;
  }

  void measureChildWithMargins(
    LayoutReason reason,
    ViewNode child,
    MeasureSpec parentWidthMeasureSpec,
    double widthUsed,
    MeasureSpec parentHeightMeasureSpec,
    double heightUsed,
  ) {
    final LayoutParams lp = child.layoutParams;
    final childWidthMeasureSpec = getChildMeasureSpec(
      parentWidthMeasureSpec,
      lp.width,
      padding: layoutParams.hPadding + lp.hMargin + widthUsed,
    );
    final childHeightMeasureSpec = getChildMeasureSpec(
      parentHeightMeasureSpec,
      lp.height,
      padding: layoutParams.vPadding + lp.vMargin + heightUsed,
    );
    child.measure(reason, childWidthMeasureSpec, childHeightMeasureSpec);
  }

  void measureChildNotMargins(
    LayoutReason reason,
    ViewNode child,
    MeasureSpec parentWidthMeasureSpec,
    double widthUsed,
    MeasureSpec parentHeightMeasureSpec,
    double heightUsed,
  ) {
    final LayoutParams lp = child.layoutParams;
    final childWidthMeasureSpec = getChildMeasureSpec(
      parentWidthMeasureSpec,
      lp.width,
      padding: layoutParams.hPadding + widthUsed,
    );
    final childHeightMeasureSpec = getChildMeasureSpec(
      parentHeightMeasureSpec,
      lp.height,
      padding: layoutParams.vPadding + heightUsed,
    );
    child.measure(reason, childWidthMeasureSpec, childHeightMeasureSpec);
  }

  ///依据父类的spec 和子类的测量模式以及padding生成 孩子的测量规则
  MeasureSpec getChildMeasureSpec(MeasureSpec spec, SizeParams childDimension, {double padding = 0}) {
    final specMode = spec.mode;
    final double canUseSize = max(0.0, spec.size - padding);

    final childSize = childDimension.convert(canUseSize);

    if (specMode == SpecMode.exactly) {
      if (childDimension.isExactly) {
        return MeasureSpec.exactly(childSize);
      } else if (childDimension.isMatch) {
        return MeasureSpec.exactly(canUseSize);
      }
      return MeasureSpec.atMost(canUseSize);
    }
    if (specMode == SpecMode.atMost) {
      if (childDimension.isExactly) {
        return MeasureSpec.exactly(childSize);
      }
      if (childDimension.isMatch) {
        return MeasureSpec.atMost(canUseSize);
      }
      return MeasureSpec.atMost(canUseSize);
    }
    if (specMode == SpecMode.unLimit) {
      if (childDimension.isExactly) {
        return MeasureSpec.exactly(childSize);
      }
      if (childDimension.isMatch) {
        return MeasureSpec.unLimit(useZeroWhenMeasureSpecModeIsUnLimit ? 0 : canUseSize);
      }
      if (childDimension.isWrap) {
        return MeasureSpec.unLimit(useZeroWhenMeasureSpecModeIsUnLimit ? 0 : canUseSize);
      }
    }
    throw const IllegalStatusError("unknown status error");
  }

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    final parentLeft = layoutParams.leftPadding;
    final parentRight = width - layoutParams.rightPadding;
    final parentTop = layoutParams.topPadding;
    final parentBottom = height - layoutParams.bottomPadding;

    for (var child in layoutChildren) {
      final lp = child.layoutParams;
      final childWidth = child.width;
      final childHeight = child.height;
      final double childLeft;
      final double childTop;
      final gravity = lp.gravity;
      if (gravity.x == 0) {
        childLeft = parentLeft + (parentRight - parentLeft - childWidth + lp.leftMargin - lp.rightMargin) / 2;
      } else if (gravity.x == 1) {
        childLeft = parentRight - childWidth - lp.rightMargin;
      } else {
        childLeft = parentLeft + lp.leftMargin;
      }

      if (gravity.y == -1) {
        childTop = parentTop + lp.topMargin;
      } else if (gravity.y == 0) {
        childTop = parentTop + (parentBottom - parentTop - childHeight + lp.topMargin - lp.bottomMargin) / 2;
      } else if (gravity.y == 1) {
        childTop = parentBottom - childHeight - lp.bottomMargin;
      } else {
        childTop = parentTop + lp.topMargin;
      }

      child.layout(reason, childLeft, childTop, childLeft + childWidth, childTop + childHeight);
    }
  }

  ///====================绘制相关============================================
  @override
  void dispatchDraw(Canvas2 canvas) {
    for (var child in _children) {
      drawChild(child, canvas);
    }
  }

  void drawChild(ViewNode child, Canvas2 canvas) => child.draw(canvas);

  bool get _ancestorTracksChildDirtyRegions {
    var p = mParent;
    while (p is RenderNode) {
      final node = p as RenderNode;
      if (node.tracksChildDirtyRegions) {
        return true;
      }
      p = node.mParent;
    }
    return false;
  }

  Rect _transformChildRectToSelf(RenderNode child, Rect rect) {
    var transformed = rect;
    if (child.scrollX != 0 || child.scrollY != 0) {
      transformed = transformed.translate(-child.scrollX, -child.scrollY);
    }
    final childTransform = child.transform;
    if (childTransform != null && !childTransform.isIdentity()) {
      transformed = MatrixUtils.transformRect(childTransform, transformed);
    }
    if (child.left != 0 || child.top != 0) {
      transformed = transformed.translate(child.left, child.top);
    }
    return transformed;
  }

  @override
  void repaintChild(RenderNode child, List<Rect>? childDirtyList) {
    final trackSelf = tracksChildDirtyRegions;
    final trackAncestor = _ancestorTracksChildDirtyRegions;
    if (!trackSelf && !trackAncestor) {
      if (mRState.order >= RenderState.dirty.order) {
        mRState = RenderState.dirty;
      }
      mParent?.repaintChild(this, null);
      return;
    }
    if (childDirtyList == null || childDirtyList.isEmpty) {
      if (!child.hasSize) {
        if (trackSelf) {
          if (hasSize) {
            markDirtyRegion(selfBox);
          } else if (mRState.order >= RenderState.dirty.order) {
            mRState = RenderState.dirty;
          }
        }
        mParent?.repaintChild(this, null);
        return;
      }
      final childTransform = child.transform;
      final box = (childTransform != null && !childTransform.isIdentity())
          ? MatrixUtils.transformRect(childTransform, child.selfBox).translate(child.left, child.top)
          : child.bounds;
      if (trackSelf) {
        markDirtyRegion(box);
      } else if (mRState.order >= RenderState.dirty.order) {
        mRState = RenderState.dirty;
      }
      mParent?.repaintChild(this, trackAncestor ? [box] : null);
    } else {
      final childTransform = child.transform;
      final hasTransform = childTransform != null && !childTransform.isIdentity();
      final dx = child.left - child.scrollX;
      final dy = child.top - child.scrollY;
      final List<Rect> list;
      if (!hasTransform && dx == 0 && dy == 0) {
        list = childDirtyList;
      } else if (!hasTransform) {
        list = List<Rect>.generate(
          childDirtyList.length,
          (i) => childDirtyList[i].translate(dx, dy),
          growable: false,
        );
      } else {
        list = List<Rect>.generate(
          childDirtyList.length,
          (i) => _transformChildRectToSelf(child, childDirtyList[i]),
          growable: false,
        );
      }
      if (trackSelf) {
        markDirtyRegions(list);
      } else if (mRState.order >= RenderState.dirty.order) {
        mRState = RenderState.dirty;
      }
      mParent?.repaintChild(this, trackAncestor ? list : null);
    }
  }

  ///========================管理子View相关方法=======================
  void addView(ViewNode view, {LayoutParams? layoutParams}) =>
      addViewInner(view, relayout: true, layoutParams: layoutParams);

  void addViews(Iterable<ViewNode> views) {
    bool added = false;
    for (var c in views) {
      addViewInner(c, relayout: false);
      added = true;
    }
    if (added) {
      requestLayout(LayoutReason.childMounted);
    }
  }

  @internal
  void addViewInner(ViewNode child, {bool relayout = true, LayoutParams? layoutParams}) {
    final oldParent = child.parent;
    if (identical(oldParent, this) && containsChild(child)) {
      if (layoutParams != null) {
        child.layoutParams = generateLayoutParams(layoutParams);
      }
      if (relayout) {
        requestLayout(LayoutReason.childMounted);
      }
      return;
    }
    if (oldParent != null && !identical(oldParent, this)) {
      logW(
        "The child(${child.runtimeType}) already has a parent(${oldParent.runtimeType}). Detaching from previous parent automatically.",
      );
      if (oldParent is ViewGroupNode) {
        oldParent.removeView(child, relayout: false);
      } else {
        child.parent = null;
      }
    }
    var lp = layoutParams ?? child.layoutParams;
    lp = generateLayoutParams(lp);
    child.layoutParams = lp;
    child.parent = this;
    _children.add(child);
    _childrenInLayoutOrder.add(child);
    if (isCreated && !child.isCreated) {
      child.created(attachInfo);
    }

    if (relayout) {
      requestLayout(LayoutReason.childMounted);
    }
  }

  @internal
  void onChildZIndexChanged(ViewNode child, int oldZIndex, int newZIndex) {
    bool removed = false;
    _children.removeWhere((e) {
      if (identical(e, child)) {
        removed = true;
        return true;
      }
      return false;
    });
    if (!removed) {
      return;
    }
    _children.add(child);
    if (hasSize) {
      repaint(dirty: [selfBox]);
    }
  }

  @protected
  LayoutParams generateLayoutParams(LayoutParams layoutParams) {
    return layoutParams;
  }

  void removeView(ViewNode view, {bool relayout = true}) {
    bool removed = false;
    _children.removeWhere((e) {
      if (identical(e, view)) {
        removed = true;
        return true;
      }
      return false;
    });
    if (removed) {
      _childrenInLayoutOrder.removeWhere((child) => identical(child, view));
      view.parent = null;
      if (relayout) {
        requestLayout(LayoutReason.childRemoved);
      }
    }
  }

  void removeAllViews({bool relayout = true}) {
    if (_children.isEmpty) {
      return;
    }
    for (var item in _children) {
      item.parent = null;
    }
    _children.clear();
    _childrenInLayoutOrder.clear();
    if (relayout) {
      requestLayout(LayoutReason.childRemoved);
    }
  }

  ViewNode childAt(int index) => _children[index];

  int get childCount => _children.length;

  bool get hasChild => _children.isNotEmpty;

  ViewNode get firstChild => _children.first;

  ViewNode get lastChild => _children.last;

  bool containsChild(ViewNode view) {
    for (var element in _children) {
      if (identical(element, view)) {
        return true;
      }
    }
    return false;
  }

  void clearChildren() {
    removeAllViews(relayout: false);
  }
}

abstract interface class ViewParent {
  ViewParent? getParent();

  void requestLayout(LayoutReason reason);

  void repaintChild(RenderNode child, List<Rect>? childDirtyList);
}
