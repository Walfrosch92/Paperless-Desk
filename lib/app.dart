import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/app_info.dart';
import 'core/state/session.dart';
import 'design/theme.dart';
import 'features/setup/app_mark.dart';
import 'features/setup/setup_screen.dart';
import 'features/shell/shell.dart';

class PaperlessDeskApp extends ConsumerWidget {
  const PaperlessDeskApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    return MaterialApp(
      title: AppInfo.name,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light, seed: ref.watch(accentColorProvider)),
      darkTheme: buildTheme(Brightness.dark, seed: ref.watch(accentColorProvider)),
      themeMode: switch (settings.theme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      locale: settings.language == 'system' ? null : Locale(settings.language),
      supportedLocales: const [Locale('en'), Locale('de')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const _Root(),
    );
  }
}

class _Root extends ConsumerWidget {
  const _Root();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final child = switch (session) {
      AsyncData(value: Connected()) => const Shell(),
      AsyncData(value: final ConnectionFailed f) => ConnectionErrorScreen(f),
      AsyncData(value: NeedsSetup()) => const SetupScreen(),
      _ => const _Splash(),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: KeyedSubtree(key: ValueKey(child.runtimeType), child: child),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Surfaces.of(context).sidebar,
        body: const Center(child: AppMark(size: 64)),
      );
}
