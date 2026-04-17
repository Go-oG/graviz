import 'dart:async';

import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

const _months = [
  'Ja',
  'Fe',
  'Ma',
  'Ap',
  'Ma',
  'Ju',
  'Ju',
  'Au',
  'Se',
  'Oc',
  'No',
  'De',
];
const _weekdays = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];
final _days = List<String>.generate(
  31,
  (index) => (index + 1).toString().padLeft(2, '0'),
);
final _hours = List<String>.generate(
  24,
  (index) => index.toString().padLeft(2, '0'),
);
final _sixty = List<String>.generate(
  60,
  (index) => index.toString().padLeft(2, '0'),
);

// 迁移自 Mike Bostock 的 https://observablehq.com/@mbostock/polar-clock
final polarClockExample = ExampleItem.of(
  '极坐标时钟',
  'assets/previews/creative/charts/polar_clock.png',
  sourceCode: exampleSources['creative/charts/polar_clock.dart']!,
  builder: (_) => const _PolarClock(),
);

class _PolarClock extends StatefulWidget {
  const _PolarClock();

  @override
  State<_PolarClock> createState() => _PolarClockState();
}

class _PolarClockState extends State<_PolarClock> {
  final _fields = <_FieldState>[
    _FieldState(
      _FieldSpec(radiusRatio: 0.2, labels: _months, indexOf: _monthOfYear),
    ),
    _FieldState(
      _FieldSpec(radiusRatio: 0.3, labels: _days, indexOf: _dayOfMonth),
    ),
    _FieldState(
      _FieldSpec(radiusRatio: 0.4, labels: _weekdays, indexOf: _dayOfWeek),
    ),
    _FieldState(
      _FieldSpec(radiusRatio: 0.6, labels: _hours, indexOf: _hourOfDay),
    ),
    _FieldState(
      _FieldSpec(radiusRatio: 0.7, labels: _sixty, indexOf: _minuteOfHour),
    ),
    _FieldState(
      _FieldSpec(radiusRatio: 0.8, labels: _sixty, indexOf: _secondOfMinute),
    ),
  ];

