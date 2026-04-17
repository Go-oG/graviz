import 'package:material_ui/material_ui.dart' hide Animation;

import 'src/router.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final fontFamily = "NotoSansSC";
    return MaterialApp.router(
      title: 'Graviz Examples',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: ThemeData(
        fontFamily: fontFamily,
        textTheme: ThemeData.light().textTheme.apply(fontFamily: fontFamily),
        primaryTextTheme: ThemeData.light().primaryTextTheme.apply(fontFamily: fontFamily),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff1677ff)),
        scaffoldBackgroundColor: const Color(0xfff7f9fc),
        useMaterial3: true,
        cardTheme: const CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8))),
        ),
      ),
    );
  }
}
