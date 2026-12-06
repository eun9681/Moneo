import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api/local_api.dart';
import 'screens/start.dart';
import 'theme.dart';
import 'widgets/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MoneoApp(api: LocalMoneoApi()));
}

class MoneoApp extends StatelessWidget {
  const MoneoApp({super.key, required this.api});

  final LocalMoneoApi api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MONEO',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      locale: const Locale('ko', 'KR'),
      supportedLocales: const [Locale('ko', 'KR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => PhoneFrame(child: child!),
      home: StartScreen(api: api),
    );
  }
}
