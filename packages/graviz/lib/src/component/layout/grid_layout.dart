import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

class GridLayoutGroup extends ViewGroupNode {
  static const int undefined = -0x80000000;
  static const double _maxSize = 1000000;

  static const int alignBounds = 0;
  static const int alignMargins = 1;
  static const double undefinedMargin = double.nan;

  static const undefinedAlignment = GridAligns.undefined;

  static const alignTop = GridAligns.top;
  static const alignBottom = GridAligns.bottom;
  static const alignLeft = GridAligns.left;
  static const alignRight = GridAligns.right;
  static const alignStart = GridAligns.start;
  static const alignEnd = GridAligns.end;
  static const alignCenter = GridAligns.center;
  static const alignFill = GridAligns.fill;

  late final _GridAxis _hAxis;
  late final _GridAxis _vAxis;

  AxisDir _orientation = AxisDir.horizontal;
  bool _useDefaultMargins = false;
  int _alignmentMode = alignMargins;
  double _defaultGap = 0;
  bool _layoutParamsValid = false;
  int? _lastLayoutParamsHashCode;

  GridLayoutGroup(super.context) {
    _hAxis = _GridAxis(this, true);
    _vAxis = _GridAxis(this, false);
  }

  AxisDir get orientation => _orientation;

  set orientation(AxisDir value) {
    if (_orientation == value) {
      return;
    }
    _orientation = value;
    _invalidateStructure();
    requestLayout(LayoutReason.other);
  }

  int get rowCount => _vAxis.count;

  set rowCount(int value) {
    _vAxis.count = value;
    _invalidateStructure();
    requestLayout(LayoutReason.other);
  }

  int get columnCount => _hAxis.count;

  set columnCount(int value) {
    _hAxis.count = value;
    _invalidateStructure();
    requestLayout(LayoutReason.other);
  }

  bool get useDefaultMargins => _useDefaultMargins;

  set useDefaultMargins(bool value) {
    if (_useDefaultMargins == value) {
      return;
    }
    _useDefaultMargins = value;
    _invalidateValues();
    requestLayout(LayoutReason.other);
  }

  int get alignmentMode => _alignmentMode;

  set alignmentMode(int value) {
    if (value != alignBounds && value != alignMargins) {
      throw ArgumentError('alignmentMode must be alignBounds or alignMargins');
    }
    if (_alignmentMode == value) {
      return;
    }
    _alignmentMode = value;
    _invalidateValues();
    requestLayout(LayoutReason.other);
  }

  double get defaultGap => _defaultGap;

  set defaultGap(double value) {
    if (_defaultGap == value) {
      return;
    }
    _defaultGap = value;
    _invalidateValues();
    requestLayout(LayoutReason.other);
  }

  bool get rowPreserved => _vAxis.orderPreserved;

  set rowPreserved(bool value) {
    if (_vAxis.orderPreserved == value) {
      return;
    }
    _vAxis.orderPreserved = value;
    _invalidateStructure();
    requestLayout(LayoutReason.other);
  }

  bool get columnPreserved => _hAxis.orderPreserved;

  set columnPreserved(bool value) {
    if (_hAxis.orderPreserved == value) {
      return;
    }
    _hAxis.orderPreserved = value;
    _invalidateStructure();
    requestLayout(LayoutReason.other);
  }

  @override
  void addViewInner(ViewNode child, {bool relayout = true, LayoutParams? layoutParams}) {
    _invalidateStructure();
    super.addViewInner(child, relayout: relayout, layoutParams: layoutParams);
  }

  @override
  void removeView(ViewNode view, {bool relayout = true}) {
    _invalidateStructure();
    super.removeView(view, relayout: relayout);
  }

  @override
  void removeAllViews({bool relayout = true}) {
    _invalidateStructure();
    super.removeAllViews(relayout: relayout);
  }

  @override
  void clearChildren() {
    _invalidateStructure();
    super.clearChildren();
  }

  @override
  void requestLayout(LayoutReason reason) {
    _invalidateValues();
    super.requestLayout(reason);
  }

  @override
  LayoutParams generateLayoutParams(LayoutParams layoutParams) {
    if (layoutParams is GridLayoutParams) {
      return layoutParams;
    }
    return GridLayoutParams(
      width: layoutParams.width,
      height: layoutParams.height,
      weight: layoutParams.weight,
      gravity: layoutParams.gravity,
      rowSpec: _applyLegacyWeight(
        GridSpec(alignment: _alignmentFromGravity(layoutParams.gravity, false)),
        layoutParams.weight,
      ),
      columnSpec: _applyLegacyWeight(
        GridSpec(alignment: _alignmentFromGravity(layoutParams.gravity, true)),
        layoutParams.weight,
      ),
      leftMargin: layoutParams.leftMargin,
      topMargin: layoutParams.topMargin,
      rightMargin: layoutParams.rightMargin,
      bottomMargin: layoutParams.bottomMargin,
      leftPadding: layoutParams.leftPadding,
      topPadding: layoutParams.topPadding,
      rightPadding: layoutParams.rightPadding,
      bottomPadding: layoutParams.bottomPadding,
    );
  }

  @override
  void onChildZIndexChanged(ViewNode child, int oldZIndex, int newZIndex) {
    super.onChildZIndexChanged(child, oldZIndex, newZIndex);
    _invalidateStructure();
    requestLayout(LayoutReason.other);
  }

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    _consistencyCheck();
    _invalidateValues();

    final hPadding = layoutParams.hPadding;
    final vPadding = layoutParams.vPadding;
    final widthSpecSansPadding = _adjust(widthSpec, -hPadding);
    final heightSpecSansPadding = _adjust(heightSpec, -vPadding);

    _measureChildrenWithMargins(reason, widthSpecSansPadding, heightSpecSansPadding, true);

    final double widthSansPadding;
    final double heightSansPadding;
    if (_orientation == AxisDir.horizontal) {
      widthSansPadding = _hAxis.getMeasure(widthSpecSansPadding);
      _measureChildrenWithMargins(reason, widthSpecSansPadding, heightSpecSansPadding, false);
      heightSansPadding = _vAxis.getMeasure(heightSpecSansPadding);
    } else {
      heightSansPadding = _vAxis.getMeasure(heightSpecSansPadding);
      _measureChildrenWithMargins(reason, widthSpecSansPadding, heightSpecSansPadding, false);
      widthSansPadding = _hAxis.getMeasure(widthSpecSansPadding);
    }

