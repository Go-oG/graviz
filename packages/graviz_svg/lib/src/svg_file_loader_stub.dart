import 'package:flutter_svg/flutter_svg.dart';

typedef File = Object;

BytesLoader createSvgFileLoader(
  Object file,
  SvgTheme? theme,
  ColorMapper? colorMapper,
) {
  throw UnsupportedError(
    '当前平台不支持本地 SVG 文件，请使用 SvgShapeSpec.memory、SvgShapeSpec.assets 或 SvgShapeSpec.str',
  );
}
