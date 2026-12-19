import 'package:flutter/painting.dart';

typedef File = Object;

ImageProvider createFileImage(File file, double scale) {
  throw UnsupportedError('当前平台不支持本地图片文件，请使用 ImageShapeSpec.memory 或 ImageShapeSpec.assets');
}