    return Size(
      _resolveSize(widthSansPadding + hPadding, widthSpec),
      _resolveSize(heightSansPadding + vPadding, heightSpec),
    );
  }

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    _consistencyCheck();

    final targetWidth = width;
    final targetHeight = height;
    final paddingLeft = layoutParams.leftPadding;
    final paddingTop = layoutParams.topPadding;
    final paddingRight = layoutParams.rightPadding;
    final paddingBottom = layoutParams.bottomPadding;

    _hAxis.layout(targetWidth - paddingLeft - paddingRight);
    _vAxis.layout(targetHeight - paddingTop - paddingBottom);

    final hLocations = _hAxis.getLocations();
    final vLocations = _vAxis.getLocations();

    for (var i = 0; i < childCount; i++) {
      final child = layoutChildAt(i);
      final lp = _gridLayoutParams(child);
      final columnSpec = lp.columnSpec;
      final rowSpec = lp.rowSpec;
      final colSpan = columnSpec.span;
      final rowSpan = rowSpec.span;

      final x1 = hLocations[colSpan.min];
      final y1 = vLocations[rowSpan.min];
      final x2 = hLocations[colSpan.max];
      final y2 = vLocations[rowSpan.max];

      final cellWidth = x2 - x1;
      final cellHeight = y2 - y1;
      final childWidth = child.width;
      final childHeight = child.height;
      final hAlign = columnSpec.absoluteAlignment(true);
      final vAlign = rowSpec.absoluteAlignment(false);
      final boundsX = _hAxis.getGroupBounds().valueAt(i);
      final boundsY = _vAxis.getGroupBounds().valueAt(i);

      final gravityOffsetX = hAlign.getGravityOffset(child, cellWidth - boundsX.size(true));
      final gravityOffsetY = vAlign.getGravityOffset(child, cellHeight - boundsY.size(true));

      final leftMargin = _getMargin(child, true, true);
      final topMargin = _getMargin(child, false, true);
      final rightMargin = _getMargin(child, true, false);
      final bottomMargin = _getMargin(child, false, false);
      final sumMarginsX = leftMargin + rightMargin;
      final sumMarginsY = topMargin + bottomMargin;

      final alignmentOffsetX = boundsX.getOffset(child, hAlign, childWidth + sumMarginsX);
      final alignmentOffsetY = boundsY.getOffset(child, vAlign, childHeight + sumMarginsY);

      final measuredWidth = hAlign.getSizeInCell(child, childWidth, math.max(0.0, cellWidth - sumMarginsX));
      final measuredHeight = vAlign.getSizeInCell(child, childHeight, math.max(0.0, cellHeight - sumMarginsY));

      final dx = x1 + gravityOffsetX + alignmentOffsetX;
      final childLeft = paddingLeft + leftMargin + dx;
      final childTop = paddingTop + y1 + gravityOffsetY + alignmentOffsetY + topMargin;

      if (measuredWidth != child.width || measuredHeight != child.height) {
        child.measure(reason, MeasureSpec.exactly(measuredWidth), MeasureSpec.exactly(measuredHeight));
      }
      child.layout(reason, childLeft, childTop, childLeft + measuredWidth, childTop + measuredHeight);
    }
  }

  void _measureChildrenWithMargins(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec, bool firstPass) {
    for (var i = 0; i < childCount; i++) {
      final child = layoutChildAt(i);
      final lp = _gridLayoutParams(child);
      if (firstPass) {
        _measureChildWithMargins(reason, child, widthSpec, heightSpec, lp.width, lp.height);
        continue;
      }

      final horizontal = _orientation == AxisDir.horizontal;
      final spec = horizontal ? lp.columnSpec : lp.rowSpec;
      if (spec.absoluteAlignment(horizontal) != alignFill) {
        continue;
      }

      final span = spec.span;
      final axis = horizontal ? _hAxis : _vAxis;
      final locations = axis.getLocations();
      final cellSize = locations[span.max] - locations[span.min];
      final viewSize = math.max(0.0, cellSize - _getTotalMargin(child, horizontal));
      if (horizontal) {
        _measureChildWithMargins(reason, child, widthSpec, heightSpec, SizeParams.exactly(viewSize), lp.height);
      } else {
        _measureChildWithMargins(reason, child, widthSpec, heightSpec, lp.width, SizeParams.exactly(viewSize));
      }
    }
  }

  void _measureChildWithMargins(
    LayoutReason reason,
    ViewNode child,
    MeasureSpec parentWidthSpec,
    MeasureSpec parentHeightSpec,
    SizeParams childWidth,
    SizeParams childHeight,
  ) {
    final childWidthSpec = _childMeasureSpec(parentWidthSpec, _getTotalMargin(child, true), childWidth);
    final childHeightSpec = _childMeasureSpec(parentHeightSpec, _getTotalMargin(child, false), childHeight);
    child.measure(reason, childWidthSpec, childHeightSpec);
  }

  MeasureSpec _childMeasureSpec(MeasureSpec spec, double padding, SizeParams childDimension) {
    final size = math.max(0.0, spec.size - padding);
    if (spec.mode.isExactly) {
      if (childDimension.isExactly) {
        return MeasureSpec.exactly(childDimension.convert(size));
      }
      if (childDimension.isMatch) {
        return MeasureSpec.exactly(size);
      }
      return MeasureSpec.atMost(size);
    }
    if (spec.mode.isAtMost) {
      if (childDimension.isExactly) {
        return MeasureSpec.exactly(childDimension.convert(size));
      }
      return MeasureSpec.atMost(size);
    }
    if (childDimension.isExactly) {
      return MeasureSpec.exactly(childDimension.convert(size));
    }
    return MeasureSpec.unLimit(useZeroWhenMeasureSpecModeIsUnLimit ? 0 : size);
  }

  MeasureSpec _adjust(MeasureSpec spec, double delta) {
    final size = math.max(0.0, spec.size + delta);
    if (spec.mode.isExactly) {
      return MeasureSpec.exactly(size);
    }
    if (spec.mode.isAtMost) {
      return MeasureSpec.atMost(size);
    }
    return MeasureSpec.unLimit(size);
  }

  double _resolveSize(double desiredSize, MeasureSpec spec) {
    if (spec.mode.isExactly) {
      return spec.size;
    }
    if (spec.mode.isAtMost) {
      return math.min(desiredSize, spec.size);
    }
    return desiredSize;
  }

  double _getMeasurementIncludingMargin(ViewNode child, bool horizontal) {
    return (horizontal ? child.width : child.height) + _getTotalMargin(child, horizontal);
  }

  double _getTotalMargin(ViewNode child, bool horizontal) {
    return _getMargin(child, horizontal, true) + _getMargin(child, horizontal, false);
  }

  double _getMargin(ViewNode child, bool horizontal, bool leading) {
    if (_alignmentMode == alignMargins) {
      return _getMargin1(child, horizontal, leading);
    }
    final axis = horizontal ? _hAxis : _vAxis;
    final margins = leading ? axis.getLeadingMargins() : axis.getTrailingMargins();
    final lp = _gridLayoutParams(child);
    final spec = horizontal ? lp.columnSpec : lp.rowSpec;
    final index = leading ? spec.span.min : spec.span.max;
    return margins[index];
  }

  double _getMargin1(ViewNode child, bool horizontal, bool leading) {
    final lp = _gridLayoutParams(child);
    final margin = horizontal ? (leading ? lp.leftMargin : lp.rightMargin) : (leading ? lp.topMargin : lp.bottomMargin);
    if (!margin.isNaN) {
      return margin;
    }
    return _getDefaultMarginValue(child, lp, horizontal, leading);
  }

  double _getDefaultMarginValue(ViewNode child, GridLayoutParams lp, bool horizontal, bool leading) {
    if (!_useDefaultMargins) {
      return 0;
    }
    final spec = horizontal ? lp.columnSpec : lp.rowSpec;
    final axis = horizontal ? _hAxis : _vAxis;
    final span = spec.span;
    final isAtEdge = leading ? span.min == 0 : span.max == axis.count;
    return _getDefaultMargin(child, isAtEdge, horizontal, leading);
  }

  double _getDefaultMargin(ViewNode child, bool isAtEdge, bool horizontal, bool leading) {
    return _defaultGap / 2;
  }

  void _consistencyCheck() {
    if (!_layoutParamsValid) {
      _validateLayoutParams();
      _layoutParamsValid = true;
      _lastLayoutParamsHashCode = _computeLayoutParamsHashCode();
      return;
    }
    final hashCode = _computeLayoutParamsHashCode();
    if (_lastLayoutParamsHashCode == hashCode) {
      return;
    }
    _invalidateStructure();
    _validateLayoutParams();
    _layoutParamsValid = true;
    _lastLayoutParamsHashCode = _computeLayoutParamsHashCode();
  }

  int _computeLayoutParamsHashCode() {
    var result = childCount;
    for (var i = 0; i < childCount; i++) {
      result = 31 * result + _gridLayoutParams(layoutChildAt(i)).layoutHashCode;
    }
    return result;
  }

  void _validateLayoutParams() {
    final horizontal = _orientation == AxisDir.horizontal;
    final axis = horizontal ? _hAxis : _vAxis;
    final count = axis.definedCount != undefined ? axis.definedCount : 0;

    var major = 0;
    var minor = 0;
    final maxSizes = List<int>.filled(count, 0);

    for (var i = 0; i < childCount; i++) {
      final lp = _gridLayoutParams(layoutChildAt(i));
      _checkLayoutParams(lp, true);
      _checkLayoutParams(lp, false);

      final majorSpec = horizontal ? lp.rowSpec : lp.columnSpec;
      final majorRange = majorSpec.span;
      final majorWasDefined = majorSpec.startDefined;
      final majorSpan = majorRange.size;
      if (majorWasDefined) {
        major = majorRange.min;
      }

      final minorSpec = horizontal ? lp.columnSpec : lp.rowSpec;
      final minorRange = minorSpec.span;
      final minorWasDefined = minorSpec.startDefined;
      final minorSpan = _clip(minorRange, minorWasDefined, count);
      if (minorWasDefined) {
        minor = minorRange.min;
      }

      if (count != 0) {
        if (!majorWasDefined || !minorWasDefined) {
          while (!_fits(maxSizes, major, minor, minor + minorSpan)) {
            if (minorWasDefined) {
              major++;
            } else if (minor + minorSpan <= count) {
              minor++;
            } else {
              minor = 0;
              major++;
            }
          }
        }
        _procrusteanFill(maxSizes, minor, minor + minorSpan, major + majorSpan);
      }

      if (horizontal) {
        _setCellGroup(lp, major, majorSpan, minor, minorSpan);
      } else {
        _setCellGroup(lp, minor, minorSpan, major, majorSpan);
      }
      minor += minorSpan;
    }
  }

  void _checkLayoutParams(GridLayoutParams lp, bool horizontal) {
    final groupName = horizontal ? 'column' : 'row';
    final spec = horizontal ? lp.columnSpec : lp.rowSpec;
    final span = spec.span;
    if (span.size <= 0) {
      throw ArgumentError('$groupName span must be greater than zero');
    }
    if (span.min != undefined && span.min < 0) {
      throw ArgumentError('$groupName indices must be positive');
    }
    final axis = horizontal ? _hAxis : _vAxis;
    final count = axis.definedCount;
    if (count == undefined) {
      return;
    }
    if (spec.startDefined && span.max > count) {
      throw ArgumentError("$groupName indices (start + span) mustn't exceed the $groupName count");
    }
    if (span.size > count) {
      throw ArgumentError("$groupName span mustn't exceed the $groupName count");
    }
  }

  GridLayoutParams _gridLayoutParams(ViewNode child) {
    final lp = child.layoutParams;
    if (lp is GridLayoutParams) {
      return lp;
    }
    final generated = generateLayoutParams(lp) as GridLayoutParams;
    child.layoutParams = generated;
    return generated;
  }

  void _invalidateStructure() {
    _layoutParamsValid = false;
    _lastLayoutParamsHashCode = null;
    _hAxis.invalidateStructure();
    _vAxis.invalidateStructure();
    _invalidateValues();
  }

  void _invalidateValues() {
    _hAxis.invalidateValues();
    _vAxis.invalidateValues();
  }

  static GridAlign _alignmentFromGravity(Gravity gravity, bool horizontal) {
    final value = horizontal ? gravity.x : gravity.y;
    if (value == 0) {
      return alignCenter;
    }
    if (value == 1) {
      return horizontal ? alignEnd : alignBottom;
    }
    return horizontal ? alignStart : alignTop;
  }

  static GridSpec _applyLegacyWeight(GridSpec spec, double weight) {
    if (weight <= 0 || spec.weight != 0) {
      return spec;
    }
    return spec.copyWith(weight: weight);
  }

  static int _clip(GridInterval minorRange, bool minorWasDefined, int count) {
    final size = minorRange.size;
    if (count == 0) {
      return size;
    }
    final min = minorWasDefined ? math.min(minorRange.min, count) : 0;
    return math.min(size, count - min);
  }

  static bool _fits(List<int> values, int value, int start, int end) {
    if (end > values.length) {
      return false;
    }
    for (var i = start; i < end; i++) {
      if (values[i] > value) {
        return false;
      }
    }
    return true;
  }

  static void _procrusteanFill(List<int> values, int start, int end, int value) {
    final safeStart = math.min(start, values.length);
    final safeEnd = math.min(end, values.length);
    for (var i = safeStart; i < safeEnd; i++) {
      values[i] = value;
    }
  }

  static void _setCellGroup(GridLayoutParams lp, int row, int rowSpan, int column, int columnSpan) {
    lp._setRowSpecSpan(GridInterval(row, row + rowSpan));
    lp._setColumnSpecSpan(GridInterval(column, column + columnSpan));
  }
}

