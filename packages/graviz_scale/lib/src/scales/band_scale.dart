import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:d_util/d_util.dart' hide asNum;
import 'package:graviz_scale/graviz_scale.dart';

/// 将离散分类映射到连续带状区间的尺度
class BandScale<D> extends OrdinalScale<D, num> implements ScaleIndexQuery {
  final LabelAlign labelAlign;
  final BandMode axisMode;

  num align;
  bool round;
  num paddingInner;
  num paddingOuter;
  num padding;
  List<num> flex;

  late List<num> _positions;
  List<num> get adjustedRange => _positions;
  double _step = 1;
  double _width = 1;
  Float64List? _steps;
  Float64List? _widths;
  bool get _boundaries => axisMode == BandMode.bb;
  int get _bandCount =>
      _boundaries ? math.max(0, domain.length - 1) : domain.length;

  BandScale({
    required super.domain,
    super.range = const [0, 1],
    this.labelAlign = LabelAlign.center,
    this.axisMode = BandMode.cc,
    this.align = 0.5,
    this.round = false,
    this.paddingInner = 0,
    this.paddingOuter = 0,
    this.padding = 0,
    List<num> flex = const [],
    super.compare,
    Object? unknown,
  }) : flex = List.unmodifiable(flex),
       super(unknown: unknown ?? defaultUnknown) {
    _rescale();
  }

  num getStep([Object? x]) => _metric(_steps, _step, x);

  num getBandWidth([Object? x]) => _metric(_widths, _width, x);

  num _metric(Float64List? values, double fallback, Object? x) {
    if (values == null) return fallback;
    final index = x == null ? 0 : indexOfDomain(x);
    return index < 0 || index >= values.length ? 1 : values[index];
  }

  double _widthAt(int index) => _widths?[index] ?? _width;

  double _stepAt(int index) => _steps?[index] ?? _step;

  // 仅限制归一化轴的边界，保留像素等任意坐标范围
  bool _normalized = false;

  double _position(double value) => _normalized ? value.clamp(0.0, 1.0) : value;

  double _start(int index) => _position(_positions[index].toDouble());

  double _end(int index) => _boundaries
      ? _start(index + 1)
      : _position(_positions[index].toDouble() + _widthAt(index));

  @override
  List<num> getRange() => _positions;

  /// 获取实际使用的内部间距比例
  num getPaddingInner() => padding > 0 ? padding : paddingInner;

  /// 获取实际使用的外部间距比例
  num getPaddingOuter() => padding > 0 ? padding : paddingOuter;

  /// 根据当前配置重新计算 band 布局
  void _rescale() {
    _steps = _widths = null;
    final count = domain.length;
    if (count == 0) {
      _step = _width = 1;
      _positions = const [];
      return;
    }
    final first = range.first.toDouble();
    final last = range.last.toDouble();
    _normalized = first >= 0 && first <= 1 && last >= 0 && last <= 1;
    final delta = last - first;
    final n = _bandCount;
    if (n == 0) {
      _width = _step = 0;
      _positions = _UniformPositions(1, (first + last) / 2, 0);
      return;
    }
    final inner = _boundaries ? 0.0 : getPaddingInner().toDouble();
    final outer = getPaddingOuter().toDouble();
    final alignment = _boundaries ? 0.5 : align.toDouble();
    final unit = delta / math.max(1.0, 2 * outer + n - inner);
    if (flex.isEmpty) {
      _step = round ? unit.truncateToDouble() : unit;
      final origin = first + (delta - _step * (n - inner)) * alignment;
      _width = _step * (1 - inner);
      if (round) _width = _width.roundToDouble();
      _positions = _UniformPositions(
        count,
        round ? origin.roundToDouble() : origin,
        _step,
      );
      return;
    }

    // flex 只对可用带宽加权，内部间距相等。
    var total = 0.0;
    for (var i = 0; i < n; i++) {
      final weight = i < flex.length ? flex[i] : 1;
      if (!weight.isFinite || weight < 0) {
        throw ArgumentError.value(weight, 'flex');
      }
      total += weight;
    }
    if (total == 0) {
      throw ArgumentError.value(
        flex,
        'flex',
        'At least one weight must be positive',
      );
    }
    final perWeight = unit * n * (1 - inner) / total;
    final gap = unit * inner;
    final steps = _steps = Float64List(n);
    final widths = _widths = Float64List(n);
    var used = 0.0;
    for (var i = 0; i < n; i++) {
      final width = perWeight * (i < flex.length ? flex[i] : 1);
      widths[i] = round ? width.truncateToDouble() : width;
      steps[i] = round ? (width + gap).truncateToDouble() : width + gap;
      used += i == n - 1 ? widths[i] : steps[i];
    }
    var position = first + (delta - used) * alignment;
    if (round) position = position.roundToDouble();
    final positions = Float64List(count);
    for (var i = 0; i < count; i++) {
      positions[i] = ScaleUtils.round12(position).toDouble();
      if (i < n) position += steps[i];
    }
    _positions = positions.asUnmodifiableView();
  }