  late final DataProvider<_PolarRing> _ringProvider;
  late final DataProvider<_PolarDot> _dotProvider;
  late final DataProvider<_PolarLabel> _labelProvider;
  late final DataProvider<_PolarFocus> _focusProvider;
  late final ChartOption _option;
  Timer? _timer;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _updateFields(DateTime.now(), animate: false);
    _ringProvider = DataProvider.of(_buildRings(), idGetter: (ring) => ring.id);
    _dotProvider = DataProvider.of(_buildDots(), idGetter: (dot) => dot.id);
    _labelProvider = DataProvider.of(
      _buildLabels(),
      idGetter: (label) => label.id,
    );
    _focusProvider = DataProvider.of(
      _buildFocus(),
      idGetter: (focus) => focus.id,
    );
    _option = _buildOption();
    _initialized = true;
    _scheduleTick();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ringProvider.dispose();
    _dotProvider.dispose();
    _labelProvider.dispose();
    _focusProvider.dispose();
    super.dispose();
  }

  void _scheduleTick() {
    final now = DateTime.now();
    final next = DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
      now.second + 1,
    );
    _timer = Timer(next.difference(now), () {
      _updateFields(DateTime.now(), animate: true);
      _scheduleTick();
    });
  }

  void _updateFields(DateTime time, {required bool animate}) {
    for (final field in _fields) {
      field.update(time, animate: animate);
    }
    if (!animate || !_initialized) {
      return;
    }
    _dotProvider.setData(_buildDots());
    _focusProvider.setData(_buildFocus());
  }

  List<_PolarRing> _buildRings() {
    return [
      for (var index = 0; index < _fields.length; index++)
        _PolarRing(id: 'ring-$index', radius: _fields[index].spec.radiusRatio),
    ];
  }

  List<_PolarDot> _buildDots() {
    final result = <_PolarDot>[];
    for (var fieldIndex = 0; fieldIndex < _fields.length; fieldIndex++) {
      final field = _fields[fieldIndex];
      for (var index = 0; index < field.spec.labels.length; index++) {
        final color = Palette.interpolateRainbow(
          index / field.spec.labels.length,
        );
        result.add(
          _PolarDot(
            id: 'dot-$fieldIndex-$index',
            angle: index / field.spec.labels.length,
            radius: field.spec.radiusRatio,
            style: PaintStyle.fill(
              fillColor: index == field.index ? color : Colors.white,
            ),
          ),
        );
      }
    }
    return result;
  }

  List<_PolarLabel> _buildLabels() {
    final result = <_PolarLabel>[];
    for (var fieldIndex = 0; fieldIndex < _fields.length; fieldIndex++) {
      final field = _fields[fieldIndex];
      for (var index = 0; index < field.spec.labels.length; index++) {
        result.add(
          _PolarLabel(
            id: 'label-$fieldIndex-$index',
            text: field.spec.labels[index],
            angle: index / field.spec.labels.length,
            radius: field.spec.radiusRatio,
          ),
        );
      }
    }
    return result;
  }

  List<_PolarFocus> _buildFocus() {
    return [
      for (var index = 0; index < _fields.length; index++)
        _PolarFocus(
          id: 'focus-$index',
          angle: _fields[index].focusTo,
          radius: _fields[index].spec.radiusRatio,
        ),
    ];
  }

  ChartOption _buildOption() {
    const positionScale = ScaleSpec(domains: [0, 1], nice: false);
    const updateAnimation = AnimationSpec(
      enter: null,
      update: AnimData(
        animation: MorphAnimation(),
        duration: Duration(milliseconds: 750),
        curve: Curves.easeOut,
        threshold: -1,
      ),
      exit: null,
    );
    return ChartOption(
      marks: [
        IntervalMark<_PolarRing>(
          dataProvider: _ringProvider,
          encoders: [
            Encoder<_PolarRing>.of(
              dim: Dim.x,
              accessor: (_, _) => [0, 1],
              scale: positionScale,
            ),
            Encoder<_PolarRing>.of(
              dim: Dim.y,
              accessor: (ring, _) => [ring.radius, ring.radius],
              scale: positionScale,
            ),
            Encoder<_PolarRing>.valueOf(
              dim: Dim.style,
              value: const PaintStyle.stroke(
                strokeColor: Colors.black,
                strokeWidth: 1.5,
              ),
            ),
          ],
          animation: AnimationSpec.none,
          clip: false,
        ),
        PointMark<_PolarDot>(
          dataProvider: _dotProvider,
          encoders: [
            Encoder<_PolarDot>.of(
              dim: Dim.x,
              accessor: (dot, _) => dot.angle,
              scale: positionScale,
            ),
            Encoder<_PolarDot>.of(
              dim: Dim.y,
              accessor: (dot, _) => dot.radius,
              scale: positionScale,
            ),
            Encoder<_PolarDot>.of(
              dim: Dim.style,
              accessor: (dot, _) => dot.style,
            ),
            Encoder<_PolarDot>.valueOf(dim: Dim.width, value: 11.0),
            Encoder<_PolarDot>.valueOf(dim: Dim.height, value: 11.0),
          ],
          animation: updateAnimation,
          clip: false,
        ),
        TextMark<_PolarLabel>(
          dataProvider: _labelProvider,
          encoders: [
            Encoder<_PolarLabel>.of(
              dim: Dim.x,
              accessor: (label, _) => label.angle,
              scale: positionScale,
            ),
            Encoder<_PolarLabel>.of(
              dim: Dim.y,
              accessor: (label, _) => label.radius,
              scale: positionScale,
            ),
            Encoder<_PolarLabel>.of(
              dim: Dim.label,
              accessor: (label, _) => label.text,
            ),
          ],
          align: (_, _) => Alignment.center,
          style: (_, _) => const LabelStyle(
            textStyle: TextStyle(
              color: Color(0xff222222),
              fontSize: 14,
              fontWeight: FontWeight.w500,
              fontFamily: 'NotoSansSC',
            ),
          ),
          animation: AnimationSpec.none,
          clip: false,
        ),
        PointMark<_PolarFocus>(
          dataProvider: _focusProvider,
          encoders: [
            Encoder<_PolarFocus>.of(
              dim: Dim.x,
              accessor: (focus, _) => focus.angle,
              scale: positionScale,
            ),
            Encoder<_PolarFocus>.of(
              dim: Dim.y,
              accessor: (focus, _) => focus.radius,
              scale: positionScale,
            ),
            Encoder<_PolarFocus>.valueOf(
              dim: Dim.style,
              value: const PaintStyle.stroke(
                strokeColor: Colors.black,
                strokeWidth: 2.5,
              ),
            ),
            Encoder<_PolarFocus>.valueOf(dim: Dim.width, value: 17.0),
            Encoder<_PolarFocus>.valueOf(dim: Dim.height, value: 17.0),
          ],
          animation: updateAnimation,
          clip: false,
        ),
      ],
      coord: [
        Polar(
          padding: EdgeInsets.zero,
          outerRadius: const Num.percent(1.2),
          axisStyles: const [
            AxisSpec.ofX(enable: false),
            AxisSpec.ofY(enable: false),
          ],
        ),
      ],
      legend: const Legend(show: false),
      toolTip: null,
      interactions: const [],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Center(child: AspectRatio(aspectRatio: 1, child: Chart(_option)));
  }
}

typedef _LabelIndexer = int Function(DateTime time);

int _monthOfYear(DateTime time) => time.month - 1;

int _dayOfMonth(DateTime time) => time.day - 1;

int _dayOfWeek(DateTime time) => time.weekday % 7;

int _hourOfDay(DateTime time) => time.hour;

int _minuteOfHour(DateTime time) => time.minute;

int _secondOfMinute(DateTime time) => time.second;

class _FieldSpec {
  final double radiusRatio;
  final List<String> labels;
  final _LabelIndexer indexOf;

  const _FieldSpec({
    required this.radiusRatio,
    required this.labels,
    required this.indexOf,
  });
}

class _FieldState {
  final _FieldSpec spec;
  int index = 0;
  int cycle = 0;
  double focusTo = 0;

  _FieldState(this.spec);

  void update(DateTime time, {required bool animate}) {
    final next = spec.indexOf(time).clamp(0, spec.labels.length - 1).toInt();
    if (!animate) {
      index = next;
      cycle = 0;
      focusTo = _targetAngle(next, 0);
      return;
    }
    if (next < index) {
      cycle++;
    }
    index = next;
    focusTo = _targetAngle(index, cycle);
  }

  double _targetAngle(int index, int cycle) {
    return index / spec.labels.length + cycle;
  }
}

class _PolarRing {
  final String id;
  final double radius;

  const _PolarRing({required this.id, required this.radius});
}

class _PolarDot {
  final String id;
  final double angle;
  final double radius;
  final PaintStyle style;

  const _PolarDot({
    required this.id,
    required this.angle,
    required this.radius,
    required this.style,
  });
}

class _PolarLabel {
  final String id;
  final String text;
  final double angle;
  final double radius;

  const _PolarLabel({
    required this.id,
    required this.text,
    required this.angle,
    required this.radius,
  });
}

class _PolarFocus {
  final String id;
  final double angle;
  final double radius;

  const _PolarFocus({
    required this.id,
    required this.angle,
    required this.radius,
  });
}
