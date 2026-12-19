import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz_scale/graviz_scale.dart';
import 'package:graviz_scale/src/color/colors.dart';

import '../utils.dart' show wrapT;

/// D3 常用调色板集合
final class Palette {
  Palette._();

  /// 分类色板
  static const List<Color> schemeCategory10 = [
    Color(0xff1f77b4),
    Color(0xffff7f0e),
    Color(0xff2ca02c),
    Color(0xffd62728),
    Color(0xff9467bd),
    Color(0xff8c564b),
    Color(0xffe377c2),
    Color(0xff7f7f7f),
    Color(0xffbcbd22),
    Color(0xff17becf),
  ];
  static const List<Color> schemeObservable10 = [
    Color(0xff4269d0),
    Color(0xffefb118),
    Color(0xffff725c),
    Color(0xff6cc5b0),
    Color(0xff3ca951),
    Color(0xffff8ab7),
    Color(0xffa463f2),
    Color(0xff97bbf5),
    Color(0xff9c6b4e),
    Color(0xff9498a0),
  ];
  static const List<Color> schemeTableau10 = [
    Color(0xff4e79a7),
    Color(0xfff28e2c),
    Color(0xffe15759),
    Color(0xff76b7b2),
    Color(0xff59a14f),
    Color(0xffedc949),
    Color(0xffaf7aa1),
    Color(0xffff9da7),
    Color(0xff9c755f),
    Color(0xffbab0ab),
  ];
  static const List<Color> schemeAccent = [
    Color(0xff7fc97f),
    Color(0xffbeaed4),
    Color(0xfffdc086),
    Color(0xffffff99),
    Color(0xff386cb0),
    Color(0xfff0027f),
    Color(0xffbf5b17),
    Color(0xff666666),
  ];
  static const List<Color> schemeDark2 = [
    Color(0xff1b9e77),
    Color(0xffd95f02),
    Color(0xff7570b3),
    Color(0xffe7298a),
    Color(0xff66a61e),
    Color(0xffe6ab02),
    Color(0xffa6761d),
    Color(0xff666666),
  ];
  static const List<Color> schemePaired = [
    Color(0xffa6cee3),
    Color(0xff1f78b4),
    Color(0xffb2df8a),
    Color(0xff33a02c),
    Color(0xfffb9a99),
    Color(0xffe31a1c),
    Color(0xfffdbf6f),
    Color(0xffff7f00),
    Color(0xffcab2d6),
    Color(0xff6a3d9a),
    Color(0xffffff99),
    Color(0xffb15928),
  ];
  static const List<Color> schemePastel1 = [
    Color(0xfffbb4ae),
    Color(0xffb3cde3),
    Color(0xffccebc5),
    Color(0xffdecbe4),
    Color(0xfffed9a6),
    Color(0xffffffcc),
    Color(0xffe5d8bd),
    Color(0xfffddaec),
    Color(0xfff2f2f2),
  ];
  static const List<Color> schemePastel2 = [
    Color(0xffb3e2cd),
    Color(0xfffdcdac),
    Color(0xffcbd5e8),
    Color(0xfff4cae4),
    Color(0xffe6f5c9),
    Color(0xfffff2ae),
    Color(0xfff1e2cc),
    Color(0xffcccccc),
  ];
  static const List<Color> schemeSet1 = [
    Color(0xffe41a1c),
    Color(0xff377eb8),
    Color(0xff4daf4a),
    Color(0xff984ea3),
    Color(0xffff7f00),
    Color(0xffffff33),
    Color(0xffa65628),
    Color(0xfff781bf),
    Color(0xff999999),
  ];
  static const List<Color> schemeSet2 = [
    Color(0xff66c2a5),
    Color(0xfffc8d62),
    Color(0xff8da0cb),
    Color(0xffe78ac3),
    Color(0xffa6d854),
    Color(0xffffd92f),
    Color(0xffe5c494),
    Color(0xffb3b3b3),
  ];
  static const List<Color> schemeSet3 = [
    Color(0xff8dd3c7),
    Color(0xffffffb3),
    Color(0xffbebada),
    Color(0xfffb8072),
    Color(0xff80b1d3),
    Color(0xfffdb462),
    Color(0xffb3de69),
    Color(0xfffccde5),
    Color(0xffd9d9d9),
    Color(0xffbc80bd),
    Color(0xffccebc5),
    Color(0xffffed6f),
  ];