  /// domain 被隐式扩展后重新计算 band 布局
  @override
  void didExtendDomain(D value) => _rescale();

  @override
  void update({
    List<D>? domain,
    List<num>? range,
    Object? unknown,
    Comparator<D>? compare,
    num? align,
    bool? round,
    num? paddingInner,
    num? paddingOuter,
    num? padding,
    List<num>? flex,
  }) {
    super.update(
      domain: domain,
      range: range,
      unknown: unknown,
      compare: compare,
    );
    if (align != null) this.align = align;
    if (round != null) this.round = round;
    if (paddingInner != null) this.paddingInner = paddingInner;
    if (paddingOuter != null) this.paddingOuter = paddingOuter;
    if (padding != null) this.padding = padding;
    if (flex != null) this.flex = List.unmodifiable(flex);
    _rescale();
  }

  @override
  double? mapDomainPosition(Object? value) {
    final index = indexOfDomain(value);
    return index < 0 ? null : positionAt(index);
  }

  double positionAt(int index) =>
      _boundaries ? _start(index) : (_start(index) + _end(index)) / 2;

  ScaleBand bandAt(int index) {
    final a = _start(index);
    final b = _end(index);
    return ScaleBand(
      index: index,
      allBandCount: _bandCount,
      start: math.min(a, b),
      end: math.max(a, b),
      innerPadding: _boundaries
          ? 0
          : math.max(0.0, _stepAt(index).abs() - _widthAt(index).abs()),
    );
  }

