final class RadarsData {
  RadarsData._();

  static const List<Map<String, Object>> radarScores = [
    {'item': 'Design', 'type': 'a', 'score': 70},
    {'item': 'Design', 'type': 'b', 'score': 30},
    {'item': 'Development', 'type': 'a', 'score': 60},
    {'item': 'Development', 'type': 'b', 'score': 70},
    {'item': 'Marketing', 'type': 'a', 'score': 50},
    {'item': 'Marketing', 'type': 'b', 'score': 60},
    {'item': 'Users', 'type': 'a', 'score': 40},
    {'item': 'Users', 'type': 'b', 'score': 50},
    {'item': 'Test', 'type': 'a', 'score': 60},
    {'item': 'Test', 'type': 'b', 'score': 70},
    {'item': 'Language', 'type': 'a', 'score': 70},
    {'item': 'Language', 'type': 'b', 'score': 50},
    {'item': 'Technology', 'type': 'a', 'score': 50},
    {'item': 'Technology', 'type': 'b', 'score': 40},
    {'item': 'Support', 'type': 'a', 'score': 30},
    {'item': 'Support', 'type': 'b', 'score': 40},
    {'item': 'Sales', 'type': 'a', 'score': 60},
    {'item': 'Sales', 'type': 'b', 'score': 40},
    {'item': 'UX', 'type': 'a', 'score': 50},
    {'item': 'UX', 'type': 'b', 'score': 60},
  ];

  static const List<Map<String, Object>> nbaStats = [
    {'name': 'Jordan', 'Points': 30.1, 'Rebounds': 6.2, 'Assists': 5.3, 'Steals': 2.3, 'Blocks': 0.8},
    {'name': 'LeBron James', 'Points': 27, 'Rebounds': 7.4, 'Assists': 7.4, 'Steals': 1.6, 'Blocks': 0.8},
  ];

  static const List<String> nbaMetrics = ['Points', 'Rebounds', 'Assists', 'Steals', 'Blocks'];

  static const List<String> carMetrics = [
    'economy (mpg)',
    'cylinders',
    'displacement (cc)',
    'power (hp)',
    'weight (lb)',
    '0-60 mph (s)',
    'year',
  ];

  static const List<Map<String, Object>> squareRadarScores = [
    {'item': 'Design', 'type': 'a', 'score': 70},
    {'item': 'Development', 'type': 'a', 'score': 60},
    {'item': 'Marketing', 'type': 'a', 'score': 50},
    {'item': 'Users', 'type': 'a', 'score': 40},
  ];

  static List<Map<String, Object>> foldMetrics(List<Map<String, Object>> source, List<String> fields) {
    return [
      for (final row in source)
        for (final field in fields) {'name': row['name'] as String, 'metric': field, 'value': row[field] as num},
    ];
  }

  static List<Map<String, Object?>> foldCarMetrics(List<Map<String, Object?>> source) {
    return [
      for (final row in source)
        for (final field in carMetrics)
          if (row[field] is num)
            {
              'name': '${row['name'] ?? row['Name'] ?? row['key'] ?? row.hashCode}',
              'metric': field,
              'value': row[field],
              'weight (lb)': row['weight (lb)'],
            },
    ];
  }

  static Map<String, Object?> parseWeatherRow(Map<String, dynamic> row) {
    final date = row['date'];
    return {...row, 'date': date is DateTime ? date : DateTime.parse(date.toString())};
  }
}
