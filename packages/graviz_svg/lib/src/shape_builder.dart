import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_svg/graviz_svg.dart';

import 'svg_file_loader_io.dart'
    if (dart.library.js_interop) 'svg_file_loader_stub.dart';

class SvgShapeSpec extends ShapeSpec {
  final SvgTheme? theme;
  final ColorMapper? colorMapper;
  final BoxFit fit;
  late final SvgSrcType svgType;
  late final Object value;

  /// 从本地文件读取 SVG，Web 端请使用 [SvgShapeSpec.memory]、[SvgShapeSpec.assets] 或 [SvgShapeSpec.str]
  SvgShapeSpec.file(
    File file, {
    this.fit = BoxFit.contain,
    this.theme,
    this.colorMapper,
  }) : super("svg") {
    svgType = SvgSrcType.file;
    value = file;
  }

  SvgShapeSpec.assets(
    String assetsPath, {
    this.fit = BoxFit.contain,
    this.theme,
    this.colorMapper,
  }) : super("svg") {
    svgType = SvgSrcType.assets;
    value = assetsPath;
  }

  SvgShapeSpec.str(
    String data, {
    this.fit = BoxFit.contain,
    this.theme,
    this.colorMapper,
  }) : super("svg") {
    svgType = SvgSrcType.string;
    value = data;
  }

  SvgShapeSpec.memory(
    Uint8List data, {
    this.fit = BoxFit.contain,
    this.theme,
    this.colorMapper,
  }) : super("svg") {
    svgType = SvgSrcType.bytes;
    value = data;
  }

  Future<PictureInfo?> load(SvgTheme? theme, ColorMapper? colorMapper) async {
    final loader = _loader(theme, colorMapper);
    return vg.loadPicture(loader, null);
  }

  BytesLoader _loader(SvgTheme? theme, ColorMapper? colorMapper) {
    if (svgType == SvgSrcType.assets) {
      return SvgAssetLoader(
        value as String,
        theme: theme,
        colorMapper: colorMapper,
      );
    }
    if (svgType == SvgSrcType.file) {
      return createSvgFileLoader(value, theme, colorMapper);
    }
    if (svgType == SvgSrcType.bytes) {
      return SvgBytesLoader(
        value as Uint8List,
        theme: theme,
        colorMapper: colorMapper,
      );
    }
    return SvgStringLoader(
      value as String,
      theme: theme,
      colorMapper: colorMapper,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      super == other &&
          other is SvgShapeSpec &&
          runtimeType == other.runtimeType &&
          svgType == other.svgType &&
          value == other.value &&
          name == other.name;

  @override
  int get hashCode => Object.hash(name, value, svgType);

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) async {
    final picture = await load(theme, colorMapper);
    if (picture == null) {
      logW("Not load Svg:$this");
      return EmptyShape();
    }
    final rect = desc.boundary.asRect;
    return SvgShape(picture: picture, fit: fit, position: rect);
  }
}

enum SvgSrcType { assets, file, string, bytes }
