import 'dart:math';

import 'model.dart';
import 'venn_util.dart';
import 'wolfe_line_search.dart';

abstract class CG {
  static CGResult conjugateGradient(
    double Function(List<double>, List<double>) fun,
    List<double> initial, {
    int? maxIterations,
    List<Map<String, dynamic>>? history,
  }) {
    maxIterations ??= initial.length * 20;

    CGResult current = CGResult(
      x: List.from(initial),
      fx: 0.0,
      fxPrime: List.from(initial),
    );
    CGResult next = CGResult(
      x: List.from(initial),
      fx: 0.0,
      fxPrime: List.from(initial),
    );

    final List<double> yk = List.from(initial);
    double a = 1.0;
    current.fx = fun(current.x, current.fxPrime);
    List<double> pk = List.from(current.fxPrime);
    VennUtil.scale(pk, current.fxPrime, -1);

    for (int i = 0; i < maxIterations; i++) {
      a = WolfeLineSearch.search(fun, pk, current, next, a);
      if (history != null) {
        history.add({
          'x': List.from(current.x),
          'fx': current.fx,
          'fxprime': List.from(current.fxPrime),
          'alpha': a,
        });
      }

      if (a == 0.0) {
        VennUtil.scale(pk, current.fxPrime, -1.0);
      } else {
        VennUtil.weightedSum(yk, 1, next.fxPrime, -1, current.fxPrime);
        final deltaK = VennUtil.dot(current.fxPrime, current.fxPrime);
        final betaK = max(0.0, VennUtil.dot(yk, next.fxPrime) / deltaK);
        VennUtil.weightedSum(pk, betaK, pk, -1.0, next.fxPrime);
        final temp = current;
        current = next;
        next = temp;
      }

      if (VennUtil.norm2(current.fxPrime) <= 1e-5) {
        break;
      }
    }

    if (history != null) {
      history.add({
        'x': List.from(current.x),
        'fx': current.fx,
        'fxprime': List.from(current.fxPrime),
        'alpha': a,
      });
    }
    return current;
  }
}
