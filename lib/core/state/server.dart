import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/document_query.dart';
import '../api/models.dart';
import 'session.dart';

/// Kennzahlen für die Übersicht.
final statisticsProvider = FutureProvider<Statistics>(
  (ref) => ref.watch(clientProvider).statistics(),
);

/// Die ersten Dokumente einer gespeicherten Ansicht (Übersicht).
final viewPreviewProvider =
    FutureProvider.family<PageResult<Document>, SavedView>((ref, view) {
      return ref
          .watch(clientProvider)
          .documents(
            DocumentQuery(
              baseParams: savedViewParams(view.rules),
              sort: SortField.fromApi(view.sortField),
              descending: view.sortField == null ? true : view.sortReverse,
            ),
            pageSize: 8,
          );
    });

/// Zuletzt hinzugefügte Dokumente (Übersicht).
final recentDocumentsProvider = FutureProvider<PageResult<Document>>(
  (ref) => ref
      .watch(clientProvider)
      .documents(
        const DocumentQuery(sort: SortField.added, descending: true),
        pageSize: 8,
      ),
);

final shareLinksProvider = FutureProvider.family<List<ShareLink>, int>(
  (ref, id) => ref.watch(clientProvider).shareLinks(id),
);

final usersProvider = FutureProvider<List<User>>(
  (ref) => ref.watch(clientProvider).users(),
);
final groupsProvider = FutureProvider<List<Group>>(
  (ref) => ref.watch(clientProvider).groups(),
);

final permissionsProvider = FutureProvider.family<DocPermissions, int>(
  (ref, id) => ref.watch(clientProvider).permissions(id),
);

final tasksProvider = FutureProvider<List<PaperlessTask>>(
  (ref) => ref.watch(clientProvider).tasks(),
);

/// Ungelesene Aufgaben (für die Plakette in der Seitenleiste).
final openTaskCountProvider = Provider<int>(
  (ref) =>
      ref.watch(tasksProvider).value?.where((t) => !t.acknowledged).length ?? 0,
);

final logNamesProvider = FutureProvider<List<String>>(
  (ref) => ref.watch(clientProvider).logNames(),
);

final logProvider = FutureProvider.family<List<String>, String>(
  (ref, name) => ref.watch(clientProvider).log(name),
);


// ---------------------------------------------------------------------------
// Eigenes Logo der Weboberfläche
// ---------------------------------------------------------------------------

class ShowServerLogoNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(configProvider).showServerLogo;

  Future<void> set(bool v) async {
    await ref.read(configProvider).setShowServerLogo(v);
    state = v;
  }
}

final showServerLogoProvider =
    NotifierProvider<ShowServerLogoNotifier, bool>(ShowServerLogoNotifier.new);

/// (Bytes, istSvg) des Server-Logos – null, wenn keins gesetzt oder ausgeblendet.
final serverLogoProvider = FutureProvider<(Uint8List, bool)?>((ref) async {
  if (!ref.watch(showServerLogoProvider)) return null;
  return ref.watch(clientProvider).appLogo();
});


/// Reihenfolge der Ansichten ('dashboard' | 'sidebar') – wie in der Weboberfläche.
final viewOrderProvider = FutureProvider.family<List<int>, String>(
  (ref, where) => ref.watch(clientProvider).viewOrder(where),
);

/// Sortiert Ansichten nach der gespeicherten Reihenfolge; unbekannte ans Ende.
List<SavedView> sortViews(List<SavedView> views, List<int>? order) {
  if (order == null || order.isEmpty) return views;
  int pos(SavedView v) {
    final i = order.indexOf(v.id);
    return i < 0 ? order.length : i;
  }
  return [...views]..sort((a, b) => pos(a).compareTo(pos(b)));
}