  /// 单色顺序色板
  static const Map<int, List<Color>> schemeBlues = {
    3: [Color(0xffdeebf7), Color(0xff9ecae1), Color(0xff3182bd)],
    4: [
      Color(0xffeff3ff),
      Color(0xffbdd7e7),
      Color(0xff6baed6),
      Color(0xff2171b5),
    ],
    5: [
      Color(0xffeff3ff),
      Color(0xffbdd7e7),
      Color(0xff6baed6),
      Color(0xff3182bd),
      Color(0xff08519c),
    ],
    6: [
      Color(0xffeff3ff),
      Color(0xffc6dbef),
      Color(0xff9ecae1),
      Color(0xff6baed6),
      Color(0xff3182bd),
      Color(0xff08519c),
    ],
    7: [
      Color(0xffeff3ff),
      Color(0xffc6dbef),
      Color(0xff9ecae1),
      Color(0xff6baed6),
      Color(0xff4292c6),
      Color(0xff2171b5),
      Color(0xff084594),
    ],
    8: [
      Color(0xfff7fbff),
      Color(0xffdeebf7),
      Color(0xffc6dbef),
      Color(0xff9ecae1),
      Color(0xff6baed6),
      Color(0xff4292c6),
      Color(0xff2171b5),
      Color(0xff084594),
    ],
    9: [
      Color(0xfff7fbff),
      Color(0xffdeebf7),
      Color(0xffc6dbef),
      Color(0xff9ecae1),
      Color(0xff6baed6),
      Color(0xff4292c6),
      Color(0xff2171b5),
      Color(0xff08519c),
      Color(0xff08306b),
    ],
  };
  static const Map<int, List<Color>> schemeGreens = {
    3: [Color(0xffe5f5e0), Color(0xffa1d99b), Color(0xff31a354)],
    4: [
      Color(0xffedf8e9),
      Color(0xffbae4b3),
      Color(0xff74c476),
      Color(0xff238b45),
    ],
    5: [
      Color(0xffedf8e9),
      Color(0xffbae4b3),
      Color(0xff74c476),
      Color(0xff31a354),
      Color(0xff006d2c),
    ],
    6: [
      Color(0xffedf8e9),
      Color(0xffc7e9c0),
      Color(0xffa1d99b),
      Color(0xff74c476),
      Color(0xff31a354),
      Color(0xff006d2c),
    ],
    7: [
      Color(0xffedf8e9),
      Color(0xffc7e9c0),
      Color(0xffa1d99b),
      Color(0xff74c476),
      Color(0xff41ab5d),
      Color(0xff238b45),
      Color(0xff005a32),
    ],
    8: [
      Color(0xfff7fcf5),
      Color(0xffe5f5e0),
      Color(0xffc7e9c0),
      Color(0xffa1d99b),
      Color(0xff74c476),
      Color(0xff41ab5d),
      Color(0xff238b45),
      Color(0xff005a32),
    ],
    9: [
      Color(0xfff7fcf5),
      Color(0xffe5f5e0),
      Color(0xffc7e9c0),
      Color(0xffa1d99b),
      Color(0xff74c476),
      Color(0xff41ab5d),
      Color(0xff238b45),
      Color(0xff006d2c),
      Color(0xff00441b),
    ],
  };
  static const Map<int, List<Color>> schemeGreys = {
    3: [Color(0xfff0f0f0), Color(0xffbdbdbd), Color(0xff636363)],
    4: [
      Color(0xfff7f7f7),
      Color(0xffcccccc),
      Color(0xff969696),
      Color(0xff525252),
    ],
    5: [
      Color(0xfff7f7f7),
      Color(0xffcccccc),
      Color(0xff969696),
      Color(0xff636363),
      Color(0xff252525),
    ],
    6: [
      Color(0xfff7f7f7),
      Color(0xffd9d9d9),
      Color(0xffbdbdbd),
      Color(0xff969696),
      Color(0xff636363),
      Color(0xff252525),
    ],
    7: [
      Color(0xfff7f7f7),
      Color(0xffd9d9d9),
      Color(0xffbdbdbd),
      Color(0xff969696),
      Color(0xff737373),
      Color(0xff525252),
      Color(0xff252525),
    ],
    8: [
      Color(0xffffffff),
      Color(0xfff0f0f0),
      Color(0xffd9d9d9),
      Color(0xffbdbdbd),
      Color(0xff969696),
      Color(0xff737373),
      Color(0xff525252),
      Color(0xff252525),
    ],
    9: [
      Color(0xffffffff),
      Color(0xfff0f0f0),
      Color(0xffd9d9d9),
      Color(0xffbdbdbd),
      Color(0xff969696),
      Color(0xff737373),
      Color(0xff525252),
      Color(0xff252525),
      Color(0xff000000),
    ],
  };
  static const Map<int, List<Color>> schemeOranges = {
    3: [Color(0xfffee6ce), Color(0xfffdae6b), Color(0xffe6550d)],
    4: [
      Color(0xfffeedde),
      Color(0xfffdbe85),
      Color(0xfffd8d3c),
      Color(0xffd94701),
    ],
    5: [
      Color(0xfffeedde),
      Color(0xfffdbe85),
      Color(0xfffd8d3c),
      Color(0xffe6550d),
      Color(0xffa63603),
    ],
    6: [
      Color(0xfffeedde),
      Color(0xfffdd0a2),
      Color(0xfffdae6b),
      Color(0xfffd8d3c),
      Color(0xffe6550d),
      Color(0xffa63603),
    ],
    7: [
      Color(0xfffeedde),
      Color(0xfffdd0a2),
      Color(0xfffdae6b),
      Color(0xfffd8d3c),
      Color(0xfff16913),
      Color(0xffd94801),
      Color(0xff8c2d04),
    ],
    8: [
      Color(0xfffff5eb),
      Color(0xfffee6ce),
      Color(0xfffdd0a2),
      Color(0xfffdae6b),
      Color(0xfffd8d3c),
      Color(0xfff16913),
      Color(0xffd94801),
      Color(0xff8c2d04),
    ],
    9: [
      Color(0xfffff5eb),
      Color(0xfffee6ce),
      Color(0xfffdd0a2),
      Color(0xfffdae6b),
      Color(0xfffd8d3c),
      Color(0xfff16913),
      Color(0xffd94801),
      Color(0xffa63603),
      Color(0xff7f2704),
    ],
  };
  static const Map<int, List<Color>> schemePurples = {
    3: [Color(0xffefedf5), Color(0xffbcbddc), Color(0xff756bb1)],
    4: [
      Color(0xfff2f0f7),
      Color(0xffcbc9e2),
      Color(0xff9e9ac8),
      Color(0xff6a51a3),
    ],
    5: [
      Color(0xfff2f0f7),
      Color(0xffcbc9e2),
      Color(0xff9e9ac8),
      Color(0xff756bb1),
      Color(0xff54278f),
    ],
    6: [
      Color(0xfff2f0f7),
      Color(0xffdadaeb),
      Color(0xffbcbddc),
      Color(0xff9e9ac8),
      Color(0xff756bb1),
      Color(0xff54278f),
    ],
    7: [
      Color(0xfff2f0f7),
      Color(0xffdadaeb),
      Color(0xffbcbddc),
      Color(0xff9e9ac8),
      Color(0xff807dba),
      Color(0xff6a51a3),
      Color(0xff4a1486),
    ],
    8: [
      Color(0xfffcfbfd),
      Color(0xffefedf5),
      Color(0xffdadaeb),
      Color(0xffbcbddc),
      Color(0xff9e9ac8),
      Color(0xff807dba),
      Color(0xff6a51a3),
      Color(0xff4a1486),
    ],
    9: [
      Color(0xfffcfbfd),
      Color(0xffefedf5),
      Color(0xffdadaeb),
      Color(0xffbcbddc),
      Color(0xff9e9ac8),
      Color(0xff807dba),
      Color(0xff6a51a3),
      Color(0xff54278f),
      Color(0xff3f007d),
    ],
  };
  static const Map<int, List<Color>> schemeReds = {
    3: [Color(0xfffee0d2), Color(0xfffc9272), Color(0xffde2d26)],
    4: [
      Color(0xfffee5d9),
      Color(0xfffcae91),
      Color(0xfffb6a4a),
      Color(0xffcb181d),
    ],
    5: [
      Color(0xfffee5d9),
      Color(0xfffcae91),
      Color(0xfffb6a4a),
      Color(0xffde2d26),
      Color(0xffa50f15),
    ],
    6: [
      Color(0xfffee5d9),
      Color(0xfffcbba1),
      Color(0xfffc9272),
      Color(0xfffb6a4a),
      Color(0xffde2d26),
      Color(0xffa50f15),
    ],
    7: [
      Color(0xfffee5d9),
      Color(0xfffcbba1),
      Color(0xfffc9272),
      Color(0xfffb6a4a),
      Color(0xffef3b2c),
      Color(0xffcb181d),
      Color(0xff99000d),
    ],
    8: [
      Color(0xfffff5f0),
      Color(0xfffee0d2),
      Color(0xfffcbba1),
      Color(0xfffc9272),
      Color(0xfffb6a4a),
      Color(0xffef3b2c),
      Color(0xffcb181d),
      Color(0xff99000d),
    ],
    9: [
      Color(0xfffff5f0),
      Color(0xfffee0d2),
      Color(0xfffcbba1),
      Color(0xfffc9272),
      Color(0xfffb6a4a),
      Color(0xffef3b2c),
      Color(0xffcb181d),
      Color(0xffa50f15),
      Color(0xff67000d),
    ],
  };

