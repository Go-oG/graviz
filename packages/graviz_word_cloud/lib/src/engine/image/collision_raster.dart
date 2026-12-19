import 'dart:typed_data';

import '../bitmap.dart';
import '../model.dart';

class CollisionRaster {
  final Uint8List _data;
  final CanvasSize canvasSize;

  CollisionRaster(this.canvasSize)
    : _data = Uint8List(canvasSize.width * canvasSize.height);

  CollisionRaster.fromImage(BitmapImage image)
    : canvasSize = CanvasSize(image.width, image.height),
      _data = Uint8List(image.width * image.height) {
    for (int y = 0; y < canvasSize.height; y++) {
      final rowOffset = y * canvasSize.width;
      for (int x = 0; x < canvasSize.width; x++) {
        final pixel = image.getPixel(x, y);
        if (((pixel >> 24) & 0xFF) != 0) {
          _data[rowOffset + x] = 1;
        }
      }
    }
  }

  CollisionRaster.copy(CollisionRaster other)
    : canvasSize = other.canvasSize,
      _data = Uint8List.fromList(other._data);

  int _computeIndex(int x, int y) {
    if (x < 0 || x >= canvasSize.width) {
      throw ArgumentError('x is out of bounds');
    }
    if (y < 0 || y >= canvasSize.height) {
      throw ArgumentError('y is out of bounds');
    }
    return (y * canvasSize.width) + x;
  }

  void setPixelIsNotTransparent(int x, int y) {
    _data[_computeIndex(x, y)] = 1;
  }

  bool isTransparent(int x, int y) => _data[_computeIndex(x, y)] == 0;

  void mask(CollisionRaster collisionRaster, WordPoint point) {
    final maxHeight = (point.y + collisionRaster.canvasSize.height).clamp(
      0,
      canvasSize.height,
    );
    final maxWidth = (point.x + collisionRaster.canvasSize.width).clamp(
      0,
      canvasSize.width,
    );
    for (int offY = point.y, offY2 = 0; offY < maxHeight; offY++, offY2++) {
      for (int offX = point.x, offX2 = 0; offX < maxWidth; offX++, offX2++) {
        if (!collisionRaster.isTransparent(offX2, offY2)) {
          setPixelIsNotTransparent(offX, offY);
        }
      }
    }
  }

  int nextNotTransparentPixel(int minX, int maxX, int y) {
    if (maxX > canvasSize.width) throw ArgumentError('maxX is out of bounds');
    for (int x = minX; x < maxX; x++) {
      if (!isTransparent(x, y)) {
        return x;
      }
    }
    return -1;
  }
}
