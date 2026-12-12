import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../design_system/mova_theme.dart';
import 'router.dart';

class MovaApp extends ConsumerWidget {
  const MovaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: MovaTheme.dark(),
      routerConfig: ref.watch(routerProvider),
      locale: const Locale('pt', 'AO'),
      supportedLocales: const <Locale>[
        Locale('pt', 'AO'),
        Locale('pt', 'PT'),
        Locale('en'),
      ],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
