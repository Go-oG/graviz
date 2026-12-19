import 'dart:io' show File;

import 'package:flutter_svg/flutter_svg.dart';

export 'dart:io' show File;

BytesLoader createSvgFileLoader(
  Object file,
  SvgTheme? theme,
  ColorMapper? colorMapper,
) {
  return SvgFileLoader(file as File, theme: theme, colorMapper: colorMapper);
}
