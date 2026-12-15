import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/document_query.dart';
import '../api/models.dart';
import '../storage/config_store.dart';
import 'metadata.dart';
import 'session.dart';

// ---------------------------------------------------------------------------
// Seitenleiste: was gerade angezeigt wird
// ---------------------------------------------------------------------------

sealed class SidebarItem {
  const SidebarItem();
}

class InboxItem extends SidebarItem {
  const InboxItem();
  @override
  bool operator ==(Object other) => other is InboxItem;
  @override
  int get hashCode => 1;
}

class AllItem extends SidebarItem {
  const AllItem();
  @override
  bool operator ==(Object other) => other is AllItem;
  @override
  int get hashCode => 2;
}

/// KI-Chat über das ganze Archiv.
class ChatItem extends SidebarItem {
  const ChatItem();
  @override
  bool operator ==(Object other) => other is ChatItem;
  @override
  int get hashCode => 3;
}

class TrashItem extends SidebarItem {
  const TrashItem();
  @override
  bool operator ==(Object other) => other is TrashItem;
  @override
  int get hashCode => 4;
}

/// Verwaltung von Tags, Korrespondenten, Typen, Speicherpfaden, Ansichten.
class ManageItem extends SidebarItem {
  const ManageItem();
  @override
  bool operator ==(Object other) => other is ManageItem;
  @override
  int get hashCode => 5;
}

/// Übersicht mit Kennzahlen und Ansichten.
class DashboardItem extends SidebarItem {
  const DashboardItem();
  @override
  bool operator ==(Object other) => other is DashboardItem;
  @override
  int get hashCode => 6;
}

/// Hintergrundaufgaben und Server-Protokolle.
class TasksItem extends SidebarItem {
  const TasksItem();
  @override
  bool operator ==(Object other) => other is TasksItem;
  @override
  int get hashCode => 7;
}

/// Administration (nur Superuser).
class AdminItem extends SidebarItem {
  const AdminItem();
  @override
  bool operator ==(Object other) => other is AdminItem;
  @override
  int get hashCode => 8;
}

/// Ganzseitige Ansichten ohne Dokumentliste.
bool isPageItem(SidebarItem i) =>
    i is ChatItem ||
    i is TrashItem ||
    i is ManageItem ||
    i is DashboardItem ||
    i is TasksItem ||
    i is AdminItem;

enum FilterKind { view, tag, correspondent, documentType, storagePath }

class FilterItem extends SidebarItem {
  final FilterKind kind;
  final int id;
  const FilterItem(this.kind, this.id);
  @override
  bool operator ==(Object other) =>
      other is FilterItem && other.kind == kind && other.id == id;
  @override
  int get hashCode => Object.hash(kind, id);
}

class SidebarNotifier extends Notifier<SidebarItem> {
  @override
  SidebarItem build() => const InboxItem();
  void select(SidebarItem item) {
    if (item == state) return;
    state = item;
    ref.read(searchProvider.notifier).set('');
    ref.read(selectionProvider.notifier).clear();
  }
}

final sidebarProvider = NotifierProvider<SidebarNotifier, SidebarItem>(
  SidebarNotifier.new,
);

class SearchNotifier extends Notifier<String> {
  @override
  String build() => '';
  void set(String v) => state = v;
}

final searchProvider = NotifierProvider<SearchNotifier, String>(
  SearchNotifier.new,
);

/// Eigene Sortierung (null = Vorgabe der Ansicht).
class SortNotifier extends Notifier<(SortField, bool)?> {
  @override
  (SortField, bool)? build() {
    ref.watch(sidebarProvider); // Ansicht gewechselt → Vorgabe
    return null;
  }

  void set(SortField f, bool desc) => state = (f, desc);
}

final sortProvider = NotifierProvider<SortNotifier, (SortField, bool)?>(
  SortNotifier.new,
);