  /// 多色顺序色板
  static const Map<int, List<Color>> schemeBuGn = {
    3: [Color(0xffe5f5f9), Color(0xff99d8c9), Color(0xff2ca25f)],
    4: [
      Color(0xffedf8fb),
      Color(0xffb2e2e2),
      Color(0xff66c2a4),
      Color(0xff238b45),
    ],
    5: [
      Color(0xffedf8fb),
      Color(0xffb2e2e2),
      Color(0xff66c2a4),
      Color(0xff2ca25f),
      Color(0xff006d2c),
    ],
    6: [
      Color(0xffedf8fb),
      Color(0xffccece6),
      Color(0xff99d8c9),
      Color(0xff66c2a4),
      Color(0xff2ca25f),
      Color(0xff006d2c),
    ],
    7: [
      Color(0xffedf8fb),
      Color(0xffccece6),
      Color(0xff99d8c9),
      Color(0xff66c2a4),
      Color(0xff41ae76),
      Color(0xff238b45),
      Color(0xff005824),
    ],
    8: [
      Color(0xfff7fcfd),
      Color(0xffe5f5f9),
      Color(0xffccece6),
      Color(0xff99d8c9),
      Color(0xff66c2a4),
      Color(0xff41ae76),
      Color(0xff238b45),
      Color(0xff005824),
    ],
    9: [
      Color(0xfff7fcfd),
      Color(0xffe5f5f9),
      Color(0xffccece6),
      Color(0xff99d8c9),
      Color(0xff66c2a4),
      Color(0xff41ae76),
      Color(0xff238b45),
      Color(0xff006d2c),
      Color(0xff00441b),
    ],
  };
  static const Map<int, List<Color>> schemeBuPu = {
    3: [Color(0xffe0ecf4), Color(0xff9ebcda), Color(0xff8856a7)],
    4: [
      Color(0xffedf8fb),
      Color(0xffb3cde3),
      Color(0xff8c96c6),
      Color(0xff88419d),
    ],
    5: [
      Color(0xffedf8fb),
      Color(0xffb3cde3),
      Color(0xff8c96c6),
      Color(0xff8856a7),
      Color(0xff810f7c),
    ],
    6: [
      Color(0xffedf8fb),
      Color(0xffbfd3e6),
      Color(0xff9ebcda),
      Color(0xff8c96c6),
      Color(0xff8856a7),
      Color(0xff810f7c),
    ],
    7: [
      Color(0xffedf8fb),
      Color(0xffbfd3e6),
      Color(0xff9ebcda),
      Color(0xff8c96c6),
      Color(0xff8c6bb1),
      Color(0xff88419d),
      Color(0xff6e016b),
    ],
    8: [
      Color(0xfff7fcfd),
      Color(0xffe0ecf4),
      Color(0xffbfd3e6),
      Color(0xff9ebcda),
      Color(0xff8c96c6),
      Color(0xff8c6bb1),
      Color(0xff88419d),
      Color(0xff6e016b),
    ],
    9: [
      Color(0xfff7fcfd),
      Color(0xffe0ecf4),
      Color(0xffbfd3e6),
      Color(0xff9ebcda),
      Color(0xff8c96c6),
      Color(0xff8c6bb1),
      Color(0xff88419d),
      Color(0xff810f7c),
      Color(0xff4d004b),
    ],
  };
  static const Map<int, List<Color>> schemeGnBu = {
    3: [Color(0xffe0f3db), Color(0xffa8ddb5), Color(0xff43a2ca)],
    4: [
      Color(0xfff0f9e8),
      Color(0xffbae4bc),
      Color(0xff7bccc4),
      Color(0xff2b8cbe),
    ],
    5: [
      Color(0xfff0f9e8),
      Color(0xffbae4bc),
      Color(0xff7bccc4),
      Color(0xff43a2ca),
      Color(0xff0868ac),
    ],
    6: [
      Color(0xfff0f9e8),
      Color(0xffccebc5),
      Color(0xffa8ddb5),
      Color(0xff7bccc4),
      Color(0xff43a2ca),
      Color(0xff0868ac),
    ],
    7: [
      Color(0xfff0f9e8),
      Color(0xffccebc5),
      Color(0xffa8ddb5),
      Color(0xff7bccc4),
      Color(0xff4eb3d3),
      Color(0xff2b8cbe),
      Color(0xff08589e),
    ],
    8: [
      Color(0xfff7fcf0),
      Color(0xffe0f3db),
      Color(0xffccebc5),
      Color(0xffa8ddb5),
      Color(0xff7bccc4),
      Color(0xff4eb3d3),
      Color(0xff2b8cbe),
      Color(0xff08589e),
    ],
    9: [
      Color(0xfff7fcf0),
      Color(0xffe0f3db),
      Color(0xffccebc5),
      Color(0xffa8ddb5),
      Color(0xff7bccc4),
      Color(0xff4eb3d3),
      Color(0xff2b8cbe),
      Color(0xff0868ac),
      Color(0xff084081),
    ],
  };
  static const Map<int, List<Color>> schemeOrRd = {
    3: [Color(0xfffee8c8), Color(0xfffdbb84), Color(0xffe34a33)],
    4: [
      Color(0xfffef0d9),
      Color(0xfffdcc8a),
      Color(0xfffc8d59),
      Color(0xffd7301f),
    ],
    5: [
      Color(0xfffef0d9),
      Color(0xfffdcc8a),
      Color(0xfffc8d59),
      Color(0xffe34a33),
      Color(0xffb30000),
    ],
    6: [
      Color(0xfffef0d9),
      Color(0xfffdd49e),
      Color(0xfffdbb84),
      Color(0xfffc8d59),
      Color(0xffe34a33),
      Color(0xffb30000),
    ],
    7: [
      Color(0xfffef0d9),
      Color(0xfffdd49e),
      Color(0xfffdbb84),
      Color(0xfffc8d59),
      Color(0xffef6548),
      Color(0xffd7301f),
      Color(0xff990000),
    ],
    8: [
      Color(0xfffff7ec),
      Color(0xfffee8c8),
      Color(0xfffdd49e),
      Color(0xfffdbb84),
      Color(0xfffc8d59),
      Color(0xffef6548),
      Color(0xffd7301f),
      Color(0xff990000),
    ],
    9: [
      Color(0xfffff7ec),
      Color(0xfffee8c8),
      Color(0xfffdd49e),
      Color(0xfffdbb84),
      Color(0xfffc8d59),
      Color(0xffef6548),
      Color(0xffd7301f),
      Color(0xffb30000),
      Color(0xff7f0000),
    ],
  };
  static const Map<int, List<Color>> schemePuBuGn = {
    3: [Color(0xffece2f0), Color(0xffa6bddb), Color(0xff1c9099)],
    4: [
      Color(0xfff6eff7),
      Color(0xffbdc9e1),
      Color(0xff67a9cf),
      Color(0xff02818a),
    ],
    5: [
      Color(0xfff6eff7),
      Color(0xffbdc9e1),
      Color(0xff67a9cf),
      Color(0xff1c9099),
      Color(0xff016c59),
    ],
    6: [
      Color(0xfff6eff7),
      Color(0xffd0d1e6),
      Color(0xffa6bddb),
      Color(0xff67a9cf),
      Color(0xff1c9099),
      Color(0xff016c59),
    ],
    7: [
      Color(0xfff6eff7),
      Color(0xffd0d1e6),
      Color(0xffa6bddb),
      Color(0xff67a9cf),
      Color(0xff3690c0),
      Color(0xff02818a),
      Color(0xff016450),
    ],
    8: [
      Color(0xfffff7fb),
      Color(0xffece2f0),
      Color(0xffd0d1e6),
      Color(0xffa6bddb),
      Color(0xff67a9cf),
      Color(0xff3690c0),
      Color(0xff02818a),
      Color(0xff016450),
    ],
    9: [
      Color(0xfffff7fb),
      Color(0xffece2f0),
      Color(0xffd0d1e6),
      Color(0xffa6bddb),
      Color(0xff67a9cf),
      Color(0xff3690c0),
      Color(0xff02818a),
      Color(0xff016c59),
      Color(0xff014636),
    ],
  };
  static const Map<int, List<Color>> schemePuBu = {
    3: [Color(0xffece7f2), Color(0xffa6bddb), Color(0xff2b8cbe)],
    4: [
      Color(0xfff1eef6),
      Color(0xffbdc9e1),
      Color(0xff74a9cf),
      Color(0xff0570b0),
    ],
    5: [
      Color(0xfff1eef6),
      Color(0xffbdc9e1),
      Color(0xff74a9cf),
      Color(0xff2b8cbe),
      Color(0xff045a8d),
    ],
    6: [
      Color(0xfff1eef6),
      Color(0xffd0d1e6),
      Color(0xffa6bddb),
      Color(0xff74a9cf),
      Color(0xff2b8cbe),
      Color(0xff045a8d),
    ],
    7: [
      Color(0xfff1eef6),
      Color(0xffd0d1e6),
      Color(0xffa6bddb),
      Color(0xff74a9cf),
      Color(0xff3690c0),
      Color(0xff0570b0),
      Color(0xff034e7b),
    ],
    8: [
      Color(0xfffff7fb),
      Color(0xffece7f2),
      Color(0xffd0d1e6),
      Color(0xffa6bddb),
      Color(0xff74a9cf),
      Color(0xff3690c0),
      Color(0xff0570b0),
      Color(0xff034e7b),
    ],
    9: [
      Color(0xfffff7fb),
      Color(0xffece7f2),
      Color(0xffd0d1e6),
      Color(0xffa6bddb),
      Color(0xff74a9cf),
      Color(0xff3690c0),
      Color(0xff0570b0),
      Color(0xff045a8d),
      Color(0xff023858),
    ],
  };
  static const Map<int, List<Color>> schemePuRd = {
    3: [Color(0xffe7e1ef), Color(0xffc994c7), Color(0xffdd1c77)],
    4: [
      Color(0xfff1eef6),
      Color(0xffd7b5d8),
      Color(0xffdf65b0),
      Color(0xffce1256),
    ],
    5: [
      Color(0xfff1eef6),
      Color(0xffd7b5d8),
      Color(0xffdf65b0),
      Color(0xffdd1c77),
      Color(0xff980043),
    ],
    6: [
      Color(0xfff1eef6),
      Color(0xffd4b9da),
      Color(0xffc994c7),
      Color(0xffdf65b0),
      Color(0xffdd1c77),
      Color(0xff980043),
    ],
    7: [
      Color(0xfff1eef6),
      Color(0xffd4b9da),
      Color(0xffc994c7),
      Color(0xffdf65b0),
      Color(0xffe7298a),
      Color(0xffce1256),
      Color(0xff91003f),
    ],
    8: [
      Color(0xfff7f4f9),
      Color(0xffe7e1ef),
      Color(0xffd4b9da),
      Color(0xffc994c7),
      Color(0xffdf65b0),
      Color(0xffe7298a),
      Color(0xffce1256),
      Color(0xff91003f),
    ],
    9: [
      Color(0xfff7f4f9),
      Color(0xffe7e1ef),
      Color(0xffd4b9da),
      Color(0xffc994c7),
      Color(0xffdf65b0),
      Color(0xffe7298a),
      Color(0xffce1256),
      Color(0xff980043),
      Color(0xff67001f),
    ],
  };
  static const Map<int, List<Color>> schemeRdPu = {
    3: [Color(0xfffde0dd), Color(0xfffa9fb5), Color(0xffc51b8a)],
    4: [
      Color(0xfffeebe2),
      Color(0xfffbb4b9),
      Color(0xfff768a1),
      Color(0xffae017e),
    ],
    5: [
      Color(0xfffeebe2),
      Color(0xfffbb4b9),
      Color(0xfff768a1),
      Color(0xffc51b8a),
      Color(0xff7a0177),
    ],
    6: [
      Color(0xfffeebe2),
      Color(0xfffcc5c0),
      Color(0xfffa9fb5),
      Color(0xfff768a1),
      Color(0xffc51b8a),
      Color(0xff7a0177),
    ],
    7: [
      Color(0xfffeebe2),
      Color(0xfffcc5c0),
      Color(0xfffa9fb5),
      Color(0xfff768a1),
      Color(0xffdd3497),
      Color(0xffae017e),
      Color(0xff7a0177),
    ],
    8: [
      Color(0xfffff7f3),
      Color(0xfffde0dd),
      Color(0xfffcc5c0),
      Color(0xfffa9fb5),
      Color(0xfff768a1),
      Color(0xffdd3497),
      Color(0xffae017e),
      Color(0xff7a0177),
    ],
    9: [
      Color(0xfffff7f3),
      Color(0xfffde0dd),
      Color(0xfffcc5c0),
      Color(0xfffa9fb5),
      Color(0xfff768a1),
      Color(0xffdd3497),
      Color(0xffae017e),
      Color(0xff7a0177),
      Color(0xff49006a),
    ],
  };
  static const Map<int, List<Color>> schemeYlGnBu = {
    3: [Color(0xffedf8b1), Color(0xff7fcdbb), Color(0xff2c7fb8)],
    4: [
      Color(0xffffffcc),
      Color(0xffa1dab4),
      Color(0xff41b6c4),
      Color(0xff225ea8),
    ],
    5: [
      Color(0xffffffcc),
      Color(0xffa1dab4),
      Color(0xff41b6c4),
      Color(0xff2c7fb8),
      Color(0xff253494),
    ],
    6: [
      Color(0xffffffcc),
      Color(0xffc7e9b4),
      Color(0xff7fcdbb),
      Color(0xff41b6c4),
      Color(0xff2c7fb8),
      Color(0xff253494),
    ],
    7: [
      Color(0xffffffcc),
      Color(0xffc7e9b4),
      Color(0xff7fcdbb),
      Color(0xff41b6c4),
      Color(0xff1d91c0),
      Color(0xff225ea8),
      Color(0xff0c2c84),
    ],
    8: [
      Color(0xffffffd9),
      Color(0xffedf8b1),
      Color(0xffc7e9b4),
      Color(0xff7fcdbb),
      Color(0xff41b6c4),
      Color(0xff1d91c0),
      Color(0xff225ea8),
      Color(0xff0c2c84),
    ],
    9: [
      Color(0xffffffd9),
      Color(0xffedf8b1),
      Color(0xffc7e9b4),
      Color(0xff7fcdbb),
      Color(0xff41b6c4),
      Color(0xff1d91c0),
      Color(0xff225ea8),
      Color(0xff253494),
      Color(0xff081d58),
    ],
  };
  static const Map<int, List<Color>> schemeYlGn = {
    3: [Color(0xfff7fcb9), Color(0xffaddd8e), Color(0xff31a354)],
    4: [
      Color(0xffffffcc),
      Color(0xffc2e699),
      Color(0xff78c679),
      Color(0xff238443),
    ],
    5: [
      Color(0xffffffcc),
      Color(0xffc2e699),
      Color(0xff78c679),
      Color(0xff31a354),
      Color(0xff006837),
    ],
    6: [
      Color(0xffffffcc),
      Color(0xffd9f0a3),
      Color(0xffaddd8e),
      Color(0xff78c679),
      Color(0xff31a354),
      Color(0xff006837),
    ],
    7: [
      Color(0xffffffcc),
      Color(0xffd9f0a3),
      Color(0xffaddd8e),
      Color(0xff78c679),
      Color(0xff41ab5d),
      Color(0xff238443),
      Color(0xff005a32),
    ],
    8: [
      Color(0xffffffe5),
      Color(0xfff7fcb9),
      Color(0xffd9f0a3),
      Color(0xffaddd8e),
      Color(0xff78c679),
      Color(0xff41ab5d),
      Color(0xff238443),
      Color(0xff005a32),
    ],
    9: [
      Color(0xffffffe5),
      Color(0xfff7fcb9),
      Color(0xffd9f0a3),
      Color(0xffaddd8e),
      Color(0xff78c679),
      Color(0xff41ab5d),
      Color(0xff238443),
      Color(0xff006837),
      Color(0xff004529),
    ],
  };
  static const Map<int, List<Color>> schemeYlOrBr = {
    3: [Color(0xfffff7bc), Color(0xfffec44f), Color(0xffd95f0e)],
    4: [
      Color(0xffffffd4),
      Color(0xfffed98e),
      Color(0xfffe9929),
      Color(0xffcc4c02),
    ],
    5: [
      Color(0xffffffd4),
      Color(0xfffed98e),
      Color(0xfffe9929),
      Color(0xffd95f0e),
      Color(0xff993404),
    ],
    6: [
      Color(0xffffffd4),
      Color(0xfffee391),
      Color(0xfffec44f),
      Color(0xfffe9929),
      Color(0xffd95f0e),
      Color(0xff993404),
    ],
    7: [
      Color(0xffffffd4),
      Color(0xfffee391),
      Color(0xfffec44f),
      Color(0xfffe9929),
      Color(0xffec7014),
      Color(0xffcc4c02),
      Color(0xff8c2d04),
    ],
    8: [
      Color(0xffffffe5),
      Color(0xfffff7bc),
      Color(0xfffee391),
      Color(0xfffec44f),
      Color(0xfffe9929),
      Color(0xffec7014),
      Color(0xffcc4c02),
      Color(0xff8c2d04),
    ],
    9: [
      Color(0xffffffe5),
      Color(0xfffff7bc),
      Color(0xfffee391),
      Color(0xfffec44f),
      Color(0xfffe9929),
      Color(0xffec7014),
      Color(0xffcc4c02),
      Color(0xff993404),
      Color(0xff662506),
    ],
  };
  static const Map<int, List<Color>> schemeYlOrRd = {
    3: [Color(0xffffeda0), Color(0xfffeb24c), Color(0xfff03b20)],
    4: [
      Color(0xffffffb2),
      Color(0xfffecc5c),
      Color(0xfffd8d3c),
      Color(0xffe31a1c),
    ],
    5: [
      Color(0xffffffb2),
      Color(0xfffecc5c),
      Color(0xfffd8d3c),
      Color(0xfff03b20),
      Color(0xffbd0026),
    ],
    6: [
      Color(0xffffffb2),
      Color(0xfffed976),
      Color(0xfffeb24c),
      Color(0xfffd8d3c),
      Color(0xfff03b20),
      Color(0xffbd0026),
    ],
    7: [
      Color(0xffffffb2),
      Color(0xfffed976),
      Color(0xfffeb24c),
      Color(0xfffd8d3c),
      Color(0xfffc4e2a),
      Color(0xffe31a1c),
      Color(0xffb10026),
    ],
    8: [
      Color(0xffffffcc),
      Color(0xffffeda0),
      Color(0xfffed976),
      Color(0xfffeb24c),
      Color(0xfffd8d3c),
      Color(0xfffc4e2a),
      Color(0xffe31a1c),
      Color(0xffb10026),
    ],
    9: [
      Color(0xffffffcc),
      Color(0xffffeda0),
      Color(0xfffed976),
      Color(0xfffeb24c),
      Color(0xfffd8d3c),
      Color(0xfffc4e2a),
      Color(0xffe31a1c),
      Color(0xffbd0026),
      Color(0xff800026),
    ],
  };

