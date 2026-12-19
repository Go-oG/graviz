import 'image/collision_raster.dart';
import 'model.dart';

abstract class Collidable {
  bool collide(Collidable other);

  WordPoint getPosition();

  CanvasSize getCanvasSize();

  CollisionRaster getCollisionRaster();
}

class RectPixelCollidable implements Collidable {
  static final _checker = PixelCollisionChecker();

  final WordPoint position;
  final CollisionRaster collisionRaster;

  RectPixelCollidable(this.collisionRaster, this.position);

  @override
  bool collide(Collidable other) => _checker.collide(this, other);

  @override
  CanvasSize getCanvasSize() => collisionRaster.canvasSize;

  @override
  WordPoint getPosition() => position;

  @override
  CollisionRaster getCollisionRaster() => collisionRaster;
}

abstract interface class CollisionChecker {
  bool collide(Collidable c1, Collidable c2);
}

class RectCollisionChecker implements CollisionChecker {
  @override
  bool collide(Collidable c1, Collidable c2) {
    final p1 = c1.getPosition();
    final p2 = c2.getPosition();

    if ((p1.x + c1.getCanvasSize().width < p2.x) ||
        (p2.x + c2.getCanvasSize().width < p1.x)) {
      return false;
    }
    if ((p1.y + c1.getCanvasSize().height < p2.y) ||
        (p2.y + c2.getCanvasSize().height < p1.y)) {
      return false;
    }
    return true;
  }
}

class PixelCollisionChecker implements CollisionChecker {
  static final _rectangleChecker = RectCollisionChecker();

  const PixelCollisionChecker();

  @override
  bool collide(Collidable c1, Collidable c2) {
    if (!_rectangleChecker.collide(c1, c2)) {
      return false;
    }

    final p1 = c1.getPosition();
    final p2 = c2.getPosition();
    final raster1 = c1.getCollisionRaster();
    final raster2 = c2.getCollisionRaster();

    final startX = p1.x > p2.x ? p1.x : p2.x;
    final endX =
        (p1.x + c1.getCanvasSize().width) < (p2.x + c2.getCanvasSize().width)
        ? (p1.x + c1.getCanvasSize().width)
        : (p2.x + c2.getCanvasSize().width);
    final startY = p1.y > p2.y ? p1.y : p2.y;
    final endY =
        (p1.y + c1.getCanvasSize().height) < (p2.y + c2.getCanvasSize().height)
        ? (p1.y + c1.getCanvasSize().height)
        : (p2.y + c2.getCanvasSize().height);

    final endX1 = endX - p1.x;
    final endX2 = endX - p2.x;
    final stop1 = p1.x - 1;
    final stop2 = p2.x - 1;
    final stepSize = (((endY - startY) / 3).floor()) + 1;

    for (int i = stepSize - 1; i >= 0; i--) {
      for (int y = startY + i; y < endY; y += stepSize) {
        final y1 = y - p1.y;
        int a1 =
            p1.x + raster1.nextNotTransparentPixel(startX - p1.x, endX1, y1);
        if (a1 == stop1) continue;

        final y2 = y - p2.y;
        int a2 =
            p2.x + raster2.nextNotTransparentPixel(startX - p2.x, endX2, y2);
        if (a2 == stop2) continue;

        while (true) {
          if (a1 > a2) {
            a2 = p2.x + raster2.nextNotTransparentPixel(a1 - p2.x, endX2, y2);
            if (a2 == stop2) break;
          } else if (a1 < a2) {
            a1 = p1.x + raster1.nextNotTransparentPixel(a2 - p1.x, endX1, y1);
            if (a1 == stop1) break;
          } else {
            return true;
          }
        }
      }
    }
    return false;
  }
}
