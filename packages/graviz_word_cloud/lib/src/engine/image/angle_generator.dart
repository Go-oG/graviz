import 'dart:math' as math;

class AngleGenerator {
  final int steps;
  final List<double> _thetas;
  int _next = 0;
  final math.Random _random = math.Random();

  AngleGenerator()
      : steps = 3,
        _thetas = _calculateThetas(-90, 90, 3);

  AngleGenerator.degrees(int degrees)
      : steps = 1,
        _thetas = [degrees * (math.pi / 180.0)];

  AngleGenerator.range(double fromDegrees, double toDegrees, this.steps)
      : _thetas = _calculateThetas(fromDegrees, toDegrees, steps);

  AngleGenerator.fromList(List<double> degrees)
      : steps = degrees.length,
        _thetas = List<double>.from(degrees);

  double next() => _thetas[(_next++) % steps];

  double randomNext() => _thetas[_random.nextInt(steps)];

  static List<double> _calculateThetas(double from, double to, int steps) {
    if (steps <= 1) return [from * (math.pi / 180.0)];
    final stepSize = (to - from) / (steps - 1);
    return List<double>.generate(steps, (i) => (from + (i * stepSize)) * (math.pi / 180.0));
  }
}
