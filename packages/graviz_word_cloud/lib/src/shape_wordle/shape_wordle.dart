import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../engine/font_scalar.dart';
import '../engine/image/angle_generator.dart';
import '../engine/model.dart';
import '../word_cloud_layout.dart' show WordLayoutAttr;
import 'distance_field.dart';
import 'occupancy.dart';
import 'spiral.dart';
import 'word_box.dart';

/// 供 [GraphMark] 使用的 ShapeWordle 静态布局，画布尺寸取自当前视图。
/// 每个可见顶点携带一个 [WeightedWord]，边不参与布局和绘制。
base class ShapeWordleLayout<E>
    extends StaticGraphLayout<WeightedWord, E, WordLayoutAttr, NoneLayoutAttr> {
  /// 按顶点数据选择文字样式，字号和旋转角度由布局决定。
  final LabelStyle Function(WeightedWord word) style;
  int _version = 0;

  /// 返回 true 表示该像素可用，省略时使用整个画布
  /// 例如 `mask: (x, y) => path.contains(Offset(x + .5, y + .5))`
  final bool Function(int x, int y)? mask;

  /// 基础字号映射 开启 [autoScale] 时，所有字号再乘以相同的系数
  final FontScalar fontScalar;

  /// 省略时水平排版 指定时，每个有效词调用一次 randomNext()
  final AngleGenerator? angleGenerator;

  /// 权重最高的前若干词使用形状感知螺旋，其余词使用普通螺旋填充空隙
  final int coreWordCount;

  /// 词间保留的像素数，不改变输出的文字框尺寸
  final int padding;

  /// 按形状面积的 70% 估算初始总文字框面积，空间不足时统一缩小重排
  /// 关闭时使用 [fontScalar] 的原始字号
  final bool autoScale;

  ShapeWordleLayout({
    this.style = _defaultStyle,
    this.mask,
    this.fontScalar = const SqrtFontScalar(6, 40),
    this.angleGenerator,
    this.coreWordCount = 60,
    this.padding = 0,
    this.autoScale = true,
  }) {
    RangeError.checkNotNegative(coreWordCount, 'coreWordCount');
    RangeError.checkNotNegative(padding, 'padding');
  }

  static LabelStyle _defaultStyle(WeightedWord word) => const LabelStyle();

  @override
  NoneLayoutAttr buildEdgeAttr(Edge<E> edge) => NoneLayoutAttr.none;

  @override
  WordLayoutAttr buildVertexAttr(LeafElement ele, Vertex<WeightedWord> vertex) {
    final word = vertex.data;
    if (word == null) return WordLayoutAttr(const WeightedWord('', 0));
    return WordLayoutAttr(word)..style = style(word);
  }

  @override
  void stopLayout() => _version++;

  @override
  Future<void> onLayout(
    CoreMarkView view,
    GraphLayoutRuntime<WeightedWord, E, WordLayoutAttr, NoneLayoutAttr> dr,
    LayoutCallback ref,
  ) async {
    final version = ++_version;
    bool active() => version == _version && !view.isDisposed && ref.active;
    if (!active()) return;

    // 只从变换后可见的顶点构建本轮快照。相同 id 的数据或样式可能已改变。
    final entries = dr.vertexNodeMap.entries.toList(growable: false);
    final attrs = [
      for (final entry in entries) buildVertexAttr(entry.value, entry.key),
    ];
    final result = await _layoutAsync(
      CanvasSize(view.width.toInt(), view.height.toInt()),
      [for (final attr in attrs) attr.word],
      (index) => attrs[index].style.textStyle,
      active: active,
    );
    if (!active()) return;
    for (final item in result.success) {
      attrs[item.sourceIndex].place(item);
    }
    // 一次性提交，未放下或无效的词也会清除上一轮的位置。
    for (var i = 0; i < entries.length; i++) {
      dr[entries[i].key] = attrs[i];
    }
  }

  Future<WordCloudResult> _layoutAsync(
    CanvasSize canvas,
    List<WeightedWord> input,
    TextStyle Function(int)? textStyle, {
    bool Function()? active,
  }) async {
    final run = _Layout(this, canvas, input, textStyle);
    do {
      for (final (rank, box) in run.marginalWords) {
        final glyph = await box.glyph();
        if (active != null && !active()) return run.result;
        run.place(rank, box, glyph: glyph);
      }
    } while (run.retryFilling());
    return run.result;
  }
}

