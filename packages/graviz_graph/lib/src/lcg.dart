abstract class LCG {
  double lcg();
}

class DefaultLCG implements LCG {
  static const int _ka = 1664525;
  static const int _kc = 1013904223;
  static const int _km = 4294967296;
  double s = 1;

  @override
  double lcg() {
    s = (_ka * s + _kc) % _km;
    return s / _km;
  }
}