  /// 以 domain 顺序比较起点或终点，降序 range 也能二分
  int _lowerBound(
    double pos,
    int count, {
    required bool ends,
    required bool strict,
  }) {
    final descending = range.first > range.last;
    var lo = 0;
    var hi = count;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      final value = ends ? _end(mid) : _start(mid);
      final before = descending ? value > pos : value < pos;
      if (before || (strict && value == pos)) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  List<ScaleBand> visibleBands(double start, double end) {
    final count = _bandCount;
    if (count == 0) return const [];
    final reversed = (start > end) != (range.first > range.last);
    final first = _lowerBound(
      reversed ? end : start,
      count,
      ends: true,
      strict: false,
    );
    final stop = _lowerBound(
      reversed ? start : end,
      count,
      ends: false,
      strict: true,
    );
    return [for (var i = first; i < stop; i++) bandAt(i)];
  }

  /// 分类带内返回所属项，间距内取最近一侧。边界轴和点轴取最近的点
  int _indexAt(double pos) {
    final count = domain.length;
    if (count == 0 ||
        !pos.isFinite ||
        pos < math.min(range.first, range.last) ||
        pos > math.max(range.first, range.last)) {
      return -1;
    }
    if (count == 1) return 0;
    int index;
    if (_steps == null) {
      if (_step == 0) return 0;
      index = ((pos - _start(0)) / _step).floor().clamp(0, count - 1);
    } else {
      index = _lowerBound(pos, count, ends: false, strict: true) - 1;
      if (index < 0) return 0;
    }
    if (index == count - 1) return index;
    final edge = _boundaries ? _start(index) : _end(index);
    final next = _start(index + 1);
    if (pos == next && next != _start(index)) return index + 1;
    if (range.first > range.last ? pos >= edge : pos <= edge) return index;
    return (pos - edge).abs() <= (next - pos).abs() ? index : index + 1;
  }

  @override
  D? invert(num y) {
    final index = _indexAt(y.toDouble());
    return index < 0 ? null : getDomain()[index];
  }

  @override
  ScaleData? labelAtPosition(Normalized pos) {
    final index = _indexAt(pos.value);
    return index < 0 ? null : labelAt(index);
  }

  @override
  ScaleData labelAt(int index) =>
      _label(index, index < _bandCount ? bandAt(index) : null);

  ScaleData _label(int index, ScaleBand? band) => ScaleData(
    index: index,
    allIndex: domain.length,
    pos: _boundaries ? Normalized(_start(index)) : band!.center,
    band: band,
    value: getDomain()[index],
  );

  @override
  ScaleData tickAt(int index) {
    if (axisMode != BandMode.cb) return labelAt(index);
    return _boundaryTick(index, index < domain.length ? bandAt(index) : null);
  }

  ScaleData _boundaryTick(int index, ScaleBand? band) {
    final terminal = index == domain.length;
    return ScaleData(
      index: index,
      allIndex: domain.length + 1,
      pos: Normalized(terminal ? _end(index - 1) : _start(index)),
      band: band,
      value: terminal ? null : getDomain()[index],
    );
  }

  @override
  AxisShowData computeShowData(AxisComputeOption options) {
    final query = options.visibleRange;
    final bands = visibleBands(query.begin, query.end);
    final labels = <ScaleData>[];
    final ticks = axisMode == BandMode.cb ? <ScaleData>[] : labels;
    for (final band in bands) {
      final index = band.index;
      final inRange = isNearRange(_start(index), query);
      if (!_boundaries || inRange) labels.add(_label(index, band));
      if (axisMode == BandMode.cb && inRange) {
        ticks.add(_boundaryTick(index, band));
      }
    }
    if (_boundaries &&
        domain.isNotEmpty &&
        isNearRange(_start(domain.length - 1), query)) {
      labels.add(labelAt(domain.length - 1));
    } else if (axisMode == BandMode.cb &&
        domain.isNotEmpty &&
        isNearRange(_end(domain.length - 1), query)) {
      ticks.add(_boundaryTick(domain.length, null));
    }
    return buildAxisResult(
      options,
      queryRange: query,
      ticks: ticks,
      domains: labels,
      bands: bands,
    );
  }

  /// 复制当前尺度并覆盖部分配置
  BandScale<D> copyWith({
    List<D>? domain,
    List<num>? range,
    Object? unknown,
    LabelAlign? labelAlign,
    BandMode? axisMode,
    num? align,
    bool? round,
    num? paddingInner,
    num? paddingOuter,
    num? padding,
    List<num>? flex,
  }) {
    return BandScale<D>(
      labelAlign: labelAlign ?? this.labelAlign,
      axisMode: axisMode ?? this.axisMode,
      align: align ?? this.align,
      round: round ?? this.round,
      paddingInner: paddingInner ?? this.paddingInner,
      paddingOuter: paddingOuter ?? this.paddingOuter,
      padding: padding ?? this.padding,
      flex: flex ?? this.flex,
      domain: domain ?? this.domain,
      range: range ?? this.range.cast<num>(),
      unknown: unknown ?? this.unknown,
      compare: compare,
    );
  }

  @override
  ScaleType get scaleType => ScaleType.band;
}

/// Band 轴的 band、label、tick 位置语义
enum BandMode {
  /// domain 表示分类项，band、label、tick 都按分类中心对齐
  cc,

  /// domain 表示分类项，label 位于 band 中心，tick 位于 band 边界
  cb,

  /// domain 表示边界点，label 和 tick 位于边界点，band 由相邻边界组成
  bb,
}

/// 等宽带无需为每个分类保存一个起点
final class _UniformPositions extends ListBase<num> {
  @override
  final int length;
  final double origin;
  final double step;

  _UniformPositions(this.length, this.origin, this.step);

  @override
  num operator [](int index) {
    RangeError.checkValidIndex(index, this);
    return origin + index * step;
  }

  @override
  void operator []=(int index, num value) =>
      throw UnsupportedError('Read-only positions');

  @override
  set length(int value) => throw UnsupportedError('Read-only positions');
}