  /// 发散色板
  static const Map<int, List<Color>> schemeBrBG = {
    3: [Color(0xffd8b365), Color(0xfff5f5f5), Color(0xff5ab4ac)],
    4: [
      Color(0xffa6611a),
      Color(0xffdfc27d),
      Color(0xff80cdc1),
      Color(0xff018571),
    ],
    5: [
      Color(0xffa6611a),
      Color(0xffdfc27d),
      Color(0xfff5f5f5),
      Color(0xff80cdc1),
      Color(0xff018571),
    ],
    6: [
      Color(0xff8c510a),
      Color(0xffd8b365),
      Color(0xfff6e8c3),
      Color(0xffc7eae5),
      Color(0xff5ab4ac),
      Color(0xff01665e),
    ],
    7: [
      Color(0xff8c510a),
      Color(0xffd8b365),
      Color(0xfff6e8c3),
      Color(0xfff5f5f5),
      Color(0xffc7eae5),
      Color(0xff5ab4ac),
      Color(0xff01665e),
    ],
    8: [
      Color(0xff8c510a),
      Color(0xffbf812d),
      Color(0xffdfc27d),
      Color(0xfff6e8c3),
      Color(0xffc7eae5),
      Color(0xff80cdc1),
      Color(0xff35978f),
      Color(0xff01665e),
    ],
    9: [
      Color(0xff8c510a),
      Color(0xffbf812d),
      Color(0xffdfc27d),
      Color(0xfff6e8c3),
      Color(0xfff5f5f5),
      Color(0xffc7eae5),
      Color(0xff80cdc1),
      Color(0xff35978f),
      Color(0xff01665e),
    ],
    10: [
      Color(0xff543005),
      Color(0xff8c510a),
      Color(0xffbf812d),
      Color(0xffdfc27d),
      Color(0xfff6e8c3),
      Color(0xffc7eae5),
      Color(0xff80cdc1),
      Color(0xff35978f),
      Color(0xff01665e),
      Color(0xff003c30),
    ],
    11: [
      Color(0xff543005),
      Color(0xff8c510a),
      Color(0xffbf812d),
      Color(0xffdfc27d),
      Color(0xfff6e8c3),
      Color(0xfff5f5f5),
      Color(0xffc7eae5),
      Color(0xff80cdc1),
      Color(0xff35978f),
      Color(0xff01665e),
      Color(0xff003c30),
    ],
  };
  static const Map<int, List<Color>> schemePRGn = {
    3: [Color(0xffaf8dc3), Color(0xfff7f7f7), Color(0xff7fbf7b)],
    4: [
      Color(0xff7b3294),
      Color(0xffc2a5cf),
      Color(0xffa6dba0),
      Color(0xff008837),
    ],
    5: [
      Color(0xff7b3294),
      Color(0xffc2a5cf),
      Color(0xfff7f7f7),
      Color(0xffa6dba0),
      Color(0xff008837),
    ],
    6: [
      Color(0xff762a83),
      Color(0xffaf8dc3),
      Color(0xffe7d4e8),
      Color(0xffd9f0d3),
      Color(0xff7fbf7b),
      Color(0xff1b7837),
    ],
    7: [
      Color(0xff762a83),
      Color(0xffaf8dc3),
      Color(0xffe7d4e8),
      Color(0xfff7f7f7),
      Color(0xffd9f0d3),
      Color(0xff7fbf7b),
      Color(0xff1b7837),
    ],
    8: [
      Color(0xff762a83),
      Color(0xff9970ab),
      Color(0xffc2a5cf),
      Color(0xffe7d4e8),
      Color(0xffd9f0d3),
      Color(0xffa6dba0),
      Color(0xff5aae61),
      Color(0xff1b7837),
    ],
    9: [
      Color(0xff762a83),
      Color(0xff9970ab),
      Color(0xffc2a5cf),
      Color(0xffe7d4e8),
      Color(0xfff7f7f7),
      Color(0xffd9f0d3),
      Color(0xffa6dba0),
      Color(0xff5aae61),
      Color(0xff1b7837),
    ],
    10: [
      Color(0xff40004b),
      Color(0xff762a83),
      Color(0xff9970ab),
      Color(0xffc2a5cf),
      Color(0xffe7d4e8),
      Color(0xffd9f0d3),
      Color(0xffa6dba0),
      Color(0xff5aae61),
      Color(0xff1b7837),
      Color(0xff00441b),
    ],
    11: [
      Color(0xff40004b),
      Color(0xff762a83),
      Color(0xff9970ab),
      Color(0xffc2a5cf),
      Color(0xffe7d4e8),
      Color(0xfff7f7f7),
      Color(0xffd9f0d3),
      Color(0xffa6dba0),
      Color(0xff5aae61),
      Color(0xff1b7837),
      Color(0xff00441b),
    ],
  };
  static const Map<int, List<Color>> schemePiYG = {
    3: [Color(0xffe9a3c9), Color(0xfff7f7f7), Color(0xffa1d76a)],
    4: [
      Color(0xffd01c8b),
      Color(0xfff1b6da),
      Color(0xffb8e186),
      Color(0xff4dac26),
    ],
    5: [
      Color(0xffd01c8b),
      Color(0xfff1b6da),
      Color(0xfff7f7f7),
      Color(0xffb8e186),
      Color(0xff4dac26),
    ],
    6: [
      Color(0xffc51b7d),
      Color(0xffe9a3c9),
      Color(0xfffde0ef),
      Color(0xffe6f5d0),
      Color(0xffa1d76a),
      Color(0xff4d9221),
    ],
    7: [
      Color(0xffc51b7d),
      Color(0xffe9a3c9),
      Color(0xfffde0ef),
      Color(0xfff7f7f7),
      Color(0xffe6f5d0),
      Color(0xffa1d76a),
      Color(0xff4d9221),
    ],
    8: [
      Color(0xffc51b7d),
      Color(0xffde77ae),
      Color(0xfff1b6da),
      Color(0xfffde0ef),
      Color(0xffe6f5d0),
      Color(0xffb8e186),
      Color(0xff7fbc41),
      Color(0xff4d9221),
    ],
    9: [
      Color(0xffc51b7d),
      Color(0xffde77ae),
      Color(0xfff1b6da),
      Color(0xfffde0ef),
      Color(0xfff7f7f7),
      Color(0xffe6f5d0),
      Color(0xffb8e186),
      Color(0xff7fbc41),
      Color(0xff4d9221),
    ],
    10: [
      Color(0xff8e0152),
      Color(0xffc51b7d),
      Color(0xffde77ae),
      Color(0xfff1b6da),
      Color(0xfffde0ef),
      Color(0xffe6f5d0),
      Color(0xffb8e186),
      Color(0xff7fbc41),
      Color(0xff4d9221),
      Color(0xff276419),
    ],
    11: [
      Color(0xff8e0152),
      Color(0xffc51b7d),
      Color(0xffde77ae),
      Color(0xfff1b6da),
      Color(0xfffde0ef),
      Color(0xfff7f7f7),
      Color(0xffe6f5d0),
      Color(0xffb8e186),
      Color(0xff7fbc41),
      Color(0xff4d9221),
      Color(0xff276419),
    ],
  };
  static const Map<int, List<Color>> schemePuOr = {
    3: [Color(0xff998ec3), Color(0xfff7f7f7), Color(0xfff1a340)],
    4: [
      Color(0xff5e3c99),
      Color(0xffb2abd2),
      Color(0xfffdb863),
      Color(0xffe66101),
    ],
    5: [
      Color(0xff5e3c99),
      Color(0xffb2abd2),
      Color(0xfff7f7f7),
      Color(0xfffdb863),
      Color(0xffe66101),
    ],
    6: [
      Color(0xff542788),
      Color(0xff998ec3),
      Color(0xffd8daeb),
      Color(0xfffee0b6),
      Color(0xfff1a340),
      Color(0xffb35806),
    ],
    7: [
      Color(0xff542788),
      Color(0xff998ec3),
      Color(0xffd8daeb),
      Color(0xfff7f7f7),
      Color(0xfffee0b6),
      Color(0xfff1a340),
      Color(0xffb35806),
    ],
    8: [
      Color(0xff542788),
      Color(0xff8073ac),
      Color(0xffb2abd2),
      Color(0xffd8daeb),
      Color(0xfffee0b6),
      Color(0xfffdb863),
      Color(0xffe08214),
      Color(0xffb35806),
    ],
    9: [
      Color(0xff542788),
      Color(0xff8073ac),
      Color(0xffb2abd2),
      Color(0xffd8daeb),
      Color(0xfff7f7f7),
      Color(0xfffee0b6),
      Color(0xfffdb863),
      Color(0xffe08214),
      Color(0xffb35806),
    ],
    10: [
      Color(0xff2d004b),
      Color(0xff542788),
      Color(0xff8073ac),
      Color(0xffb2abd2),
      Color(0xffd8daeb),
      Color(0xfffee0b6),
      Color(0xfffdb863),
      Color(0xffe08214),
      Color(0xffb35806),
      Color(0xff7f3b08),
    ],
    11: [
      Color(0xff2d004b),
      Color(0xff542788),
      Color(0xff8073ac),
      Color(0xffb2abd2),
      Color(0xffd8daeb),
      Color(0xfff7f7f7),
      Color(0xfffee0b6),
      Color(0xfffdb863),
      Color(0xffe08214),
      Color(0xffb35806),
      Color(0xff7f3b08),
    ],
  };
  static const Map<int, List<Color>> schemeRdBu = {
    3: [Color(0xffef8a62), Color(0xfff7f7f7), Color(0xff67a9cf)],
    4: [
      Color(0xffca0020),
      Color(0xfff4a582),
      Color(0xff92c5de),
      Color(0xff0571b0),
    ],
    5: [
      Color(0xffca0020),
      Color(0xfff4a582),
      Color(0xfff7f7f7),
      Color(0xff92c5de),
      Color(0xff0571b0),
    ],
    6: [
      Color(0xffb2182b),
      Color(0xffef8a62),
      Color(0xfffddbc7),
      Color(0xffd1e5f0),
      Color(0xff67a9cf),
      Color(0xff2166ac),
    ],
    7: [
      Color(0xffb2182b),
      Color(0xffef8a62),
      Color(0xfffddbc7),
      Color(0xfff7f7f7),
      Color(0xffd1e5f0),
      Color(0xff67a9cf),
      Color(0xff2166ac),
    ],
    8: [
      Color(0xffb2182b),
      Color(0xffd6604d),
      Color(0xfff4a582),
      Color(0xfffddbc7),
      Color(0xffd1e5f0),
      Color(0xff92c5de),
      Color(0xff4393c3),
      Color(0xff2166ac),
    ],
    9: [
      Color(0xffb2182b),
      Color(0xffd6604d),
      Color(0xfff4a582),
      Color(0xfffddbc7),
      Color(0xfff7f7f7),
      Color(0xffd1e5f0),
      Color(0xff92c5de),
      Color(0xff4393c3),
      Color(0xff2166ac),
    ],
    10: [
      Color(0xff67001f),
      Color(0xffb2182b),
      Color(0xffd6604d),
      Color(0xfff4a582),
      Color(0xfffddbc7),
      Color(0xffd1e5f0),
      Color(0xff92c5de),
      Color(0xff4393c3),
      Color(0xff2166ac),
      Color(0xff053061),
    ],
    11: [
      Color(0xff67001f),
      Color(0xffb2182b),
      Color(0xffd6604d),
      Color(0xfff4a582),
      Color(0xfffddbc7),
      Color(0xfff7f7f7),
      Color(0xffd1e5f0),
      Color(0xff92c5de),
      Color(0xff4393c3),
      Color(0xff2166ac),
      Color(0xff053061),
    ],
  };
  static const Map<int, List<Color>> schemeRdGy = {
    3: [Color(0xffef8a62), Color(0xffffffff), Color(0xff999999)],
    4: [
      Color(0xffca0020),
      Color(0xfff4a582),
      Color(0xffbababa),
      Color(0xff404040),
    ],
    5: [
      Color(0xffca0020),
      Color(0xfff4a582),
      Color(0xffffffff),
      Color(0xffbababa),
      Color(0xff404040),
    ],
    6: [
      Color(0xffb2182b),
      Color(0xffef8a62),
      Color(0xfffddbc7),
      Color(0xffe0e0e0),
      Color(0xff999999),
      Color(0xff4d4d4d),
    ],
    7: [
      Color(0xffb2182b),
      Color(0xffef8a62),
      Color(0xfffddbc7),
      Color(0xffffffff),
      Color(0xffe0e0e0),
      Color(0xff999999),
      Color(0xff4d4d4d),
    ],
    8: [
      Color(0xffb2182b),
      Color(0xffd6604d),
      Color(0xfff4a582),
      Color(0xfffddbc7),
      Color(0xffe0e0e0),
      Color(0xffbababa),
      Color(0xff878787),
      Color(0xff4d4d4d),
    ],
    9: [
      Color(0xffb2182b),
      Color(0xffd6604d),
      Color(0xfff4a582),
      Color(0xfffddbc7),
      Color(0xffffffff),
      Color(0xffe0e0e0),
      Color(0xffbababa),
      Color(0xff878787),
      Color(0xff4d4d4d),
    ],
    10: [
      Color(0xff67001f),
      Color(0xffb2182b),
      Color(0xffd6604d),
      Color(0xfff4a582),
      Color(0xfffddbc7),
      Color(0xffe0e0e0),
      Color(0xffbababa),
      Color(0xff878787),
      Color(0xff4d4d4d),
      Color(0xff1a1a1a),
    ],
    11: [
      Color(0xff67001f),
      Color(0xffb2182b),
      Color(0xffd6604d),
      Color(0xfff4a582),
      Color(0xfffddbc7),
      Color(0xffffffff),
      Color(0xffe0e0e0),
      Color(0xffbababa),
      Color(0xff878787),
      Color(0xff4d4d4d),
      Color(0xff1a1a1a),
    ],
  };
  static const Map<int, List<Color>> schemeRdYlBu = {
    3: [Color(0xfffc8d59), Color(0xffffffbf), Color(0xff91bfdb)],
    4: [
      Color(0xffd7191c),
      Color(0xfffdae61),
      Color(0xffabd9e9),
      Color(0xff2c7bb6),
    ],
    5: [
      Color(0xffd7191c),
      Color(0xfffdae61),
      Color(0xffffffbf),
      Color(0xffabd9e9),
      Color(0xff2c7bb6),
    ],
    6: [
      Color(0xffd73027),
      Color(0xfffc8d59),
      Color(0xfffee090),
      Color(0xffe0f3f8),
      Color(0xff91bfdb),
      Color(0xff4575b4),
    ],
    7: [
      Color(0xffd73027),
      Color(0xfffc8d59),
      Color(0xfffee090),
      Color(0xffffffbf),
      Color(0xffe0f3f8),
      Color(0xff91bfdb),
      Color(0xff4575b4),
    ],
    8: [
      Color(0xffd73027),
      Color(0xfff46d43),
      Color(0xfffdae61),
      Color(0xfffee090),
      Color(0xffe0f3f8),
      Color(0xffabd9e9),
      Color(0xff74add1),
      Color(0xff4575b4),
    ],
    9: [
      Color(0xffd73027),
      Color(0xfff46d43),
      Color(0xfffdae61),
      Color(0xfffee090),
      Color(0xffffffbf),
      Color(0xffe0f3f8),
      Color(0xffabd9e9),
      Color(0xff74add1),
      Color(0xff4575b4),
    ],
    10: [
      Color(0xffa50026),
      Color(0xffd73027),
      Color(0xfff46d43),
      Color(0xfffdae61),
      Color(0xfffee090),
      Color(0xffe0f3f8),
      Color(0xffabd9e9),
      Color(0xff74add1),
      Color(0xff4575b4),
      Color(0xff313695),
    ],
    11: [
      Color(0xffa50026),
      Color(0xffd73027),
      Color(0xfff46d43),
      Color(0xfffdae61),
      Color(0xfffee090),
      Color(0xffffffbf),
      Color(0xffe0f3f8),
      Color(0xffabd9e9),
      Color(0xff74add1),
      Color(0xff4575b4),
      Color(0xff313695),
    ],
  };
  static const Map<int, List<Color>> schemeRdYlGn = {
    3: [Color(0xfffc8d59), Color(0xffffffbf), Color(0xff91cf60)],
    4: [
      Color(0xffd7191c),
      Color(0xfffdae61),
      Color(0xffa6d96a),
      Color(0xff1a9641),
    ],
    5: [
      Color(0xffd7191c),
      Color(0xfffdae61),
      Color(0xffffffbf),
      Color(0xffa6d96a),
      Color(0xff1a9641),
    ],
    6: [
      Color(0xffd73027),
      Color(0xfffc8d59),
      Color(0xfffee08b),
      Color(0xffd9ef8b),
      Color(0xff91cf60),
      Color(0xff1a9850),
    ],
    7: [
      Color(0xffd73027),
      Color(0xfffc8d59),
      Color(0xfffee08b),
      Color(0xffffffbf),
      Color(0xffd9ef8b),
      Color(0xff91cf60),
      Color(0xff1a9850),
    ],
    8: [
      Color(0xffd73027),
      Color(0xfff46d43),
      Color(0xfffdae61),
      Color(0xfffee08b),
      Color(0xffd9ef8b),
      Color(0xffa6d96a),
      Color(0xff66bd63),
      Color(0xff1a9850),
    ],
    9: [
      Color(0xffd73027),
      Color(0xfff46d43),
      Color(0xfffdae61),
      Color(0xfffee08b),
      Color(0xffffffbf),
      Color(0xffd9ef8b),
      Color(0xffa6d96a),
      Color(0xff66bd63),
      Color(0xff1a9850),
    ],
    10: [
      Color(0xffa50026),
      Color(0xffd73027),
      Color(0xfff46d43),
      Color(0xfffdae61),
      Color(0xfffee08b),
      Color(0xffd9ef8b),
      Color(0xffa6d96a),
      Color(0xff66bd63),
      Color(0xff1a9850),
      Color(0xff006837),
    ],
    11: [
      Color(0xffa50026),
      Color(0xffd73027),
      Color(0xfff46d43),
      Color(0xfffdae61),
      Color(0xfffee08b),
      Color(0xffffffbf),
      Color(0xffd9ef8b),
      Color(0xffa6d96a),
      Color(0xff66bd63),
      Color(0xff1a9850),
      Color(0xff006837),
    ],
  };
  static const Map<int, List<Color>> schemeSpectral = {
    3: [Color(0xfffc8d59), Color(0xffffffbf), Color(0xff99d594)],
    4: [
      Color(0xffd7191c),
      Color(0xfffdae61),
      Color(0xffabdda4),
      Color(0xff2b83ba),
    ],
    5: [
      Color(0xffd7191c),
      Color(0xfffdae61),
      Color(0xffffffbf),
      Color(0xffabdda4),
      Color(0xff2b83ba),
    ],
    6: [
      Color(0xffd53e4f),
      Color(0xfffc8d59),
      Color(0xfffee08b),
      Color(0xffe6f598),
      Color(0xff99d594),
      Color(0xff3288bd),
    ],
    7: [
      Color(0xffd53e4f),
      Color(0xfffc8d59),
      Color(0xfffee08b),
      Color(0xffffffbf),
      Color(0xffe6f598),
      Color(0xff99d594),
      Color(0xff3288bd),
    ],
    8: [
      Color(0xffd53e4f),
      Color(0xfff46d43),
      Color(0xfffdae61),
      Color(0xfffee08b),
      Color(0xffe6f598),
      Color(0xffabdda4),
      Color(0xff66c2a5),
      Color(0xff3288bd),
    ],
    9: [
      Color(0xffd53e4f),
      Color(0xfff46d43),
      Color(0xfffdae61),
      Color(0xfffee08b),
      Color(0xffffffbf),
      Color(0xffe6f598),
      Color(0xffabdda4),
      Color(0xff66c2a5),
      Color(0xff3288bd),
    ],
    10: [
      Color(0xff9e0142),
      Color(0xffd53e4f),
      Color(0xfff46d43),
      Color(0xfffdae61),
      Color(0xfffee08b),
      Color(0xffe6f598),
      Color(0xffabdda4),
      Color(0xff66c2a5),
      Color(0xff3288bd),
      Color(0xff5e4fa2),
    ],
    11: [
      Color(0xff9e0142),
      Color(0xffd53e4f),
      Color(0xfff46d43),
      Color(0xfffdae61),
      Color(0xfffee08b),
      Color(0xffffffbf),
      Color(0xffe6f598),
      Color(0xffabdda4),
      Color(0xff66c2a5),
      Color(0xff3288bd),
      Color(0xff5e4fa2),
    ],
  };