class GridLayoutParams extends LayoutParams {
  GridSpec rowSpec;
  GridSpec columnSpec;

  GridLayoutParams({
    SizeParams width = const SizeParams.wrap(),
    SizeParams height = const SizeParams.wrap(),
    double weight = -1,
    Gravity gravity = Gravity.leftTop,
    GridSpec rowSpec = GridSpec.undefined,
    GridSpec columnSpec = GridSpec.undefined,
    double leftMargin = GridLayoutGroup.undefinedMargin,
    double topMargin = GridLayoutGroup.undefinedMargin,
    double rightMargin = GridLayoutGroup.undefinedMargin,
    double bottomMargin = GridLayoutGroup.undefinedMargin,
    double leftPadding = 0,
    double topPadding = 0,
    double rightPadding = 0,
    double bottomPadding = 0,
  }) : rowSpec = _resolveSpec(rowSpec, gravity, weight, false),
       columnSpec = _resolveSpec(columnSpec, gravity, weight, true),
       super(
         width,
         height,
         weight: weight,
         gravity: gravity,
         leftMargin: leftMargin,
         topMargin: topMargin,
         rightMargin: rightMargin,
         bottomMargin: bottomMargin,
         leftPadding: leftPadding,
         topPadding: topPadding,
         rightPadding: rightPadding,
         bottomPadding: bottomPadding,
       );

