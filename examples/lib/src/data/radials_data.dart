final class RadialsData {
  RadialsData._();

  static const List<Map<String, Object?>> populationByAge = [
    {'State': 'WY', '小于5岁': 25635, '5至13岁': 1890, '14至17岁': 9314},
    {'State': 'DC', '小于5岁': 30352, '5至13岁': 20439, '14至17岁': 10225},
    {'State': 'VT', '小于5岁': 38253, '5至13岁': 42538, '14至17岁': 15757},
    {'State': 'ND', '小于5岁': 51896, '5至13岁': 67358, '14至17岁': 18794},
    {'State': 'AK', '小于5岁': 72083, '5至13岁': 85640, '14至17岁': 22153},
  ];

  static const Set<String> populationAgeFields = {'小于5岁', '5至13岁', '14至17岁'};

  static const List<String> populationAgeDomains = ['小于5岁', '5至13岁', '14至17岁'];

  static const List<Map<String, Object>> durationBuckets = [
    {'type': '1-3秒', 'value': 0.16},
    {'type': '4-10秒', 'value': 0.125},
    {'type': '11-30秒', 'value': 0.2},
    {'type': '1-3分', 'value': 0.2},
    {'type': '3-10分', 'value': 0.05},
    {'type': '10-30分', 'value': 0.01},
    {'type': '30+分', 'value': 0.015},
  ];

  static const List<String> durationDomains = [
    '1-3秒',
    '4-10秒',
    '11-30秒',
    '1-3分',
    '3-10分',
    '10-30分',
    '30+分',
  ];

  static const List<Map<String, Object>> radialLineTerms = [
    {'term': 'Zombieland', 'count': 9},
    {'term': 'Wieners', 'count': 8},
    {'term': 'Toy Story', 'count': 8},
    {'term': 'trashkannon', 'count': 7},
    {'term': 'the GROWLERS', 'count': 6},
    {'term': 'mudweiser', 'count': 6},
    {'term': 'ThunderCats', 'count': 4},
    {'term': 'The Taqwacores - Motion Picture', 'count': 4},
    {'term': 'The Shawshank Redemption', 'count': 2},
    {'term': 'The Olivia Experiment', 'count': 1},
  ];

  static const List<String> radialLineTermDomains = [
    'Zombieland',
    'Wieners',
    'Toy Story',
    'trashkannon',
    'the GROWLERS',
    'mudweiser',
    'ThunderCats',
    'The Taqwacores - Motion Picture',
    'The Shawshank Redemption',
    'The Olivia Experiment',
  ];
}
