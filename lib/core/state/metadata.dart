import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models.dart';
import '../api/paperless_client.dart';
import 'session.dart';

/// Stammdaten des Servers: Tags, Korrespondenten, Typen, Speicherpfade,
/// benutzerdefinierte Felder und gespeicherte Ansichten.
class Metadata {
  final Map<int, Tag> tags;
  final Map<int, NamedObject> correspondents;
  final Map<int, NamedObject> documentTypes;
  final Map<int, NamedObject> storagePaths;
  final Map<int, CustomField> customFields;
  final List<SavedView> savedViews;

  const Metadata({
    this.tags = const {},
    this.correspondents = const {},
    this.documentTypes = const {},
    this.storagePaths = const {},
    this.customFields = const {},
    this.savedViews = const [],
  });

  List<int> get inboxTagIds =>
      tags.values.where((t) => t.isInbox).map((t) => t.id).toList();

  static List<T> sorted<T>(Iterable<T> items, String Function(T) name) =>
      items.toList()..sort(
        (a, b) => name(a).toLowerCase().compareTo(name(b).toLowerCase()),
      );

  List<Tag> get tagList => sorted(tags.values, (t) => t.name);
  List<NamedObject> get correspondentList =>
      sorted(correspondents.values, (t) => t.name);
  List<NamedObject> get documentTypeList =>
      sorted(documentTypes.values, (t) => t.name);
  List<NamedObject> get storagePathList =>
      sorted(storagePaths.values, (t) => t.name);

  Metadata copyWith({
    Map<int, Tag>? tags,
    Map<int, NamedObject>? correspondents,
    Map<int, NamedObject>? documentTypes,
    Map<int, NamedObject>? storagePaths,
  }) => Metadata(
    tags: tags ?? this.tags,
    correspondents: correspondents ?? this.correspondents,
    documentTypes: documentTypes ?? this.documentTypes,
    storagePaths: storagePaths ?? this.storagePaths,
    customFields: customFields,
    savedViews: savedViews,
  );
}

enum NamedKind {
  correspondent('correspondents'),
  documentType('document_types'),
  storagePath('storage_paths');

  final String api;
  const NamedKind(this.api);
}

/// Verwaltbare Objektarten (API-Pfad).
enum ObjectKind {
  tag('tags'),
  correspondent('correspondents'),
  documentType('document_types'),
  storagePath('storage_paths');

  final String api;
  const ObjectKind(this.api);
}

class MetadataNotifier extends AsyncNotifier<Metadata> {
  PaperlessClient get _client => ref.read(clientProvider);

  @override
  Future<Metadata> build() async {
    final client = ref.watch(clientProvider);
    // Einzelne Bereiche dürfen fehlen (fehlende Berechtigung, alte Version).
    Future<List<T>> safe<T>(Future<List<T>> f) async {
      try {
        return await f;
      } on ApiException catch (e) {
        if (e.kind == ApiErrorKind.forbidden ||
            e.kind == ApiErrorKind.notFound) {
          return <T>[];
        }
        rethrow;
      }
    }

    final r = await Future.wait([
      safe(client.tags()),
      safe(client.correspondents()),
      safe(client.documentTypes()),
      safe(client.storagePaths()),
      safe(client.customFields()),
      safe(client.savedViews()),
    ]);
    return Metadata(
      tags: {for (final t in r[0] as List<Tag>) t.id: t},
      correspondents: {for (final t in r[1] as List<NamedObject>) t.id: t},
      documentTypes: {for (final t in r[2] as List<NamedObject>) t.id: t},
      storagePaths: {for (final t in r[3] as List<NamedObject>) t.id: t},
      customFields: {for (final t in r[4] as List<CustomField>) t.id: t},
      savedViews: r[5] as List<SavedView>,
    );
  }

  Future<Tag> createTag(String name) async {
    final tag = await _client.createTag(name, color: _nextColor(name));
    final m = state.value ?? const Metadata();
    state = AsyncData(m.copyWith(tags: {...m.tags, tag.id: tag}));
    return tag;
  }

  Future<NamedObject> createNamed(NamedKind kind, String name) async {
    final obj = await _client.createNamed(kind.api, name);
    final m = state.value ?? const Metadata();
    state = AsyncData(switch (kind) {
      NamedKind.correspondent => m.copyWith(
        correspondents: {...m.correspondents, obj.id: obj},
      ),
      NamedKind.documentType => m.copyWith(
        documentTypes: {...m.documentTypes, obj.id: obj},
      ),
      NamedKind.storagePath => m.copyWith(
        storagePaths: {...m.storagePaths, obj.id: obj},
      ),
    });
    return obj;
  }

  /// Anlegen ([id] null) oder ändern; danach Stammdaten neu laden.
  Future<int> saveObject(
    ObjectKind kind,
    int? id,
    Map<String, dynamic> data,
  ) async {
    final r = id == null
        ? await _client.createObject(kind.api, data)
        : await _client.updateObject(kind.api, id, data);
    ref.invalidateSelf();
    await future;
    return r['id'] as int;
  }

  Future<void> deleteObject(ObjectKind kind, int id) async {
    await _client.deleteObject(kind.api, id);
    ref.invalidateSelf();
    await future;
  }

  Future<SavedView> saveView(int? id, Map<String, dynamic> data) async {
    final v = id == null
        ? await _client.createSavedView(data)
        : await _client.updateSavedView(id, data);
    ref.invalidateSelf();
    await future;
    return v;
  }

  Future<void> deleteView(int id) async {
    await _client.deleteObject('saved_views', id);
    ref.invalidateSelf();
    await future;
  }

  static String suggestColor(String name) => _nextColor(name);

  /// Farbe für neue Tags – aus einer ruhigen Palette, stabil je Name.
  static String _nextColor(String name) {
    const palette = [
      '#4c8c76',
      '#5b7fb5',
      '#b5735b',
      '#8f6bb0',
      '#b59a4c',
      '#4f9aa8',
      '#b55b7f',
      '#6b8f4c',
      '#7a7f8c',
      '#a86f4f',
    ];
    return palette[name.hashCode.abs() % palette.length];
  }
}

final metadataProvider = AsyncNotifierProvider<MetadataNotifier, Metadata>(
  MetadataNotifier.new,
);

/// Stammdaten ohne Warten – leer, solange sie laden.
final metaProvider = Provider<Metadata>(
  (ref) => ref.watch(metadataProvider).value ?? const Metadata(),
);

/// Anzahl Dokumente im Posteingang (Abzeichen in der Seitenleiste).
final inboxCountProvider = FutureProvider<int?>((ref) async {
  try {
    return await ref.watch(clientProvider).inboxCount();
  } catch (_) {
    return null;
  }
});
