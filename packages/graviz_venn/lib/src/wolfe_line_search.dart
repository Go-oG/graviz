
import 'model.dart' show CGResult;
import 'venn_util.dart';

abstract class WolfeLineSearch {
  static double search(
    double Function(List<double> x, List<double> fxprime) fun,
    List<double> pk,
    CGResult current,
    CGResult next,
    double a, {
    double c1 = 1e-6,
    double c2 = 0.1,
  }) {
    final phi0 = current.fx;
    final phiPrime0 = VennUtil.dot(current.fxPrime, pk);
    double phi = phi0;
    double phiOld = phi0;
    double phiPrime = phiPrime0;
    double a0 = 0.0;

    if (a == 0) {
      a = 1;
    }

    double zoom(double aLo, double aHigh, double phiLo) {
      for (int iteration = 0; iteration < 16; iteration++) {
        a = (aLo + aHigh) / 2;
        VennUtil.weightedSum(next.x, 1, current.x, a, pk);
        phi = next.fx = fun(next.x, next.fxPrime);
        phiPrime = VennUtil.dot(next.fxPrime, pk);

        if (phi > phi0 + c1 * a * phiPrime0 || phi >= phiLo) {
          aHigh = a;
        } else {
          if (phiPrime.abs() <= -c2 * phiPrime0) {
            return a;
          }
          if (phiPrime * (aHigh - aLo) >= 0) {
            aHigh = aLo;
          }
          aLo = a;
          phiLo = phi;
        }
      }
      return 0.0;
    }

    for (int iteration = 0; iteration < 10; iteration++) {
      VennUtil.weightedSum(next.x, 1, current.x, a, pk);
      phi = next.fx = fun(next.x, next.fxPrime);
      phiPrime = VennUtil.dot(next.fxPrime, pk);
      if (phi > phi0 + c1 * a * phiPrime0 || (iteration > 0 && phi >= phiOld)) {
        return zoom(a0, a, phiOld);
      }
      if (phiPrime.abs() <= -c2 * phiPrime0) {
        return a;
      }

      if (phiPrime >= 0) {
        return zoom(a, a0, phi);
      }

      phiOld = phi;
      a0 = a;
      a *= 2;
    }

    return a;
  }
}