  GridLayoutParams.match({
    double weight = -1,
    Gravity gravity = Gravity.leftTop,
    GridSpec rowSpec = GridSpec.undefined,
    GridSpec columnSpec = GridSpec.undefined,
    double leftMargin = GridLayoutGroup.undefinedMargin,
    double topMargin = GridLayoutGroup.undefinedMargin,
    double rightMargin = GridLayoutGroup.undefinedMargin,
    double bottomMargin = GridLayoutGroup.undefinedMargin,
    double leftPadding = 0,
    double topPadding = 0,
    double rightPadding = 0,
    double bottomPadding = 0,
  }) : this(
         width: const SizeParams.match(),
         height: const SizeParams.match(),
         weight: weight,
         gravity: gravity,
         rowSpec: rowSpec,
         columnSpec: columnSpec,
         leftMargin: leftMargin,
         topMargin: topMargin,
         rightMargin: rightMargin,
         bottomMargin: bottomMargin,
         leftPadding: leftPadding,
         topPadding: topPadding,
         rightPadding: rightPadding,
         bottomPadding: bottomPadding,
       );

  GridLayoutParams.wrap({
    double weight = -1,
    Gravity gravity = Gravity.leftTop,
    GridSpec rowSpec = GridSpec.undefined,
    GridSpec columnSpec = GridSpec.undefined,
    double leftMargin = GridLayoutGroup.undefinedMargin,
    double topMargin = GridLayoutGroup.undefinedMargin,
    double rightMargin = GridLayoutGroup.undefinedMargin,
    double bottomMargin = GridLayoutGroup.undefinedMargin,
    double leftPadding = 0,
    double topPadding = 0,
    double rightPadding = 0,
    double bottomPadding = 0,
  }) : this(
         width: const SizeParams.wrap(),
         height: const SizeParams.wrap(),
         weight: weight,
         gravity: gravity,
         rowSpec: rowSpec,
         columnSpec: columnSpec,
         leftMargin: leftMargin,
         topMargin: topMargin,
         rightMargin: rightMargin,
         bottomMargin: bottomMargin,
         leftPadding: leftPadding,
         topPadding: topPadding,
         rightPadding: rightPadding,
         bottomPadding: bottomPadding,
       );

  int get layoutHashCode => Object.hash(
    width,
    height,
    weight,
    gravity,
    rowSpec.layoutHashCode,
    columnSpec.layoutHashCode,
    leftMargin,
    topMargin,
    rightMargin,
    bottomMargin,
  );

  void setGravity(Gravity value) {
    gravity = value;
    rowSpec = rowSpec.copyWith(alignment: GridLayoutGroup._alignmentFromGravity(value, false));
    columnSpec = columnSpec.copyWith(alignment: GridLayoutGroup._alignmentFromGravity(value, true));
  }

  void _setRowSpecSpan(GridInterval span) {
    rowSpec = rowSpec._copyWriteSpan(span);
  }

  void _setColumnSpecSpan(GridInterval span) {
    columnSpec = columnSpec._copyWriteSpan(span);
  }

  @override
  double get hMargin =>
      (leftMargin.isFinite ? leftMargin : 0.0) + (rightMargin.isFinite ? rightMargin : 0.0);

