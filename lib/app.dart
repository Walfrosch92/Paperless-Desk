import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:window_manager/legacy.dart';

import 'core/api/models.dart';
import 'core/app_info.dart';
import 'core/state/session.dart';
import 'design/theme.dart';
import 'features/documents/detail_pane.dart';
import 'features/setup/app_mark.dart';
import 'features/setup/setup_screen.dart';
import 'features/shell/shell.dart';
import 'l10n/strings.dart';
import 'shared/widgets.dart';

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

/// Weiteres Fenster: zeigt nur ein Dokument (Vorschau) – „In neuem Fenster öffnen“.
class ViewerWindowApp extends ConsumerWidget {
  final int documentId;
  final String title;
  const ViewerWindowApp({super.key, required this.documentId, required this.title});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    return MaterialApp(
      title: title.isEmpty ? AppInfo.name : title,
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
      home: _Viewer(documentId: documentId, title: title),
    );
  }
}

final _viewerDocProvider = FutureProvider.family<Document, int>((ref, id) async {
  final session = await ref.watch(sessionProvider.future);
  if (session is! Connected) throw StateError('not connected');
  return session.client.document(id);
});

class _Viewer extends ConsumerStatefulWidget {
  final int documentId;
  final String title;
  const _Viewer({required this.documentId, required this.title});

  @override
  ConsumerState<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends ConsumerState<_Viewer> {
  @override
  void initState() {
    super.initState();
    () async {
      try {
        await windowManager.setTitle(widget.title.isEmpty ? AppInfo.name : widget.title);
        await windowManager.setSize(const Size(900, 1000));
        await windowManager.center();
      } catch (_) {}
    }();
  }

  @override
  Widget build(BuildContext context) {
    final doc = ref.watch(_viewerDocProvider(widget.documentId));
    final surfaces = Surfaces.of(context);
    return Scaffold(
      backgroundColor: surfaces.canvas,
      body: Padding(
        // macOS: Platz für die Titelleiste lassen.
        padding: EdgeInsets.zero,
        child: switch (doc) {
          AsyncData(:final value) => DocumentPreview(doc: value),
          AsyncError(:final error) => Center(child: Text(errorText(context.s, error))),
          _ => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        },
      ),
    );
  }
}