/// Filterregeln, mit denen eine Ansicht beginnt.
List<FilterRule> initialRules(SidebarItem item, Metadata meta) =>
    switch (item) {
      InboxItem() => const [FilterRule(Rule.inInbox, 'true')],
      FilterItem(kind: FilterKind.view, :final id) =>
        meta.savedViews.where((v) => v.id == id).firstOrNull?.rules ?? const [],
      FilterItem(kind: FilterKind.tag, :final id) => [
        FilterRule(Rule.tagsAll, '$id'),
      ],
      FilterItem(kind: FilterKind.correspondent, :final id) => [
        FilterRule(Rule.correspondentAny, '$id'),
      ],
      FilterItem(kind: FilterKind.documentType, :final id) => [
        FilterRule(Rule.documentTypeAny, '$id'),
      ],
      FilterItem(kind: FilterKind.storagePath, :final id) => [
        FilterRule(Rule.storagePathAny, '$id'),
      ],
      _ => const [],
    };

/// Aktuelle Filterregeln der Liste – startet mit denen der Ansicht und wird
/// über die Filterleiste verändert.
class FilterRulesNotifier extends Notifier<List<FilterRule>> {
  @override
  List<FilterRule> build() =>
      initialRules(ref.watch(sidebarProvider), ref.read(metaProvider));

  void set(List<FilterRule> rules) => state = rules;
  void reset() =>
      state = initialRules(ref.read(sidebarProvider), ref.read(metaProvider));
}

final filterRulesProvider =
    NotifierProvider<FilterRulesNotifier, List<FilterRule>>(
      FilterRulesNotifier.new,
    );

/// Weicht der Filter von der Ansicht ab?
final filterDirtyProvider = Provider<bool>((ref) {
  final rules = ref.watch(filterRulesProvider);
  return !rules.sameAs(
    initialRules(ref.watch(sidebarProvider), ref.read(metaProvider)),
  );
});

/// Fertige Abfrage für die Liste.
final queryProvider = Provider<DocumentQuery>((ref) {
  final item = ref.watch(sidebarProvider);
  final search = ref.watch(searchProvider);
  final sort = ref.watch(sortProvider);
  final rules = ref.watch(filterRulesProvider);
  final meta = ref.watch(metaProvider);

  var field = SortField.created;
  var desc = true;
  switch (item) {
    case InboxItem():
      field = SortField.added;
    case FilterItem(kind: FilterKind.view, :final id):
      final view = meta.savedViews.where((v) => v.id == id).firstOrNull;
      if (view != null) {
        field = SortField.fromApi(view.sortField);
        desc = view.sortReverse;
      }
    default:
      break;
  }
  if (sort != null) {
    field = sort.$1;
    desc = sort.$2;
  }
  return DocumentQuery(
    baseParams: savedViewParams(rules),
    search: search,
    sort: field,
    descending: desc,
  );
});

// ---------------------------------------------------------------------------
// Dokumentliste mit Nachladen
// ---------------------------------------------------------------------------

class DocList {
  final List<Document> items;
  final int total;
  final bool hasMore;
  final int page;
  final bool loadingMore;

  const DocList(
    this.items,
    this.total,
    this.hasMore,
    this.page, {
    this.loadingMore = false,
  });

  DocList copyWith({
    List<Document>? items,
    int? total,
    bool? hasMore,
    int? page,
    bool? loadingMore,
  }) => DocList(
    items ?? this.items,
    total ?? this.total,
    hasMore ?? this.hasMore,
    page ?? this.page,
    loadingMore: loadingMore ?? this.loadingMore,
  );
}

const _pageSize = 50;

class DocumentListNotifier extends AsyncNotifier<DocList> {
  @override
  Future<DocList> build() async {
    final query = ref.watch(queryProvider);
    final client = ref.watch(clientProvider);
    final r = await client.documents(query, pageSize: _pageSize);
    return DocList(r.results, r.count, r.hasMore, 1);
  }

