import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart';

import 'file_image_io.dart' if (dart.library.js_interop) 'file_image_stub.dart';

class ImageShapeSpec extends ShapeSpec {
  final ImageProvider provider;
  final Rect? sourceRect;
  final BoxFit fit;
  final Alignment alignment;
  final FilterQuality filterQuality;
  final ImageConfiguration imageConfiguration;

  ImageShapeSpec.provider(
    this.provider, {
    this.sourceRect,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.filterQuality = FilterQuality.low,
    this.imageConfiguration = ImageConfiguration.empty,
  }) : super("image");

  ImageShapeSpec.assets(
    String assetName, {
    AssetBundle? bundle,
    String? package,
    Rect? sourceRect,
    BoxFit fit = BoxFit.contain,
    Alignment alignment = Alignment.center,
    FilterQuality filterQuality = FilterQuality.low,
    ImageConfiguration imageConfiguration = ImageConfiguration.empty,
  }) : this.provider(
         AssetImage(assetName, bundle: bundle, package: package),
         sourceRect: sourceRect,
         fit: fit,
         alignment: alignment,
         filterQuality: filterQuality,
         imageConfiguration: imageConfiguration,
       );

  /// 从本地文件读取图片，Web 端请使用 [ImageShapeSpec.memory] 或 [ImageShapeSpec.assets]
  ImageShapeSpec.file(
    File file, {
    double scale = 1.0,
    Rect? sourceRect,
    BoxFit fit = BoxFit.contain,
    Alignment alignment = Alignment.center,
    FilterQuality filterQuality = FilterQuality.low,
    ImageConfiguration imageConfiguration = ImageConfiguration.empty,
  }) : this.provider(
         createFileImage(file, scale),
         sourceRect: sourceRect,
         fit: fit,
         alignment: alignment,
         filterQuality: filterQuality,
         imageConfiguration: imageConfiguration,
       );

  ImageShapeSpec.memory(
    Uint8List bytes, {
    double scale = 1.0,
    Rect? sourceRect,
    BoxFit fit = BoxFit.contain,
    Alignment alignment = Alignment.center,
    FilterQuality filterQuality = FilterQuality.low,
    ImageConfiguration imageConfiguration = ImageConfiguration.empty,
  }) : this.provider(
         MemoryImage(bytes, scale: scale),
         sourceRect: sourceRect,
         fit: fit,
         alignment: alignment,
         filterQuality: filterQuality,
         imageConfiguration: imageConfiguration,
       );

  ImageShapeSpec.network(
    String url, {
    double scale = 1.0,
    Map<String, String>? headers,
    Rect? sourceRect,
    BoxFit fit = BoxFit.contain,
    Alignment alignment = Alignment.center,
    FilterQuality filterQuality = FilterQuality.low,
    ImageConfiguration imageConfiguration = ImageConfiguration.empty,
  }) : this.provider(
         NetworkImage(url, scale: scale, headers: headers),
         sourceRect: sourceRect,
         fit: fit,
         alignment: alignment,
         filterQuality: filterQuality,
         imageConfiguration: imageConfiguration,
       );

  FutureOr<ui.Image> load(Size size) {
    final configuration = imageConfiguration.copyWith(size: size);
    return _loadProviderImage(provider, configuration);
  }

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) async {
    final rect = desc.boundary.asRect;
    try {
      final image = await load(rect.size);
      return ImageShape(
        image: image,
        position: rect,
        sourceRect: sourceRect,
        fit: fit,
        alignment: alignment,
        filterQuality: filterQuality,
        disposeImage: true,
      );
    } catch (e, s) {
      logW("Not load image:$this", s);
      return EmptyShape();
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      super == other &&
          other is ImageShapeSpec &&
          runtimeType == other.runtimeType &&
          provider == other.provider &&
          sourceRect == other.sourceRect &&
          fit == other.fit &&
          alignment == other.alignment &&
          filterQuality == other.filterQuality &&
          imageConfiguration == other.imageConfiguration &&
          name == other.name;

  @override
  int get hashCode => Object.hash(name, provider, sourceRect, fit, alignment, filterQuality, imageConfiguration);
}

FutureOr<ui.Image> _loadProviderImage(ImageProvider provider, ImageConfiguration configuration) {
  final completer = Completer<ui.Image>();
  final stream = provider.resolve(configuration);
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (imageInfo, synchronousCall) {
      if (completer.isCompleted) {
        imageInfo.dispose();
        return;
      }
      final image = imageInfo.image.clone();
      imageInfo.dispose();
      stream.removeListener(listener);
      completer.complete(image);
    },
    onError: (exception, stackTrace) {
      if (completer.isCompleted) {
        return;
      }
      stream.removeListener(listener);
      completer.completeError(exception, stackTrace);
    },
  );
  stream.addListener(listener);
  return completer.future;
}

class ImageShape extends Shape with ShapeMixin {
  @override
  bool get supportsPathMorph => false;

  final ui.Image image;
  final Rect position;
  final Rect? sourceRect;
  final BoxFit fit;
  final Alignment alignment;
  final FilterQuality filterQuality;
  final bool disposeImage;

  ImageShape({
    required this.image,
    required this.position,
    this.sourceRect,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.filterQuality = FilterQuality.low,
    this.disposeImage = false,
  });

  late final _paint = Paint()
    ..isAntiAlias = true
    ..filterQuality = filterQuality;

  late final _imageSize = Size(image.width.toDouble(), image.height.toDouble());

  /// 图片布局参数固定，适配和对齐计算仅在首次绘制时执行
  late final (Rect, Rect)? _imageRects = _fitImage();

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => position.contains2(point, epsilon: accuracy);

  (Rect, Rect)? _fitImage() {
    final outputSize = position.size;
    if (_imageSize.isEmpty || outputSize.isEmpty) {
      return null;
    }

    final inputRect = sourceRect ?? Offset.zero & _imageSize;
    if (inputRect.isEmpty) {
      return null;
    }
    final fitted = applyBoxFit(fit, inputRect.size, outputSize);
    if (fitted.source.isEmpty || fitted.destination.isEmpty) {
      return null;
    }

    return (alignment.inscribe(fitted.source, inputRect), alignment.inscribe(fitted.destination, position));
  }

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    final rects = _imageRects;
    if (rects == null) {
      return;
    }
    final saveCount = canvas.getSaveCount();
    canvas.save();
    canvas.clipRect(position);
    canvas.drawImageRect(image, rects.$1, rects.$2, _paint);
    canvas.restoreToCount(saveCount);
  }

  @override
  Boundary onBoundary() => RectBoundary.fromRect(position);

  @override
  List<Curve?> onBuildSegments() => const [];

  @override
  Path? lerp(covariant ImageShape end, double t) => null;

  @override
  void dispose() {
    if (disposeImage) {
      image.dispose();
    }
    super.dispose();
  }
}
