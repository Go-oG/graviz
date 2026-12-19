import 'dart:async';
import 'dart:typed_data';

import 'package:graviz/graviz.dart';
import 'package:graviz_lottie/graviz_lottie.dart';
import 'package:lottie/lottie.dart';

import 'lottie_file_loader_io.dart'
    if (dart.library.js_interop) 'lottie_file_loader_stub.dart';

Future<Shape?> lottieShapeBuilder(
  MarkView view,
  ShapeSpec type,
  ShapeDesc desc,
) async {
  if (type is! LottieShapeSpec) {
    return null;
  }
  final composition = await type.load();
  if (composition == null) {
    logW("Not load lottie:$type");
    return null;
  }
  final rect = desc.boundary.asRect;
  return LottieShape(
    composition: composition,
    context: view.context,
    duration: composition.duration,
    centerX: rect.center.dx,
    centerY: rect.center.dy,
    width: rect.width,
    height: rect.height,
    repaint: () => desc.element?.invalidate(),
  );
}

class LottieShapeSpec extends ShapeSpec {
  late final LottieSrcType sourceType;
  late final Object value;

  /// 从本地文件读取动画，Web 端请使用 [LottieShapeSpec.memory]、[LottieShapeSpec.assets] 或 [LottieShapeSpec.network]
  LottieShapeSpec.file(File file) : super("lottie") {
    sourceType = LottieSrcType.file;
    value = file;
  }

  LottieShapeSpec.assets(String assetsPath) : super("lottie") {
    sourceType = LottieSrcType.assets;
    value = assetsPath;
  }

  LottieShapeSpec.network(String url) : super("lottie") {
    sourceType = LottieSrcType.url;
    value = url;
  }

  LottieShapeSpec.memory(ByteData data) : super("lottie") {
    sourceType = LottieSrcType.bytes;
    value = data;
  }

  Future<LottieComposition?>? _compositionFuture;

  ///解析并缓存 Lottie 资源；同一 ShapeSpec 被多个元素复用时不再重复解码
  Future<LottieComposition?> load() {
    final cached = _compositionFuture;
    if (cached != null) {
      return cached;
    }
    final future = _load();
    _compositionFuture = future;
    return future;
  }

  Future<LottieComposition?> _load() async {
    try {
      final composition = await _loadComposition();
      if (composition == null) {
        _compositionFuture = null;
      }
      return composition;
    } catch (_) {
      _compositionFuture = null;
      rethrow;
    }
  }

  Future<LottieComposition?> _loadComposition() async {
    if (sourceType == LottieSrcType.file) {
      return await loadLottieFile(value);
    }
    if (sourceType == LottieSrcType.bytes) {
      return LottieComposition.fromByteData(value as ByteData);
    }
    final path = value as String;
    if (sourceType == LottieSrcType.assets) {
      return await AssetLottie(path).load();
    }
    return await NetworkLottie(path).load();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      super == other &&
          other is LottieShapeSpec &&
          runtimeType == other.runtimeType &&
          value == other.value &&
          name == other.name;

  @override
  int get hashCode => Object.hash(name, value);

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) async {
    final composition = await load();
    if (composition == null) {
      logW("Not load lottie:$this");
      return EmptyShape();
    }
    final rect = desc.boundary.asRect;
    return LottieShape(
      composition: composition,
      context: view.context,
      duration: composition.duration,
      centerX: rect.center.dx,
      centerY: rect.center.dy,
      width: rect.width,
      height: rect.height,
      repaint: () => desc.element?.invalidate(),
    );
  }
}

enum LottieSrcType { assets, file, url, bytes }