/// 直接在指定画布上布局，也可作为 [GraphMark] 的布局使用。
/// [canvasSize] 只用于 [layout] 和 [layoutAsync]，图布局跟随视图尺寸。
/// 通过 [WordLayoutItem.sourceIndex] 关联输入和样式，重复的词独立参与布局。
final class ShapeWordle extends ShapeWordleLayout<Object> {
  final CanvasSize canvasSize;

  ShapeWordle(
    this.canvasSize, {
    super.style,
    super.mask,
    super.fontScalar,
    super.angleGenerator,
    super.coreWordCount,
    super.padding,
    super.autoScale,
  }) {
    if (canvasSize.width < 0 || canvasSize.height < 0) {
      throw ArgumentError.value(canvasSize, 'canvasSize');
    }
  }

  /// 同步布局，所有词均按旋转后的外接矩形检查碰撞
  WordCloudResult layout(
    List<WeightedWord> input, {
    TextStyle Function(int index)? textStyle,
  }) {
    final run = _Layout(this, canvasSize, input, textStyle);
    do {
      for (final (rank, box) in run.marginalWords) {
        run.place(rank, box);
      }
    } while (run.retryFilling());
    return run.result;
  }

  /// 两阶段布局 核心词保留完整外接矩形，边缘词按实际字形像素检查碰撞
  /// [textStyle] 的参数始终为输入索引，字号由布局决定
  Future<WordCloudResult> layoutAsync(
    List<WeightedWord> input, {
    TextStyle Function(int index)? textStyle,
  }) => _layoutAsync(canvasSize, input, textStyle);
}

final class _Layout {
  static const _maxRetries = 10;
  final ShapeWordleLayout<Object?> options;
  final words = <WordSpec>[];
  var result = WordCloudResult(success: [], failed: []);
  WordCloudResult? _best;
  int _attempt = 0;
  int _fillRetries = 0;
  late final ShapeField field;
  late final List<SpiralSearch> searches;
  late final List<int> assigned;
  late Occupancy board;
  double scale = 1;

  _Layout(
    this.options,
    CanvasSize canvas,
    List<WeightedWord> input,
    TextStyle Function(int)? textStyle,
  ) {
    final indices =
        [
          for (var i = 0; i < input.length; i++)
            if (input[i].word.trim().isNotEmpty &&
                input[i].weight.isFinite &&
                input[i].weight > 0)
              i,
        ]..sort((a, b) {
          final order = input[b].weight.compareTo(input[a].weight);
          return order == 0 ? a.compareTo(b) : order;
        });
    if (indices.isEmpty) return;
    final maxWeight = input[indices.first].weight;
    for (final i in indices) {
      final word = input[i];
      final size = options.fontScalar.scale(word.weight, maxWeight);
      final angle = options.angleGenerator?.randomNext() ?? 0.0;
      if (!size.isFinite || size <= 0 || !angle.isFinite) {
        throw ArgumentError('Invalid font size or angle for word at index $i');
      }
      words.add(
        WordSpec(word, i, size, angle, textStyle?.call(i) ?? const TextStyle()),
      );
    }
    field = ShapeField(canvas.width, canvas.height, options.mask);
    if (field.area == 0) {
      for (final word in words) {
        result.failed.add(word.measure(1).item());
      }
      return;
    }
    searches = [for (final part in field.parts) SpiralSearch(field, part)];
    assigned = _assign(maxWeight);
    if (options.autoScale) scale = _initialScale();
    _placeCore();
  }