  //=================== 单色顺序插值器=========================

  /// 适用于以蓝色深浅表示单向递增的数值，如降水量或水深
  static Color interpolateBlues(double t) => _rgbBasis.lerp(_blues, t);

  static final _blues = schemeBlues[9]!;

  static ColorInterpolator blues() =>
      const PaletteInterpolator(interpolateBlues);

  /// 适用于以绿色深浅表示单向递增的数值，如植被覆盖率或生态指标
  static Color interpolateGreens(double t) => _rgbBasis.lerp(_greens, t);

  static final _greens = schemeGreens[9]!;

  static ColorInterpolator greens() =>
      const PaletteInterpolator(interpolateGreens);

  /// 适用于不希望引入色相语义的连续数值，如密度或灰度打印图表
  static Color interpolateGreys(double t) => _rgbBasis.lerp(_greys, t);

  static final _greys = schemeGreys[9]!;

  static ColorInterpolator greys() =>
      const PaletteInterpolator(interpolateGreys);

  /// 适用于以橙色深浅突出单向递增的数值，如热度或活动强度
  static Color interpolateOranges(double t) => _rgbBasis.lerp(_oranges, t);

  static final _oranges = schemeOranges[9]!;

  static ColorInterpolator oranges() =>
      const PaletteInterpolator(interpolateOranges);