  @override
  double get vMargin =>
      (topMargin.isFinite ? topMargin : 0.0) + (bottomMargin.isFinite ? bottomMargin : 0.0);

  static GridSpec _resolveSpec(GridSpec spec, Gravity gravity, double weight, bool horizontal) {
    var result = spec;
    if (gravity != Gravity.leftTop && result.alignment == GridLayoutGroup.undefinedAlignment) {
      result = result.copyWith(alignment: GridLayoutGroup._alignmentFromGravity(gravity, horizontal));
    }
    return GridLayoutGroup._applyLegacyWeight(result, weight);
  }
}

class GridSpec {
  static const double defaultWeight = 0;
  static const undefined = GridSpec._(
    false,
    GridInterval(GridLayoutGroup.undefined, GridLayoutGroup.undefined + 1),
    GridLayoutGroup.undefinedAlignment,
    defaultWeight,
  );

  final bool startDefined;
  final GridInterval span;
  final GridAlign alignment;
  final double weight;

  GridSpec({
    int start = GridLayoutGroup.undefined,
    int size = 1,
    this.alignment = GridLayoutGroup.undefinedAlignment,
    double weight = defaultWeight,
  }) : startDefined = start != GridLayoutGroup.undefined,
       span = GridInterval(start, start + size),
       weight = weight.isFinite && weight > 0 ? weight : defaultWeight;

  const GridSpec._(this.startDefined, this.span, this.alignment, this.weight);

  GridAlign absoluteAlignment(bool horizontal) {
    if (alignment != GridLayoutGroup.undefinedAlignment) {
      return alignment;
    }
    if (weight == 0) {
      return horizontal ? GridLayoutGroup.alignStart : GridLayoutGroup.alignTop;
    }
    return GridLayoutGroup.alignFill;
  }

  GridSpec copyWith({int? start, int? size, GridAlign? alignment, double? weight}) {
    final nextStart = start ?? span.min;
    final nextSize = size ?? span.size;
    return GridSpec._(
      start == null ? startDefined : start != GridLayoutGroup.undefined,
      GridInterval(nextStart, nextStart + nextSize),
      alignment ?? this.alignment,
      weight ?? this.weight,
    );
  }

  GridSpec _copyWriteSpan(GridInterval span) {
    return GridSpec._(startDefined, span, alignment, weight);
  }

  int getFlexibility() {
    if (alignment == GridLayoutGroup.undefinedAlignment && weight == 0) {
      return _GridBounds.inflexible;
    }
    return _GridBounds.canStretch;
  }

  int get layoutHashCode => Object.hash(startDefined, span, alignment, weight);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GridSpec && runtimeType == other.runtimeType && span == other.span && alignment == other.alignment;
  }

  @override
  int get hashCode => Object.hash(span, alignment);
}

class GridInterval {
  final int min;
  final int max;

  const GridInterval(this.min, this.max);

  int get size => max - min;

  GridInterval inverse() => GridInterval(max, min);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GridInterval && runtimeType == other.runtimeType && min == other.min && max == other.max;
  }

  @override
  int get hashCode => Object.hash(min, max);

  @override
  String toString() => '[$min, $max]';
}

abstract final class GridAligns {
  static const GridAlign undefined = _UndefinedGridAlignment();
  static const GridAlign top = _LeadingGridAlignment();
  static const GridAlign bottom = _TrailingGridAlignment();
  static const GridAlign start = _LeadingGridAlignment();
  static const GridAlign end = _TrailingGridAlignment();
  static const GridAlign left = start;
  static const GridAlign right = end;
  static const GridAlign center = _CenterGridAlignment();
  static const GridAlign fill = _FillGridAlignment();
}

abstract class GridAlign {
  const GridAlign();

  double getGravityOffset(ViewNode? view, double cellDelta);

  double getAlignmentValue(ViewNode? view, double viewSize);

  double getSizeInCell(ViewNode? view, double viewSize, double cellSize) {
    return viewSize;
  }

  _GridBounds _bounds() => _GridBounds();
}

class _UndefinedGridAlignment extends GridAlign {
  const _UndefinedGridAlignment();

  @override
  double getGravityOffset(ViewNode? view, double cellDelta) {
    return double.nan;
  }

  @override
  double getAlignmentValue(ViewNode? view, double viewSize) {
    return double.nan;
  }
}

class _LeadingGridAlignment extends GridAlign {
  const _LeadingGridAlignment();

  @override
  double getGravityOffset(ViewNode? view, double cellDelta) {
    return 0;
  }

  @override
  double getAlignmentValue(ViewNode? view, double viewSize) {
    return 0;
  }
}

class _TrailingGridAlignment extends GridAlign {
  const _TrailingGridAlignment();

  @override
  double getGravityOffset(ViewNode? view, double cellDelta) {
    return cellDelta;
  }

  @override
  double getAlignmentValue(ViewNode? view, double viewSize) {
    return viewSize;
  }
}

class _CenterGridAlignment extends GridAlign {
  const _CenterGridAlignment();

  @override
  double getGravityOffset(ViewNode? view, double cellDelta) {
    return cellDelta / 2;
  }

  @override
  double getAlignmentValue(ViewNode? view, double viewSize) {
    return viewSize / 2;
  }
}

class _FillGridAlignment extends GridAlign {
  const _FillGridAlignment();

  @override
  double getGravityOffset(ViewNode? view, double cellDelta) {
    return 0;
  }

  @override
  double getAlignmentValue(ViewNode? view, double viewSize) {
    return double.nan;
  }

  @override
  double getSizeInCell(ViewNode? view, double viewSize, double cellSize) {
    return math.max(0.0, cellSize);
  }
}

class _GridAxis {
  static const int _undefined = GridLayoutGroup.undefined;

  final GridLayoutGroup owner;
  final bool horizontal;