  // 式 (7)、(8)：按区域面积分配名额，优先把高权重词放到大区域
  // 同等条件下按已用名额占比轮换，避免随机分配导致重排时位置跳变
  List<int> _assign(double maxWeight) {
    final parts = field.parts;
    final allocated = List.filled(parts.length, 0);
    final targets = <int>[];
    for (final word in words) {
      final minArea = word.source.weight / maxWeight * parts.first.area;
      var best = -1;
      var priority = double.infinity;
      for (var i = 0; i < parts.length; i++) {
        final area = parts[i].area;
        // 若等权等情况导致符合权重上限的区域名额已满，则按剩余名额分配
        if (area < minArea && best >= 0 && parts[best].area >= minArea) break;
        final quota = area * words.length / field.area;
        if (allocated[i] >= quota) continue;
        final score = (allocated[i] + 0.5) / quota;
        if (score < priority) {
          priority = score;
          best = i;
        }
      }
      allocated[best]++;
      targets.add(best);
    }
    return targets;
  }

  double _initialScale() {
    var area = 0.0;
    var cap = double.infinity;
    for (final word in words) {
      final box = word.measure(1);
      area += box.width * box.height;
      cap = math.min(
        cap,
        math.min(field.width / box.width, field.height / box.height),
      );
    }
    return area == 0 ? 1 : math.min(cap, math.sqrt(0.7 * field.area / area));
  }

  void _placeCore() {
    final count = math.min(words.length, options.coreWordCount);
    // 限制重试次数，保证极窄形状、过长文字或过大的间距也能结束布局
    final retries = options.autoScale ? _maxRetries : 0;
    while (true) {
      board = Occupancy(field, options.padding);
      result = WordCloudResult(success: [], failed: []);
      for (var i = 0; i < count; i++) {
        place(i, words[i].measure(scale));
        if (result.failed.isNotEmpty && _attempt < retries) break;
      }
      if (result.failed.isEmpty || _attempt >= retries) return;
      _attempt++;
      scale *= 0.87;
    }
  }

  // 重新光栅化边缘词的成本较高，最多额外重排两次 相同成功数优先保留大字号
  bool retryFilling() {
    if (!options.autoScale || result.failed.isEmpty || field.area == 0) {
      return false;
    }
    if (_best == null || result.success.length > _best!.success.length) {
      _best = result;
    }
    if (_fillRetries >= 2 || _attempt >= _maxRetries) {
      result = _best!;
      return false;
    }
    _attempt++;
    _fillRetries++;
    scale *= 0.90;
    _placeCore();
    return true;
  }

  Iterable<(int, WordBox)> get marginalWords sync* {
    if (words.isEmpty || field.area == 0) return;
    for (var i = options.coreWordCount; i < words.length; i++) {
      final box = words[i].measure(scale);
      // 先检查完整文字框，不能为超大单词创建截断的字形
      if (_fitsCanvas(box)) {
        yield (i, box);
      } else {
        result.failed.add(box.item());
      }
    }
  }

  bool _fitsCanvas(WordBox box) =>
      box.width > 0 &&
      box.height > 0 &&
      box.width <= field.width &&
      box.height <= field.height;

  void place(int rank, WordBox box, {List<InkRun>? glyph}) {
    if (_fitsCanvas(box) && (glyph == null || glyph.isNotEmpty)) {
      final first = assigned[rank];
      final core = rank < options.coreWordCount;
      // 以黄金分割比例错开边缘词的起点，避免反复从中心扫描而空出轮廓
      final offset = core
          ? 0.0
          : (rank - options.coreWordCount + 1) * 0.61803398875 % 1;
      for (var i = 0; i < searches.length; i++) {
        final search = searches[(first + i) % searches.length];
        var item = board.place(
          box,
          core ? search.core : search.marginal,
          glyph,
          offset: offset,
        );
        // 等值线遇到边界或鞍点时可能提前结束，补搜分区内剩余空隙
        if (item == null && core) {
          item = board.place(box, search.marginal, null);
        }
        if (item != null) {
          result.success.add(item);
          return;
        }
      }
    }
    result.failed.add(box.item());
  }
}