  Future<void> loadMore() async {
    final cur = state.value;
    if (cur == null || !cur.hasMore || cur.loadingMore) return;
    state = AsyncData(cur.copyWith(loadingMore: true));
    try {
      final r = await ref
          .read(clientProvider)
          .documents(
            ref.read(queryProvider),
            page: cur.page + 1,
            pageSize: _pageSize,
          );
      final now = state.value ?? cur;
      final known = now.items.map((d) => d.id).toSet();
      state = AsyncData(
        now.copyWith(
          items: [
            ...now.items,
            ...r.results.where((d) => !known.contains(d.id)),
          ],
          total: r.count,
          hasMore: r.hasMore,
          page: cur.page + 1,
          loadingMore: false,
        ),
      );
    } catch (_) {
      state = AsyncData((state.value ?? cur).copyWith(loadingMore: false));
    }
  }

  /// Ein geändertes Dokument in der Liste ersetzen – oder entfernen, wenn es
  /// nicht mehr in die aktuelle Ansicht passt (z. B. Posteingang erledigt).
  void replace(Document doc, {bool stillMatches = true}) {
    final cur = state.value;
    if (cur == null) return;
    if (!stillMatches) {
      remove({doc.id});
      return;
    }
    state = AsyncData(
      cur.copyWith(
        items: [for (final d in cur.items) d.id == doc.id ? doc : d],
      ),
    );
  }

  void remove(Set<int> ids) {
    final cur = state.value;
    if (cur == null) return;
    final before = cur.items.length;
    final items = cur.items.where((d) => !ids.contains(d.id)).toList();
    state = AsyncData(
      cur.copyWith(items: items, total: cur.total - (before - items.length)),
    );
  }
}

final documentListProvider =
    AsyncNotifierProvider<DocumentListNotifier, DocList>(
      DocumentListNotifier.new,
    );

// ---------------------------------------------------------------------------
// Auswahl (wie im Finder: Klick, ⌘/Strg-Klick, Umschalt-Klick)
// ---------------------------------------------------------------------------

class Selection {
  final Set<int> ids;
  final int? anchor;
  const Selection(this.ids, this.anchor);

  int? get single => ids.length == 1 ? ids.first : null;
}

class SelectionNotifier extends Notifier<Selection> {
  @override
  Selection build() => const Selection({}, null);

  void clear() => state = const Selection({}, null);

  void only(int id) => state = Selection({id}, id);

  void click(int id, {bool toggle = false, bool range = false}) {
    if (range && state.anchor != null) {
      final ids = _orderedIds();
      final a = ids.indexOf(state.anchor!);
      final b = ids.indexOf(id);
      if (a >= 0 && b >= 0) {
        final lo = a < b ? a : b;
        final hi = a < b ? b : a;
        state = Selection({...ids.sublist(lo, hi + 1)}, state.anchor);
        return;
      }
    }
    if (toggle) {
      final next = {...state.ids};
      if (!next.remove(id)) next.add(id);
      state = Selection(next, id);
      return;
    }
    // Erneuter Klick auf das einzige ausgewählte Dokument schließt die Ansicht.
    if (state.ids.length == 1 && state.ids.contains(id)) {
      clear();
      return;
    }
    only(id);
  }

  void selectAll() {
    final ids = _orderedIds();
    state = Selection(ids.toSet(), ids.isEmpty ? null : ids.first);
  }

  /// Nächstes/vorheriges Dokument (Pfeiltasten, J/K).
  void move(int delta) {
    final ids = _orderedIds();
    if (ids.isEmpty) return;
    final cur = state.anchor == null ? -1 : ids.indexOf(state.anchor!);
    var next = cur < 0 ? 0 : cur + delta;
    next = next.clamp(0, ids.length - 1);
    only(ids[next]);
    // Kurz vor dem Ende weitere Seite laden.
    if (next >= ids.length - 5) {
      ref.read(documentListProvider.notifier).loadMore();
    }
  }

  /// Nach Löschen/Erledigen: das Dokument nach den entfernten wählen.
  void selectAfterRemoval(Set<int> removed) {
    final ids = _orderedIds();
    final firstIdx = ids.indexWhere(removed.contains);
    final rest = ids.where((i) => !removed.contains(i)).toList();
    if (rest.isEmpty) {
      clear();
      return;
    }
    final idx = firstIdx < 0 ? 0 : firstIdx.clamp(0, rest.length - 1);
    only(rest[idx]);
  }