  int definedCount = _undefined;
  int _maxIndex = _undefined;
  _PackedMap<GridSpec, _GridBounds>? _groupBounds;
  bool _groupBoundsValid = false;
  _PackedMap<GridInterval, _MutableDouble>? _forwardLinks;
  bool _forwardLinksValid = false;
  _PackedMap<GridInterval, _MutableDouble>? _backwardLinks;
  bool _backwardLinksValid = false;
  List<double>? _leadingMargins;
  bool _leadingMarginsValid = false;
  List<double>? _trailingMargins;
  bool _trailingMarginsValid = false;
  List<_GridArc>? _arcs;
  bool _arcsValid = false;
  List<double>? _locations;
  bool _locationsValid = false;
  bool _hasWeights = false;
  bool _hasWeightsValid = false;
  List<double>? _deltas;
  bool orderPreserved = true;

  final _MutableDouble _parentMin = _MutableDouble(0);
  final _MutableDouble _parentMax = _MutableDouble(-GridLayoutGroup._maxSize);

  _GridAxis(this.owner, this.horizontal);

  int get count => math.max(definedCount, _getMaxIndex());

  set count(int value) {
    if (value != _undefined && value < 0) {
      throw ArgumentError('count must be positive or GridLayout.undefined');
    }
    if (value != _undefined && value < _calculateMaxDefinedIndex()) {
      throw ArgumentError(
        '${horizontal ? 'column' : 'row'}Count must be greater than or equal to the maximum grid index',
      );
    }
    definedCount = value;
  }

  int _calculateMaxDefinedIndex() {
    var result = 0;
    for (var i = 0; i < owner.childCount; i++) {
      final lp = owner._gridLayoutParams(owner.layoutChildAt(i));
      final spec = horizontal ? lp.columnSpec : lp.rowSpec;
      final span = spec.span;
      if (spec.startDefined) {
        result = math.max(result, span.max);
      } else {
        result = math.max(result, span.size);
      }
    }
    return result;
  }

  _PackedMap<GridSpec, _GridBounds> getGroupBounds() {
    _groupBounds ??= _createGroupBounds();
    if (!_groupBoundsValid) {
      _computeGroupBounds();
      _groupBoundsValid = true;
    }
    return _groupBounds!;
  }

  List<double> getLeadingMargins() {
    _leadingMargins ??= List<double>.filled(count + 1, 0);
    if (!_leadingMarginsValid) {
      _computeMargins(true);
      _leadingMarginsValid = true;
    }
    return _leadingMargins!;
  }

  List<double> getTrailingMargins() {
    _trailingMargins ??= List<double>.filled(count + 1, 0);
    if (!_trailingMarginsValid) {
      _computeMargins(false);
      _trailingMarginsValid = true;
    }
    return _trailingMargins!;
  }

  List<double> getLocations() {
    _locations ??= List<double>.filled(count + 1, 0);
    if (!_locationsValid) {
      _computeLocations(_locations!);
      _locationsValid = true;
    }
    return _locations!;
  }

  double getMeasure(MeasureSpec spec) {
    if (spec.mode.isExactly) {
      return _getMeasure(spec.size, spec.size);
    }
    if (spec.mode.isAtMost) {
      return _getMeasure(0, spec.size);
    }
    return _getMeasure(0, GridLayoutGroup._maxSize);
  }

  void layout(double size) {
    _setParentConstraints(math.max(0.0, size), math.max(0.0, size));
    getLocations();
  }

  void invalidateStructure() {
    _maxIndex = _undefined;
    _groupBounds = null;
    _forwardLinks = null;
    _backwardLinks = null;
    _leadingMargins = null;
    _trailingMargins = null;
    _arcs = null;
    _locations = null;
    _deltas = null;
    invalidateValues();
  }

  void invalidateValues() {
    _groupBoundsValid = false;
    _forwardLinksValid = false;
    _backwardLinksValid = false;
    _leadingMarginsValid = false;
    _trailingMarginsValid = false;
    _arcsValid = false;
    _locationsValid = false;
    _hasWeightsValid = false;
  }

  void _invalidateBoundsAndLinks() {
    _groupBoundsValid = false;
    _forwardLinksValid = false;
    _backwardLinksValid = false;
    _arcsValid = false;
    _locationsValid = false;
  }

  int _calculateMaxIndex() {
    var result = -1;
    for (var i = 0; i < owner.childCount; i++) {
      final lp = owner._gridLayoutParams(owner.layoutChildAt(i));
      final spec = horizontal ? lp.columnSpec : lp.rowSpec;
      final span = spec.span;
      result = math.max(result, span.min);
      result = math.max(result, span.max);
      result = math.max(result, span.size);
    }
    return result == -1 ? _undefined : result;
  }

  int _getMaxIndex() {
    if (_maxIndex == _undefined) {
      _maxIndex = math.max(0, _calculateMaxIndex());
    }
    return _maxIndex;
  }

  _PackedMap<GridSpec, _GridBounds> _createGroupBounds() {
    final keys = <GridSpec>[];
    final values = <_GridBounds>[];
    for (var i = 0; i < owner.childCount; i++) {
      final lp = owner._gridLayoutParams(owner.layoutChildAt(i));
      final spec = horizontal ? lp.columnSpec : lp.rowSpec;
      keys.add(spec);
      values.add(spec.absoluteAlignment(horizontal)._bounds());
    }
    return _PackedMap(keys, values);
  }

  void _computeGroupBounds() {
    final groupBounds = _groupBounds!;
    for (final value in groupBounds.values) {
      value.reset();
    }
    for (var i = 0; i < owner.childCount; i++) {
      final child = owner.layoutChildAt(i);
      final lp = owner._gridLayoutParams(child);
      final spec = horizontal ? lp.columnSpec : lp.rowSpec;
      final delta = spec.weight == 0 ? 0 : _getDeltas()[i];
      final size = owner._getMeasurementIncludingMargin(child, horizontal) + delta;
      groupBounds.valueAt(i).includeChild(child, spec, this, size);
    }
  }

  _PackedMap<GridInterval, _MutableDouble> _getForwardLinks() {
    _forwardLinks ??= _createLinks(true);
    if (!_forwardLinksValid) {
      _computeLinks(_forwardLinks!, true);
      _forwardLinksValid = true;
    }
    return _forwardLinks!;
  }

  _PackedMap<GridInterval, _MutableDouble> _getBackwardLinks() {
    _backwardLinks ??= _createLinks(false);
    if (!_backwardLinksValid) {
      _computeLinks(_backwardLinks!, false);
      _backwardLinksValid = true;
    }
    return _backwardLinks!;
  }