  /// 适用于以紫色深浅表示单向递增的数值，如浓度或专题统计指标
  static Color interpolatePurples(double t) => _rgbBasis.lerp(_purples, t);

  static final _purples = schemePurples[9]!;

  static ColorInterpolator purples() =>
      const PaletteInterpolator(interpolatePurples);

  /// 适用于以红色深浅强调单向递增的数值，如风险、告警或损失程度
  static Color interpolateReds(double t) => _rgbBasis.lerp(_reds, t);

  static final _reds = schemeReds[9]!;

  static ColorInterpolator reds() => const PaletteInterpolator(interpolateReds);

  //===================多色顺序插值器=====================

  /// 适用于从低值水域特征过渡到高值植被特征的连续数据
  static Color interpolateBuGn(double t) => _rgbBasis.lerp(_buGn, t);

  static final _buGn = schemeBuGn[9]!;

  static ColorInterpolator buGn() => const PaletteInterpolator(interpolateBuGn);

  /// 适用于需要以冷色调区分低值与高值的连续数据，如密度或频次
  static Color interpolateBuPu(double t) => _rgbBasis.lerp(_buPu, t);

  static final _buPu = schemeBuPu[9]!;

  static ColorInterpolator buPu() => const PaletteInterpolator(interpolateBuPu);

