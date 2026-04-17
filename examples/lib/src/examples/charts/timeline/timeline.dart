import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final timelineExample = _build();

ExampleItem _build() {
  final dp = ConstDataProvider([
    {
      "year": 1788,
      "composition": "Symphony No. 41 \"Jupiter\"",
      "composer": "Wolfgang Amadeus Mozart",
      "link": "https://en.wikipedia.org/wiki/Symphony_No._41_(Mozart)",
    },
    {
      "year": 1894,
      "composition": "Prelude to the Afternoon of a Faun",
      "composer": "Claude Debussy",
      "link": "https://en.wikipedia.org/wiki/Pr%C3%A9lude_%C3%A0_l%27apr%C3%A8s-midi_d%27un_faune",
    },
    {
      "year": 1805,
      "composition": "Symphony No. 3 \"Eroica\"",
      "composer": "Ludwig van Beethoven",
      "link": "https://en.wikipedia.org/wiki/Symphony_No._3_(Beethoven)",
    },
    {
      "year": 1913,
      "composition": "Rite of Spring",
      "composer": "Igor Stravinsky",
      "link": "https://en.wikipedia.org/wiki/The_Rite_of_Spring",
    },
    {
      "year": 1741,
      "composition": "Goldberg Variations",
      "composer": "Johann Sebastian Bach",
      "link": "https://en.wikipedia.org/wiki/Goldberg_Variations",
    },
    {
      "year": 1881,
      "composition": "Piano Concerto No. 2",
      "composer": "Johannes Brahms",
      "link": "https://en.wikipedia.org/wiki/Piano_Concerto_No._2_(Brahms)",
    },
    {
      "year": 1826,
      "composition": "A Midsummer Night's Dream \"Overture\"",
      "composer": "Felix Mendelssohn",
      "link": "https://en.wikipedia.org/wiki/A_Midsummer_Night%27s_Dream_(Mendelssohn)",
    },
  ]);

  final encodes = <Encoder<Map<String, Object?>>>[
    xField('year'),
    Encoder.valueOf(
      dim: Dim.y,
      value: 1,
      scale: ScaleSpec(nice: false, domains: [0, 2], interval: 1, start0: true),
    ),
  ];
  return ExampleItem(
    "时间轴 Timeline",
    'assets/previews/charts/timeline/timeline.webp',
    sourceCode: exampleSources['charts/timeline/timeline.dart']!,
    option: ChartOption(
      marks: [
        LineMark<Map<String, Object?>>(encoders: encodes, dataProvider: dp),
        PointMark(encoders: encodes, dataProvider: dp),
      ],
    ),
  );
}