  _PackedMap<GridInterval, _MutableDouble> _createLinks(bool min) {
    final keys = <GridInterval>[];
    final values = <_MutableDouble>[];
    for (final key in getGroupBounds().keys) {
      keys.add(min ? key.span : key.span.inverse());
      values.add(_MutableDouble());
    }
    return _PackedMap(keys, values);
  }

  void _computeLinks(_PackedMap<GridInterval, _MutableDouble> links, bool min) {
    for (final span in links.values) {
      span.reset();
    }
    final bounds = getGroupBounds().values;
    for (var i = 0; i < bounds.length; i++) {
      final size = bounds[i].size(min);
      final valueHolder = links.valueAt(i);
      valueHolder.value = math.max(valueHolder.value, min ? size : -size);
    }
  }

  void _includeArc(List<_GridArc> arcs, GridInterval key, _MutableDouble size, [bool ignoreIfAlreadyPresent = true]) {
    if (key.size == 0) {
      return;
    }
    if (ignoreIfAlreadyPresent) {
      for (final arc in arcs) {
        if (arc.span == key) {
          return;
        }
      }
    }
    arcs.add(_GridArc(key, size));
  }

  void _addComponentSizes(List<_GridArc> result, _PackedMap<GridInterval, _MutableDouble> links) {
    for (var i = 0; i < links.keys.length; i++) {
      _includeArc(result, links.keys[i], links.values[i], false);
    }
  }

  List<_GridArc> _createArcs() {
    final mins = <_GridArc>[];
    final maxs = <_GridArc>[];
    _addComponentSizes(mins, _getForwardLinks());
    _addComponentSizes(maxs, _getBackwardLinks());

    if (orderPreserved) {
      for (var i = 0; i < count; i++) {
        _includeArc(mins, GridInterval(i, i + 1), _MutableDouble(0));
      }
    }

    final n = count;
    _includeArc(mins, GridInterval(0, n), _parentMin, false);
    _includeArc(maxs, GridInterval(n, 0), _parentMax, false);
    final sortedMins = _topologicalSort(mins);
    final sortedMaxs = _topologicalSort(maxs);
    return <_GridArc>[...sortedMins, ...sortedMaxs];
  }

  List<_GridArc> _topologicalSort(List<_GridArc> arcs) {
    final vertexCount = count + 1;
    final outgoing = List<List<_GridArc>>.generate(vertexCount, (_) => <_GridArc>[], growable: false);
    for (final arc in arcs) {
      final minIndex = arc.span.min;
      if (minIndex >= 0 && minIndex < vertexCount) {
        outgoing[minIndex].add(arc);
      }
    }
    final result = List<_GridArc?>.filled(arcs.length, null);
    var cursor = arcs.length - 1;
    final visited = List<int>.filled(vertexCount, 0);

    void walk(int loc) {
      if (visited[loc] != 0) {
        return;
      }
      visited[loc] = 1;
      for (final arc in outgoing[loc]) {
        final maxIndex = arc.span.max;
        if (maxIndex >= 0 && maxIndex < vertexCount) {
          walk(maxIndex);
        }
        if (cursor >= 0) {
          result[cursor--] = arc;
        }
      }
      visited[loc] = 2;
    }

    for (var loc = 0; loc < vertexCount; loc++) {
      walk(loc);
    }
    return [for (final arc in result) ?arc];
  }

  List<_GridArc> _getArcs() {
    _arcs ??= _createArcs();
    if (!_arcsValid) {
      _getForwardLinks();
      _getBackwardLinks();
      _arcsValid = true;
    }
    return _arcs!;
  }

  bool _relax(List<double> locations, _GridArc entry) {
    if (!entry.valid) {
      return false;
    }
    final span = entry.span;
    final u = span.min;
    final v = span.max;
    final candidate = locations[u] + entry.value.value;
    if (candidate > locations[v]) {
      locations[v] = candidate;
      return true;
    }
    return false;
  }

  bool _solve(List<double> locations, [bool modifyOnError = true]) {
    final arcs = _getArcs();
    for (final arc in arcs) {
      arc.valid = true;
    }
    final n = count + 1;
    List<bool>? originalCulprits;

    for (var p = 0; p < arcs.length; p++) {
      _init(locations);
      for (var i = 0; i < n; i++) {
        var changed = false;
        for (final arc in arcs) {
          changed = _relax(locations, arc) || changed;
        }
        if (!changed) {
          return true;
        }
      }

      if (!modifyOnError) {
        return false;
      }

      final culprits = List<bool>.filled(arcs.length, false);
      for (var i = 0; i < n; i++) {
        for (var j = 0; j < arcs.length; j++) {
          culprits[j] = _relax(locations, arcs[j]) || culprits[j];
        }
      }
      originalCulprits ??= culprits;

      var removed = false;
      for (var i = 0; i < arcs.length; i++) {
        if (!culprits[i]) {
          continue;
        }
        final arc = arcs[i];
        if (arc.span.min < arc.span.max) {
          continue;
        }
        arc.valid = false;
        removed = true;
        break;
      }
      if (!removed || originalCulprits.isEmpty) {
        return false;
      }
    }
    return true;
  }

  void _init(List<double> locations) {
    for (var i = 0; i < locations.length; i++) {
      locations[i] = 0;
    }
  }

  void _computeMargins(bool leading) {
    final margins = leading ? _leadingMargins! : _trailingMargins!;
    for (var i = 0; i < margins.length; i++) {
      margins[i] = 0;
    }
    for (var i = 0; i < owner.childCount; i++) {
      final child = owner.layoutChildAt(i);
      final lp = owner._gridLayoutParams(child);
      final spec = horizontal ? lp.columnSpec : lp.rowSpec;
      final span = spec.span;
      final index = leading ? span.min : span.max;
      margins[index] = math.max(margins[index], owner._getMargin1(child, horizontal, leading));
    }
  }

  bool _hasAnyWeights() {
    if (!_hasWeightsValid) {
      _hasWeights = _computeHasWeights();
      _hasWeightsValid = true;
    }
    return _hasWeights;
  }