  /// 适用于从绿色低值过渡到蓝色高值的环境或水文连续数据
  static Color interpolateGnBu(double t) => _rgbBasis.lerp(_gnBu, t);

  static final _gnBu = schemeGnBu[9]!;

  static ColorInterpolator gnBu() => const PaletteInterpolator(interpolateGnBu);

  /// 适用于突出高值风险或热点的连续数据，如火灾强度或病例数量
  static Color interpolateOrRd(double t) => _rgbBasis.lerp(_orRd, t);

  static final _orRd = schemeOrRd[9]!;

  static ColorInterpolator orRd() => const PaletteInterpolator(interpolateOrRd);

  /// 适用于需要较丰富冷色层次的连续数据，如水质、深度或空间密度
  static Color interpolatePuBuGn(double t) => _rgbBasis.lerp(_puBuGn, t);

  static final _puBuGn = schemePuBuGn[9]!;

  static ColorInterpolator puBuGn() =>
      const PaletteInterpolator(interpolatePuBuGn);

  /// 适用于从浅紫过渡到深蓝的连续数据，如降水量或统计强度
  static Color interpolatePuBu(double t) => _rgbBasis.lerp(_puBu, t);

  static final _puBu = schemePuBu[9]!;

  static ColorInterpolator puBu() => const PaletteInterpolator(interpolatePuBu);

  /// 适用于以紫红色突出高值的连续数据，如人口密度或事件频率
  static Color interpolatePuRd(double t) => _rgbBasis.lerp(_puRd, t);

  static final _puRd = schemePuRd[9]!;

  static ColorInterpolator puRd() => const PaletteInterpolator(interpolatePuRd);

  /// 适用于从浅红过渡到深紫的连续数据，如发生率或强度分布
  static Color interpolateRdPu(double t) => _rgbBasis.lerp(_rdPu, t);

  static final _rdPu = schemeRdPu[9]!;

  static ColorInterpolator rdPu() => const PaletteInterpolator(interpolateRdPu);

  /// 适用于从浅黄到深蓝展示跨度较大的连续数据，如海拔、温度或降水
  static Color interpolateYlGnBu(double t) => _rgbBasis.lerp(_ylGnBu, t);

  static final _ylGnBu = schemeYlGnBu[9]!;

  static ColorInterpolator ylGnBu() =>
      const PaletteInterpolator(interpolateYlGnBu);

  /// 适用于从浅黄到深绿展示自然环境连续数据，如植被或产量
  static Color interpolateYlGn(double t) => _rgbBasis.lerp(_ylGn, t);

  static final _ylGn = schemeYlGn[9]!;

  static ColorInterpolator ylGn() => const PaletteInterpolator(interpolateYlGn);

  /// 适用于从浅黄到深棕展示累积型连续数据，如土地利用强度或人口
  static Color interpolateYlOrBr(double t) => _rgbBasis.lerp(_ylOrBr, t);

  static final _ylOrBr = schemeYlOrBr[9]!;

  static ColorInterpolator ylOrBr() =>
      const PaletteInterpolator(interpolateYlOrBr);

  /// 适用于从浅黄到深红强调高值的连续数据，如热度、风险或火点密度
  static Color interpolateYlOrRd(double t) => _rgbBasis.lerp(_ylOrRd, t);

  static final _ylOrRd = schemeYlOrRd[9]!;

  static ColorInterpolator ylOrRd() =>
      const PaletteInterpolator(interpolateYlOrRd);

  /// 感知均匀和科学可视化插值器
  /// 适用于需要感知均匀且兼顾色觉缺陷可读性的通用科学连续数据
  static Color interpolateViridis(double t) =>
      _sampleRamp(PaletteColors.viridis, t);

