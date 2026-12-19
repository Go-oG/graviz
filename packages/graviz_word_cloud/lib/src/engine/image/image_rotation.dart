import 'dart:math' as math;

import '../bitmap.dart';

class ImageRotation {
  ImageRotation._();

  static BitmapImage rotate90(BitmapImage image) => rotate(image, math.pi / 2);

  static BitmapImage rotateMinus90(BitmapImage image) =>
      rotate(image, -math.pi / 2);

  static BitmapImage rotate(BitmapImage image, double theta) {
    if (theta == 0.0) return image;

    final sinTheta = math.sin(theta).abs();
    final cosTheta = math.cos(theta).abs();
    final width = image.width;
    final height = image.height;
    final newWidth = (width * cosTheta + height * sinTheta).ceil();
    final newHeight = (height * cosTheta + width * sinTheta).ceil();

    final result = BitmapImage(newWidth, newHeight, 0x00000000);
    final cx = width / 2.0;
    final cy = height / 2.0;
    final ncx = newWidth / 2.0;
    final ncy = newHeight / 2.0;

    final cosR = math.cos(-theta);
    final sinR = math.sin(-theta);

    for (int y = 0; y < newHeight; y++) {
      for (int x = 0; x < newWidth; x++) {
        final dx = x - ncx;
        final dy = y - ncy;
        final sx = (dx * cosR - dy * sinR + cx).round();
        final sy = (dx * sinR + dy * cosR + cy).round();
        if (sx >= 0 && sx < width && sy >= 0 && sy < height) {
          result.setPixel(x, y, image.getPixel(sx, sy));
        }
      }
    }
    return result;
  }
}
