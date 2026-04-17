import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final paragraphExample = ExampleItem.of(
  '文本段落',
  'assets/previews/charts/text/paragraph.png',
  sourceCode: exampleSources['charts/text/paragraph.dart']!,
  builder: (_) => fittedTextChart(const Size(949, 601), _paragraphChart),
);

const _paragraphs = [
  "Call me Ishmael. Some years ago—never mind how long precisely—having little or no money in my purse, and nothing particular to interest me on shore, I thought I would sail about a little and see the watery part of the world. It is a way I have of driving off the spleen and regulating the circulation. Whenever I find myself growing grim about the mouth; whenever it is a damp, drizzly November in my soul; whenever I find myself involuntarily pausing before coffin warehouses, and bringing up the rear of every funeral I meet; and especially whenever my hypos get such an upper hand of me, that it requires a strong moral principle to prevent me from deliberately stepping into the street, and methodically knocking people’s hats off—then, I account it high time to get to sea as soon as I can. This is my substitute for pistol and ball. With a philosophical flourish Cato throws himself upon his sword; I quietly take to the ship. There is nothing surprising in this. If they but knew it, almost all men in their degree, some time or other, cherish very nearly the same feelings towards the ocean with me.",
  "There now is your insular city of the Manhattoes, belted round by wharves as Indian isles by coral reefs—commerce surrounds it with her surf. Right and left, the streets take you waterward. Its extreme downtown is the battery, where that noble mole is washed by waves, and cooled by breezes, which a few hours previous were out of sight of land. Look at the crowds of water-gazers there.",
  "Circumambulate the city of a dreamy Sabbath afternoon. Go from Corlears Hook to Coenties Slip, and from thence, by Whitehall, northward. What do you see?—Posted like silent sentinels all around the town, stand thousands upon thousands of mortal men fixed in ocean reveries. Some leaning against the spiles; some seated upon the pier-heads; some looking over the bulwarks of ships from China; some high aloft in the rigging, as if striving to get a still better seaward peep. But these are all landsmen; of week days pent up in lath and plaster—tied to counters, nailed to benches, clinched to desks. How then is this? Are the green fields gone? What do they here?",
];

const _colors = [Color(0xFF0083FA), Color(0xFF00BDBD), Color(0xFFF87A42)];

final _paragraphChart = textChart([
  positionedText(
    ConstDataProvider(_paragraphs),
    text: (_, index) => '\u00a0\u00a0$index\u00a0\u00a0',
    position: (_, index) => Offset(85.0 + 216 * index, 54),
    style: (_, _) => const LabelStyle(
      textStyle: TextStyle(fontFamily: textFont, fontSize: 14, height: 1.4, color: textInk),
      decoration: BoxDecoration(
        color: Color(0xFFF5F7F8),
        borderRadius: BorderRadius.all(Radius.circular(3)),
      ),
    ),
    align: Alignment.topLeft,
  ),
  positionedText(
    ConstDataProvider(_paragraphs),
    text: (paragraph, _) => paragraph,
    position: (_, index) => Offset(85.0 + 216 * index, 82),
    style: (_, index) => LabelStyle(
      textAlign: TextAlign.left,
      textStyle: TextStyle(fontFamily: textFont, fontSize: 11, height: 1.2, color: _colors[index]),
    ),
    align: Alignment.topLeft,
    maxWidth: 176,
  ),
]);
