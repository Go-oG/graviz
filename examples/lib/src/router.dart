import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

import 'detail_page.dart';
import 'home_page.dart';

final router = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const HomePage(),
      routes: [
        GoRoute(
          path: 'detail',
          builder: (context, state) {
            final extra = state.extra as Map<String, dynamic>;
            return DetailPage(
              option: extra['option'] as ChartOption,
              builder: extra['builder'] as WidgetBuilder?,
              title: extra['title'] as String,
              groupTitle: extra['groupTitle'] as String,
            );
          },
        ),
      ],
    ),
  ],
);