  List<int> _orderedIds() =>
      ref.read(documentListProvider).value?.items.map((d) => d.id).toList() ??
      const [];
}

final selectionProvider = NotifierProvider<SelectionNotifier, Selection>(
  SelectionNotifier.new,
);

/// Einzelnes Dokument mit vollem Inhalt (für die Detailansicht).
final documentProvider = FutureProvider.family<Document, int>(
  (ref, id) => ref.watch(clientProvider).document(id),
);

final suggestionsProvider = FutureProvider.family<Suggestions?, int>((
  ref,
  id,
) async {
  try {
    return await ref.watch(clientProvider).suggestions(id);
  } catch (_) {
    return null;
  }
});

final notesProvider = FutureProvider.family<List<Note>, int>(
  (ref, id) => ref.watch(clientProvider).notes(id),
);

// ---------------------------------------------------------------------------
// Ansichts-Einstellungen (Breite der Liste, Inspektor, Raster)
// ---------------------------------------------------------------------------

class LayoutPrefs {
  final double listWidth;
  final bool inspector;
  final String style; // list | grid | table
  const LayoutPrefs(this.listWidth, this.inspector, this.style);
  bool get grid => style == 'grid';
  bool get table => style == 'table';
}

class LayoutNotifier extends Notifier<LayoutPrefs> {
  ConfigStore get _c => ref.read(configProvider);
  Timer? _save;

  @override
  LayoutPrefs build() =>
      LayoutPrefs(_c.listWidth, _c.inspectorVisible, _c.listStyle);

  void setListWidth(double w) {
    state = LayoutPrefs(w, state.inspector, state.style);
    _save?.cancel();
    _save = Timer(const Duration(milliseconds: 400), () => _c.setListWidth(w));
  }

  void toggleInspector() {
    state = LayoutPrefs(state.listWidth, !state.inspector, state.style);
    _c.setInspectorVisible(state.inspector);
  }

  void setStyle(String v) {
    state = LayoutPrefs(state.listWidth, state.inspector, v);
    _c.setListStyle(v);
  }
}

final layoutProvider = NotifierProvider<LayoutNotifier, LayoutPrefs>(
  LayoutNotifier.new,
);

// ---------------------------------------------------------------------------
// Papierkorb, Verlauf, technische Angaben, Versionen
// ---------------------------------------------------------------------------

final trashProvider = FutureProvider<List<Document>>((ref) async {
  final client = ref.watch(clientProvider);
  final out = <Document>[];
  var page = 1;
  while (page < 50) {
    final r = await client.trash(page: page);
    out.addAll(r.results);
    if (!r.hasMore) break;
    page++;
  }
  return out;
});

final historyProvider = FutureProvider.family<List<HistoryEntry>, int>(
  (ref, id) => ref.watch(clientProvider).history(id),
);

final docMetadataProvider = FutureProvider.family<DocMetadata, int>(
  (ref, id) => ref.watch(clientProvider).metadata(id),
);

/// In der Vorschau gezeigte Version (null = aktuelle).
class PreviewVersionNotifier extends Notifier<int?> {
  PreviewVersionNotifier(this.docId);
  final int docId;
  @override
  int? build() => null;
  void set(int? v) => state = v;
}

final previewVersionProvider =
    NotifierProvider.family<PreviewVersionNotifier, int?, int>(
      PreviewVersionNotifier.new,
    );


/// Schmale Seitenleiste (nur Symbole) – wie „slim sidebar“ der Weboberfläche.
class SlimSidebarNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(configProvider).slimSidebar;

  void toggle() {
    state = !state;
    ref.read(configProvider).setSlimSidebar(state);
  }
}

final slimSidebarProvider = NotifierProvider<SlimSidebarNotifier, bool>(SlimSidebarNotifier.new);
