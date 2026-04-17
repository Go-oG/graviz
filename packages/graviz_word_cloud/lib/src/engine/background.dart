import 'collide.dart';
import 'image/collision_raster.dart';
import 'model.dart';

abstract class Background {
  void mask(RectPixelCollidable backgroundCollidable);
}

class CircleBackground implements Background {
  final int radius;
  final WordPoint position;

  CircleBackground(this.radius) : position = WordPoint(0, 0);

  @override
  void mask(RectPixelCollidable background) {
    final d = background.getCanvasSize();
    final raster = background.getCollisionRaster();
    for (int y = 0; y < d.height; y++) {
      for (int x = 0; x < d.width; x++) {
        if (!_inCircle(x, y)) {
          raster.setPixelIsNotTransparent(position.x + x, position.y + y);
        }
      }
    }
  }

  bool _inCircle(int x, int y) {
    final cx = position.x + x - radius;
    final cy = position.y + y - radius;
    return (cx * cx) + (cy * cy) <= radius * radius;
  }
}

class PixelBoundaryBackground implements Background {
  final CollisionRaster collisionRaster;
  final WordPoint position = WordPoint(0, 0);

  PixelBoundaryBackground.fromRaster(this.collisionRaster);

  @override
  void mask(RectPixelCollidable background) {
    final shapeDimension = collisionRaster.canvasSize;
    final backgroundDimension = background.getCanvasSize();

    final minY = position.y > 0 ? position.y : 0;
    final minX = position.x > 0 ? position.x : 0;
    final maxY = shapeDimension.height - position.y - 1;
    final maxX = shapeDimension.width - position.x - 1;

    final raster = background.getCollisionRaster();
    for (int y = 0; y < backgroundDimension.height; y++) {
      if (y < minY || y > maxY) {
        for (int x = 0; x < backgroundDimension.width; x++) {
          raster.setPixelIsNotTransparent(position.x + x, position.y + y);
        }
      } else {
        for (int x = 0; x < backgroundDimension.width; x++) {
          if (x < minX || x > maxX || collisionRaster.isTransparent(x, y)) {
            raster.setPixelIsNotTransparent(position.x + x, position.y + y);
          }
        }
      }
    }
  }
}

class RectangleBackground implements Background {
  final WordPoint position;
  final CanvasSize dimension;

  RectangleBackground(this.dimension) : position = WordPoint(0, 0);

  RectangleBackground.withPosition(this.position, this.dimension);

  @override
  void mask(RectPixelCollidable background) {
    final minY = position.y < 0 ? 0 : position.y;
    final minX = position.x < 0 ? 0 : position.x;
    final maxY = dimension.height + position.y - 1;
    final maxX = dimension.width + position.x - 1;

    final backgroundDimension = background.getCanvasSize();
    final raster = background.getCollisionRaster();
    for (int y = 0; y < backgroundDimension.height; y++) {
      for (int x = 0; x < backgroundDimension.width; x++) {
        if ((y < minY) || (y > maxY) || (x < minX) || (x > maxX)) {
          raster.setPixelIsNotTransparent(x, y);
        }
      }
    }
  }
}