  bool _computeHasWeights() {
    for (var i = 0; i < owner.childCount; i++) {
      final lp = owner._gridLayoutParams(owner.layoutChildAt(i));
      final spec = horizontal ? lp.columnSpec : lp.rowSpec;
      if (spec.weight.isFinite && spec.weight > 0) {
        return true;
      }
    }
    return false;
  }

  List<double> _getDeltas() {
    _deltas ??= List<double>.filled(owner.childCount, 0);
    if (_deltas!.length != owner.childCount) {
      _deltas = List<double>.filled(owner.childCount, 0);
    }
    return _deltas!;
  }

  void _shareOutDelta(double totalDelta, double totalWeight) {
    final deltas = _getDeltas();
    for (var i = 0; i < deltas.length; i++) {
      deltas[i] = 0;
    }
    if (!totalDelta.isFinite || !totalWeight.isFinite || totalWeight <= 0) {
      return;
    }
    for (var i = 0; i < owner.childCount; i++) {
      if (totalWeight <= 0) {
        break;
      }
      final lp = owner._gridLayoutParams(owner.layoutChildAt(i));
      final spec = horizontal ? lp.columnSpec : lp.rowSpec;
      final weight = spec.weight;
      if (!weight.isFinite || weight <= 0) {
        continue;
      }
      final delta = (weight * totalDelta / totalWeight).roundToDouble();
      deltas[i] = delta;
      totalDelta -= delta;
      totalWeight -= weight;
    }
  }

  void _solveAndDistributeSpace(List<double> locations) {
    final deltas = _getDeltas();
    for (var i = 0; i < deltas.length; i++) {
      deltas[i] = 0;
    }
    final fitsWithoutDelta = _solve(locations, false);
    if (!fitsWithoutDelta) {
      _solve(locations, true);
      return;
    }

    final deltaMax = math.max(0, (_parentMin.value * owner.childCount + 1).floor());
    final totalWeight = _calculateTotalWeight();
    if (deltaMax < 2 || totalWeight <= 0) {
      return;
    }

    var deltaMin = 0;
    var deltaLimit = deltaMax;
    var validDelta = 0;
    var validSolution = true;

    while (deltaMin < deltaLimit) {
      final delta = (deltaMin + deltaLimit) ~/ 2;
      _invalidateBoundsAndLinks();
      _shareOutDelta(delta.toDouble(), totalWeight);
      validSolution = _solve(locations, false);
      if (validSolution) {
        validDelta = delta;
        deltaMin = delta + 1;
      } else {
        deltaLimit = delta;
      }
    }

    if (!validSolution) {
      _invalidateBoundsAndLinks();
      _shareOutDelta(validDelta.toDouble(), totalWeight);
      _solve(locations, true);
    }
  }

  double _calculateTotalWeight() {
    var totalWeight = 0.0;
    for (var i = 0; i < owner.childCount; i++) {
      final lp = owner._gridLayoutParams(owner.layoutChildAt(i));
      final spec = horizontal ? lp.columnSpec : lp.rowSpec;
      if (spec.weight.isFinite && spec.weight > 0) {
        totalWeight += spec.weight;
      }
    }
    return totalWeight;
  }

  void _computeLocations(List<double> locations) {
    if (_hasAnyWeights()) {
      _solveAndDistributeSpace(locations);
    } else {
      _solve(locations);
    }
    if (!orderPreserved) {
      final first = locations[0];
      for (var i = 0; i < locations.length; i++) {
        locations[i] -= first;
      }
    }
  }

  void _setParentConstraints(double min, double max) {
    final negMax = -max;
    if (_locationsValid && _parentMin.value == min && _parentMax.value == negMax) {
      return;
    }
    _parentMin.value = min;
    _parentMax.value = negMax;
    _locationsValid = false;
  }

  double _getMeasure(double min, double max) {
    _setParentConstraints(min, max);
    return _size(getLocations());
  }

  double _size(List<double> locations) {
    return locations[count];
  }
}

class _GridArc {
  final GridInterval span;
  final _MutableDouble value;
  bool valid = true;

  _GridArc(this.span, this.value);
}

class _MutableDouble {
  static const double _minValue = -1.0e15;

  double value;

  _MutableDouble([double? value]) : value = value ?? _minValue;

  void reset() {
    value = _minValue;
  }
}

class _PackedMap<K, V> {
  final List<int> index;
  final List<K> keys;
  final List<V> values;

  _PackedMap(List<K> sourceKeys, List<V> sourceValues) : index = <int>[], keys = <K>[], values = <V>[] {
    final keyToIndex = <K, int>{};
    for (var i = 0; i < sourceKeys.length; i++) {
      final key = sourceKeys[i];
      var compactIndex = keyToIndex[key];
      if (compactIndex == null) {
        compactIndex = keys.length;
        keyToIndex[key] = compactIndex;
        keys.add(key);
        values.add(sourceValues[i]);
      } else {
        values[compactIndex] = sourceValues[i];
      }
      index.add(compactIndex);
    }
  }

  V valueAt(int i) => values[index[i]];
}

class _GridBounds {
  static const int inflexible = 0;
  static const int canStretch = 2;

  double before = _MutableDouble._minValue;
  double after = _MutableDouble._minValue;
  int flexibility = canStretch;

  void reset() {
    before = _MutableDouble._minValue;
    after = _MutableDouble._minValue;
    flexibility = canStretch;
  }

  void include(double before, double after) {
    this.before = math.max(this.before, before);
    this.after = math.max(this.after, after);
  }

  double size(bool min) {
    if (!min && _canStretch(flexibility)) {
      return GridLayoutGroup._maxSize;
    }
    if (before == _MutableDouble._minValue || after == _MutableDouble._minValue) {
      return 0;
    }
    return before + after;
  }

  double getOffset(ViewNode child, GridAlign alignment, double size) {
    return before - _protect(alignment.getAlignmentValue(child, size));
  }

  void includeChild(ViewNode child, GridSpec spec, _GridAxis axis, double size) {
    flexibility &= spec.getFlexibility();
    final alignment = spec.absoluteAlignment(axis.horizontal);
    final before = _protect(alignment.getAlignmentValue(child, size));
    include(before, size - before);
  }

  static bool _canStretch(int flexibility) {
    return (flexibility & canStretch) != 0;
  }

  static double _protect(double value) {
    return value.isNaN ? 0 : value;
  }
}
