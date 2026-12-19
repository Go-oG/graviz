import 'bitmap.dart';
import 'image/collision_raster.dart';
import 'word.dart';

abstract interface class Padder {
  void pad(Word word, int padding);
}

class RectPadder implements Padder {
  @override
  void pad(Word word, int padding) {
    if (padding <= 0) return;
    final image = word.bufferedImage;
    final width = image.width + (padding * 2);
    final height = image.height + (padding * 2);
    final newImage = BitmapImage(width, height, 0x00000000);
    newImage.drawImage(image, padding, padding);
    word.setBufferedImage(newImage);
  }
}

class PixelPadder implements Padder {
  final RectPadder _rectanglePadder = RectPadder();

  @override
  void pad(Word word, int padding) {
    if (padding <= 0) return;
    _rectanglePadder.pad(word, padding);

    final collisionRaster = word.getCollisionRaster();
    final originalRaster = CollisionRaster.copy(collisionRaster);
    final width = originalRaster.canvasSize.width;
    final height = originalRaster.canvasSize.height;

    final pixelsSetInPaddingPerColumn = List<int>.filled(width, 0);
    for (int x = 0; x < width; x++) {
      pixelsSetInPaddingPerColumn[x] = _countNotTransparentPixels(
        originalRaster,
        0,
        (padding < (height - 1)) ? padding : (height - 1),
        x,
      );
    }

    for (int y = 0; y < height; y++) {
      if (y - padding >= 0) {
        final line = y - padding;
        int set = -1;
        while ((set = originalRaster.nextNotTransparentPixel(
              set + 1,
              width,
              line,
            )) !=
            -1) {
          pixelsSetInPaddingPerColumn[set]--;
        }
      }
      if (y > 0 && y + padding < height) {
        final line = y + padding;
        int set = -1;
        while ((set = originalRaster.nextNotTransparentPixel(
              set + 1,
              width,
              line,
            )) !=
            -1) {
          pixelsSetInPaddingPerColumn[set]++;
        }
      }

      int pixelsSetInPaddingArea = 0;
      for (
        int x = 0, n = (padding < (width - 1)) ? padding : (width - 1);
        x < n;
        x++
      ) {
        pixelsSetInPaddingArea += pixelsSetInPaddingPerColumn[x];
      }

      for (int x = 0; x < width; x++) {
        if (x - padding >= 0) {
          pixelsSetInPaddingArea -= pixelsSetInPaddingPerColumn[x - padding];
        }
        if (x > 0 && x + padding < width) {
          pixelsSetInPaddingArea += pixelsSetInPaddingPerColumn[x + padding];
        }
        if (pixelsSetInPaddingArea > 0) {
          collisionRaster.setPixelIsNotTransparent(x, y);
        }
      }
    }
  }

  int _countNotTransparentPixels(
    CollisionRaster originalRaster,
    int minY,
    int maxY,
    int x,
  ) {
    int n = 0;
    for (int y = minY; y <= maxY; y++) {
      if (!originalRaster.isTransparent(x, y)) n++;
    }
    return n;
  }
}
