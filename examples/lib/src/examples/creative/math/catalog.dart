import '../../../model/base.dart';
import 'aizawa.dart' as e13;
import 'barnsley_fern.dart' as e7;
import 'chladni.dart' as e10;
import 'clifford.dart' as e5;
import 'gray_scott.dart' as e11;
import 'guilloche.dart' as e1;
import 'harmonograph.dart' as e2;
import 'ikeda.dart' as e6;
import 'lissajous.dart' as e0;
import 'lorenz.dart' as e12;
import 'mandelbrot.dart' as e8;
import 'newton_fractal.dart' as e9;
import 'phyllotaxis.dart' as e4;
import 'superformula.dart' as e3;
import 'thomas.dart' as e14;
import 'torus_knot.dart' as e15;

final mathsGroup = ExampleGroup('数学图形', [
  e0.lissajousExample,
  e1.guillocheExample,
  e2.harmonographExample,
  e3.superformulaExample,
  e4.phyllotaxisExample,
  e5.cliffordExample,
  e6.ikedaExample,
  e7.barnsleyFernExample,
  e8.mandelbrotExample,
  e9.newtonFractalExample,
  e10.chladniExample,
  e11.grayScottExample,
  e12.lorenzExample,
  e13.aizawaExample,
  e14.thomasExample,
  e15.torusKnotExample,
]);
