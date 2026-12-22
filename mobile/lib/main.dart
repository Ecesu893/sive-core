
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/splash_screen.dart';
import 'theme/app_theme.dart';

final ValueNotifier<AppTheme> appThemeNotifier =
    ValueNotifier<AppTheme>(AppTheme.original);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final savedTheme = prefs.getString('app_theme');

  appThemeNotifier.value = AppTheme.values.firstWhere(
    (theme) => theme.name == savedTheme,
    orElse: () => AppTheme.original,
  );

  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  final shortestSide =
      view.physicalSize.shortestSide / view.devicePixelRatio;

  SystemChrome.setPreferredOrientations(
    shortestSide >= 600
        ? [
            DeviceOrientation.landscapeLeft,
            DeviceOrientation.landscapeRight,
          ]
        : [DeviceOrientation.portraitUp],
  );

  runApp(const SiveCoreApp());
}

class SiveCoreApp extends StatelessWidget {
  const SiveCoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: appThemeNotifier,
      builder: (context, selectedTheme, child) {
        return MaterialApp(
          title: 'Şive Köprüsü',
          debugShowCheckedModeBanner: false,
          theme: selectedTheme.themeData,
          home: const SplashScreen(),
        );
      },
    );
  }
}
