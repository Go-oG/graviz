import 'dart:typed_data';
import 'dart:ui';

class BitmapImage {
  final int width;
  final int height;
  final Uint32List _pixels;

  BitmapImage(this.width, this.height, [int fill = 0x00000000])
    : _pixels = Uint32List(width * height) {
    if (fill != 0) {
      _pixels.fillRange(0, _pixels.length, fill);
    }
  }

  int getPixel(int x, int y) => _pixels[(y * width) + x];

  void setPixel(int x, int y, int argb) {
    _pixels[(y * width) + x] = argb;
  }

  ///从 RGBA 字节流提取 alpha 通道写入每个像素，避免逐像素 ByteData 读取
  void setAlphaMaskFromRgba(Uint8List rgba) {
    final count = width * height;
    for (var i = 0; i < count; i++) {
      _pixels[i] = rgba[i * 4 + 3] << 24;
    }
  }

  void fillRect(int left, int top, int w, int h, Color color) {
    final argb = color.toARGB32();
    final right = left + w;
    final bottom = top + h;
    for (int y = top; y < bottom; y++) {
      if (y < 0 || y >= height) continue;
      final rowOffset = y * width;
      for (int x = left; x < right; x++) {
        if (x < 0 || x >= width) continue;
        _pixels[rowOffset + x] = argb;
      }
    }
  }

  void drawImage(BitmapImage src, int offsetX, int offsetY) {
    for (int y = 0; y < src.height; y++) {
      final dy = offsetY + y;
      if (dy < 0 || dy >= height) continue;
      final srcRowOffset = y * src.width;
      final dstRowOffset = dy * width;
      for (int x = 0; x < src.width; x++) {
        final dx = offsetX + x;
        if (dx < 0 || dx >= width) continue;
        final pixel = src._pixels[srcRowOffset + x];
        if (((pixel >> 24) & 0xFF) == 0) continue;
        _pixels[dstRowOffset + dx] = pixel;
      }
    }
  }
}
