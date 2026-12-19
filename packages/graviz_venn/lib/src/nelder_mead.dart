import 'dart:math';

import 'config.dart';
import 'venn_util.dart';

typedef ObjectiveFun = double Function(List<double>);

abstract class NelderMead {
  static NelderMeadResult nelderMead(
    ObjectiveFun fun,
    List<double> x0,
    VennConfig config,
  ) {
    final int maxIterations = config.maxIterations;
    final double nonZeroDelta = config.nonZeroDelta;
    final double zeroDelta = config.zeroDelta;
    final double minErrorDelta = config.minErrorDelta;
    final double minTolerance = config.minTolerance;
    final double rho = config.rho;
    final double chi = config.chi;
    final double psi = config.psi;
    final double sigma = config.sigma;

    final int N = x0.length;
    final List<_NelderSnap> simplex = List.generate(
      N + 1,
      (_) => _NelderSnap([]),
    );

    simplex[0].list = x0;
    simplex[0].fx = fun(x0);
    simplex[0].id = 0;

    for (int i = 0; i < N; i++) {
      final List<double> point = List.from(x0);
      point[i] = (point[i] != 0.0) ? point[i] * nonZeroDelta : zeroDelta;
      simplex[i + 1] = _NelderSnap(point)
        ..fx = fun(point)
        ..id = i + 1;
    }

    void updateSimplex(_NelderSnap value) {
      simplex[N].list = List.from(value.list);
      simplex[N].fx = value.fx;
    }

    final _NelderSnap centroid = _NelderSnap(List.from(x0));
    final _NelderSnap reflected = _NelderSnap(List.from(x0));
    final _NelderSnap expanded = _NelderSnap(List.from(x0));
    final _NelderSnap contracted = _NelderSnap(List.from(x0));

    for (int iteration = 0; iteration < maxIterations; iteration++) {
      simplex.sort((a, b) {
        return a.fx.compareTo(b.fx);
      });

      if (config.history != null) {
        final sortedSimplex = simplex.map((x) {
          final snap = _NelderSnap(List.from(x.list));
          snap.fx = x.fx;
          snap.id = x.id;
          return snap;
        }).toList();
        sortedSimplex.sort((a, b) => a.id.compareTo(b.id));
        config.history!.add(simplex[0].copy());
      }

      double maxDiff = 0.0;

      for (int i = 0; i < N; i++) {
        double v = (simplex[0][i] - simplex[1][i]).abs();
        maxDiff = max(v, maxDiff);
      }

      if ((simplex[0].fx - simplex[N].fx).abs() < minErrorDelta &&
          maxDiff < minTolerance) {
        break;
      }

      for (int i = 0; i < N; i++) {
        centroid[i] = 0.0;
        for (int j = 0; j < N; j++) {
          centroid[i] += simplex[j][i];
        }
        centroid[i] /= N;
      }

      final worst = simplex[N];

      VennUtil.weightedSum(
        reflected.list,
        1 + rho,
        centroid.list,
        -rho,
        worst.list,
      );
      reflected.fx = fun(reflected.list);

      if (reflected.fx < simplex[0].fx) {
        VennUtil.weightedSum(
          expanded.list,
          1 + chi,
          centroid.list,
          -chi,
          worst.list,
        );
        expanded.fx = fun(expanded.list);

        if (expanded.fx < reflected.fx) {
          updateSimplex(expanded);
        } else {
          updateSimplex(reflected);
        }
      } else if (reflected.fx >= simplex[N - 1].fx) {
        bool shouldReduce = false;
        if (reflected.fx > worst.fx) {
          VennUtil.weightedSum(
            contracted.list,
            1 + psi,
            centroid.list,
            -psi,
            worst.list,
          );
          contracted.fx = fun(contracted.list);
          if (contracted.fx < worst.fx) {
            updateSimplex(contracted);
          } else {
            shouldReduce = true;
          }
        } else {
          VennUtil.weightedSum(
            contracted.list,
            1 - psi * rho,
            centroid.list,
            psi * rho,
            worst.list,
          );
          contracted.fx = fun(contracted.list);
          if (contracted.fx < reflected.fx) {
            updateSimplex(contracted);
          } else {
            shouldReduce = true;
          }
        }

        if (shouldReduce) {
          if (sigma >= 1) break;
          for (int i = 1; i <= N; i++) {
            VennUtil.weightedSum(
              simplex[i].list,
              1 - sigma,
              simplex[0].list,
              sigma,
              simplex[i].list,
            );
            simplex[i].fx = fun(simplex[i].list);
          }
        }
      } else {
        updateSimplex(reflected);
      }
    }

    simplex.sort((a, b) => a.fx.compareTo(b.fx));

    return NelderMeadResult(x: simplex[0].list, fx: simplex[0].fx);
  }
}

final class _NelderSnap {
  List<double> list;
  double fx = 0;
  int id = 0;

  _NelderSnap(this.list);

  Map<String, dynamic> copy() {
    return {"x": List.from(list), "fx": fx, "id": id};
  }

  double operator [](int index) => list[index];

  void operator []=(int index, double v) => list[index] = v;
}

final class NelderMeadResult {
  final List<double> x;
  final double fx;

  const NelderMeadResult({required this.fx, required this.x});
}