  static ColorInterpolator viridis() =>
      const PaletteInterpolator(interpolateViridis);

  /// 适用于深色背景上的热度、亮度或天文成像数据
  static Color interpolateInferno(double t) =>
      _sampleRamp(PaletteColors.inferno, t);

  static ColorInterpolator inferno() =>
      const PaletteInterpolator(interpolateInferno);

  /// 适用于从暗部到亮部呈现细节的热度、医学或天文数据
  static Color interpolateMagma(double t) =>
      _sampleRamp(PaletteColors.magma, t);

  static ColorInterpolator magma() =>
      const PaletteInterpolator(interpolateMagma);

  /// 适用于需要鲜明色相变化并保持连续感的科学数据或演示图表
  static Color interpolatePlasma(double t) =>
      _sampleRamp(PaletteColors.plasma, t);

  static ColorInterpolator plasma() =>
      const PaletteInterpolator(interpolatePlasma);

  /// 适用于强调感知均匀和色觉缺陷可读性的科学与地理连续数据
  static Color interpolateCividis(double t) {
    final x = clampT(t);
    return _rgb255(
      -4.54 -
          x *
              (35.34 -
                  x * (2381.73 - x * (6402.7 - x * (7024.72 - x * 2710.57)))),
      32.49 +
          x * (170.73 + x * (52.82 - x * (131.46 - x * (176.58 - x * 67.37)))),
      81.24 +
          x *
              (442.36 -
                  x * (2482.43 - x * (6167.24 - x * (6614.94 - x * 2475.67)))),
    );
  }

  static ColorInterpolator cividis() =>
      const PaletteInterpolator(interpolateCividis);

  /// 适用于需要高对比度和醒目色彩的热力图或实时监控数据
  static Color interpolateTurbo(double t) {
    final x = clampT(t);
    return _rgb255(
      34.61 +
          x *
              (1172.33 -
                  x *
                      (10793.56 -
                          x * (33300.12 - x * (38394.49 - x * 14825.05)))),
      23.31 +
          x *
              (557.33 +
                  x * (1225.33 - x * (3574.96 - x * (1073.77 + x * 707.56)))),
      27.2 +
          x *
              (3211.1 -
                  x * (15327.97 - x * (27814 - x * (22569.18 - x * 6838.66)))),
    );
  }

  static ColorInterpolator turbo() =>
      const PaletteInterpolator(interpolateTurbo);

  /// 适用于表达温度、能量或季节变化中的暖色连续数据
  static Color interpolateWarm(double t) {
    return _interpolateCubeHelixLong(
      const CubeHelixColor(-100, 0.75, 0.35),
      const CubeHelixColor(80, 1.5, 0.8),
      t,
    );
  }

  static ColorInterpolator warm() => const PaletteInterpolator(interpolateWarm);

  /// 适用于表达水体、湿度或低温等冷色连续数据
  static Color interpolateCool(double t) {
    return _interpolateCubeHelixLong(
      const CubeHelixColor(260, 0.75, 0.35),
      const CubeHelixColor(80, 1.5, 0.8),
      t,
    );
  }

  static ColorInterpolator cool() => const PaletteInterpolator(interpolateCool);

  /// 适用于需要单调亮度变化并兼顾黑白打印的通用连续数据
  static Color interpolateCubehelixDefault(double t) {
    return _interpolateCubeHelixLong(
      const CubeHelixColor(300, 0.5, 0),
      const CubeHelixColor(-240, 0.5, 1),
      t,
    );
  }

  static ColorInterpolator cubeHelix() =>
      const PaletteInterpolator(interpolateCubehelixDefault);

  /// 发散插值器
  /// 适用于以中性值为中心对比棕色与蓝绿色两端的数据，如干湿偏差
  static Color interpolateBrBG(double t) => _rgbBasis.lerp(_brBG, t);

  static final _brBG = schemeBrBG[11]!;

  static ColorInterpolator brBg() => const PaletteInterpolator(interpolateBrBG);

  /// 适用于以中性值为中心对比紫色与绿色两端的数据，如两类倾向差异
  static Color interpolatePRGn(double t) => _rgbBasis.lerp(_pRGn, t);

  static final _pRGn = schemePRGn[11]!;

  static ColorInterpolator prGn() => const PaletteInterpolator(interpolatePRGn);

  /// 适用于以中性值为中心对比粉色与绿色两端的数据，如变化方向或群体差异
  static Color interpolatePiYG(double t) => _rgbBasis.lerp(_piYG, t);

  static final _piYG = schemePiYG[11]!;

  static ColorInterpolator piYG() => const PaletteInterpolator(interpolatePiYG);

  /// 适用于以中性值为中心对比紫色与橙色两端的数据，如温差或收支偏差
  static Color interpolatePuOr(double t) => _rgbBasis.lerp(_puOr, t);

  static final _puOr = schemePuOr[11]!;

  static ColorInterpolator puOr() => const PaletteInterpolator(interpolatePuOr);

  /// 适用于以中性值为中心对比红色与蓝色两端的数据，如温度距平或相关性
  static Color interpolateRdBu(double t) => _rgbBasis.lerp(_rdBu, t);

  static final _rdBu = schemeRdBu[11]!;

  static ColorInterpolator rdBu() => const PaletteInterpolator(interpolateRdBu);

  /// 适用于以中性值为中心突出红色异常并以灰色表示相反方向的数据
  static Color interpolateRdGy(double t) => _rgbBasis.lerp(_rdGy, t);

  static final _rdGy = schemeRdGy[11]!;

  static ColorInterpolator rdGy() => const PaletteInterpolator(interpolateRdGy);

  /// 适用于以中性值为中心展示从暖色到冷色的双向数据，如气温距平
  static Color interpolateRdYlBu(double t) => _rgbBasis.lerp(_rdYlBu, t);

  static final _rdYlBu = schemeRdYlBu[11]!;

  static ColorInterpolator rdYlBu() =>
      const PaletteInterpolator(interpolateRdYlBu);

  /// 适用于以中性值为中心展示红黄绿状态的数据，如绩效、健康度或风险等级
  static Color interpolateRdYlGn(double t) => _rgbBasis.lerp(_rdYlGn, t);

  static final _rdYlGn = schemeRdYlGn[11]!;

  static ColorInterpolator rdYlGn() =>
      const PaletteInterpolator(interpolateRdYlGn);

  /// 适用于需要多色高对比展示正负偏差或多级变化的科学数据
  static Color interpolateSpectral(double t) => _rgbBasis.lerp(_spectral, t);

  static final _spectral = schemeSpectral[11]!;

  static ColorInterpolator spectral() =>
      const PaletteInterpolator(interpolateSpectral);

  //==================循环插值器===========================

  /// 适用于首尾相接的周期数据，如角度、方向、时刻或相位
  static Color interpolateRainbow(double t) {
    final x = wrapT(t);
    final ts = (x - 0.5).abs();
    return CubeHelixColor.toRgb(360 * x - 100, 1.5 - 1.5 * ts, 0.8 - 0.9 * ts);
  }

  static ColorInterpolator rainbow() =>
      const PaletteInterpolator(interpolateRainbow);

  /// 适用于需要平滑闭合且各色相过渡均衡的周期数据，如方向或相位
  static Color interpolateSinebow(double t) {
    final a = (0.5 - wrapT(t)) * math.pi;
    final r = math.sin(a);
    final g = math.sin(a + math.pi / 3);
    final b = math.sin(a + math.pi * 2 / 3);
    return _rgb255(255 * r * r, 255 * g * g, 255 * b * b);
  }

  static ColorInterpolator sinebow() =>
      const PaletteInterpolator(interpolateSinebow);
}

const _rgbBasis = RgbBasicInterpolator();

Color _sampleRamp(List<Color> colors, double t) {
  final rawIndex = (clampT(t) * colors.length).floor();
  final index = rawIndex >= colors.length ? colors.length - 1 : rawIndex;
  return colors[index];
}

Color _interpolateCubeHelixLong(
  CubeHelixColor start,
  CubeHelixColor end,
  double t,
) {
  return CubeHelixColor.lerpColor(
    start,
    end,
    t,
    1,
    useLong: true,
    lightnessT: t,
  );
}

Color _rgb255(num red, num green, num blue) {
  return Color.from(
    alpha: 1,
    red: _channel(red) / 255,
    green: _channel(green) / 255,
    blue: _channel(blue) / 255,
  );
}

int _channel(num value) {
  final rounded = value.round();
  if (rounded < 0) return 0;
  if (rounded > 255) return 255;
  return rounded;
}
