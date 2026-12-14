import 'dart:ui' show Color;

// ---------------------------------------------------------------------------
// Datenmodelle der Paperless-ngx-API. Bewusst tolerant geparst: Je nach
// API-Version fehlen Felder oder haben eine andere Form (z. B. `created` als
// Datum oder Zeitstempel, `notes` als Liste oder Anzahl).
// ---------------------------------------------------------------------------

int? _int(dynamic v) => v is int ? v : (v is String ? int.tryParse(v) : null);

DateTime? _date(dynamic v) {
  if (v is! String || v.isEmpty) return null;
  return DateTime.tryParse(v)?.toLocal();
}

/// `created` ist ab API 9 ein reines Datum. Für die Anzeige zählt nur der Tag
/// – ohne Zeitzonenverschiebung (sonst wird aus 01.03. der 28.02.).
DateTime? _day(dynamic v) {
  if (v is! String || v.length < 10) return null;
  return DateTime.tryParse(v.substring(0, 10));
}

Color parseHexColor(String? hex, {Color fallback = const Color(0xFF9E9E9E)}) {
  if (hex == null) return fallback;
  var h = hex.replaceFirst('#', '');
  if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
  final v = int.tryParse(h, radix: 16);
  if (v == null || h.length != 6) return fallback;
  return Color(0xFF000000 | v);
}

/// Automatische Zuordnung (Paperless „matching_algorithm“).
enum MatchAlgorithm {
  none(0),
  any(1),
  all(2),
  literal(3),
  regex(4),
  fuzzy(5),
  auto(6);

  final int id;
  const MatchAlgorithm(this.id);
  static MatchAlgorithm from(dynamic v) =>
      values.firstWhere((m) => m.id == _int(v), orElse: () => none);
}

/// Zuordnungsregel – gemeinsam für Tags, Korrespondenten, Typen, Pfade.
class MatchRule {
  final MatchAlgorithm algorithm;
  final String match;
  final bool insensitive;
  const MatchRule({
    this.algorithm = MatchAlgorithm.none,
    this.match = '',
    this.insensitive = true,
  });

  factory MatchRule.fromJson(Map<String, dynamic> j) => MatchRule(
    algorithm: MatchAlgorithm.from(j['matching_algorithm']),
    match: (j['match'] ?? '') as String,
    insensitive: j['is_insensitive'] != false,
  );

  Map<String, dynamic> toJson() => {
    'matching_algorithm': algorithm.id,
    'match': match,
    'is_insensitive': insensitive,
  };
}

class Tag {
  final int id;
  final String name;
  final Color color;
  final bool isInbox;
  final int documentCount;
  final MatchRule rule;

  /// Übergeordneter Tag (Paperless ≥ 2.18, Tag-Hierarchie).
  final int? parent;

  const Tag({
    required this.id,
    required this.name,
    required this.color,
    this.isInbox = false,
    this.documentCount = 0,
    this.rule = const MatchRule(),
    this.parent,
  });

  factory Tag.fromJson(Map<String, dynamic> j) => Tag(
    id: j['id'] as int,
    name: (j['name'] ?? '') as String,
    color: parseHexColor(j['color'] as String?),
    isInbox: j['is_inbox_tag'] == true,
    documentCount: _int(j['document_count']) ?? 0,
    rule: MatchRule.fromJson(j),
    parent: _int(j['parent']),
  );
}

String colorToHex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Korrespondent, Dokumenttyp oder Speicherpfad – für die App gleich gebaut.
class NamedObject {
  final int id;
  final String name;
  final int documentCount;
  final MatchRule rule;

  /// Nur Speicherpfade: Ablagemuster, z. B. `{{ correspondent }}/{{ title }}`.
  final String? path;

  const NamedObject({
    required this.id,
    required this.name,
    this.documentCount = 0,
    this.rule = const MatchRule(),
    this.path,
  });

  factory NamedObject.fromJson(Map<String, dynamic> j) => NamedObject(
    id: j['id'] as int,
    name: (j['name'] ?? '') as String,
    documentCount: _int(j['document_count']) ?? 0,
    rule: MatchRule.fromJson(j),
    path: j['path'] as String?,
  );
}

class CustomField {
  final int id;
  final String name;

  /// string, url, date, boolean, integer, float, monetary, documentlink,
  /// select, longtext
  final String dataType;

  /// Bei `select`: Auswahlmöglichkeiten (ab 2.15 Objekte mit id/label,
  /// davor reine Texte – dann ist der Index der Wert).
  final List<({Object id, String label})> options;

  const CustomField({
    required this.id,
    required this.name,
    required this.dataType,
    this.options = const [],
  });

  factory CustomField.fromJson(Map<String, dynamic> j) {
    final raw = (j['extra_data'] is Map)
        ? (j['extra_data']['select_options'] as List?) ?? const []
        : const [];
    final options = <({Object id, String label})>[];
    for (var i = 0; i < raw.length; i++) {
      final o = raw[i];
      if (o is Map) {
        options.add((id: o['id'] ?? i, label: '${o['label'] ?? ''}'));
      } else if (o != null) {
        options.add((id: i, label: '$o'));
      }
    }
    return CustomField(
      id: j['id'] as int,
      name: (j['name'] ?? '') as String,
      dataType: (j['data_type'] ?? 'string') as String,
      options: options,
    );
  }
}

class CustomFieldValue {
  final int field;
  final dynamic value;
  const CustomFieldValue(this.field, this.value);

  factory CustomFieldValue.fromJson(Map<String, dynamic> j) =>
      CustomFieldValue(j['field'] as int, j['value']);

  Map<String, dynamic> toJson() => {'field': field, 'value': value};
}

class FilterRule {
  final int type;
  final String? value;
  const FilterRule(this.type, this.value);

  factory FilterRule.fromJson(Map<String, dynamic> j) =>
      FilterRule(j['rule_type'] as int, j['value']?.toString());

  Map<String, dynamic> toJson() => {'rule_type': type, 'value': value};

  @override
  bool operator ==(Object other) =>
      other is FilterRule && other.type == type && other.value == value;
  @override
  int get hashCode => Object.hash(type, value);
  @override
  String toString() => 'FilterRule($type, $value)';
}

class SavedView {
  final int id;
  final String name;
  final bool showInSidebar;
  final bool showOnDashboard;
  final String? sortField;
  final bool sortReverse;
  final List<FilterRule> rules;

  /// Darstellung wie in der Weboberfläche: table | smallCards | largeCards
  /// (null = Standard der App).
  final String? displayMode;

  /// Angezeigte Felder (title, created, added, tag, correspondent,
  /// documenttype, storagepath, asn, note, pagecount, owner, shared,
  /// custom_field_<id>) – null = Standard.
  final List<String>? displayFields;

  const SavedView({
    required this.id,
    required this.name,
    required this.showInSidebar,
    this.showOnDashboard = false,
    required this.sortField,
    required this.sortReverse,
    required this.rules,
    this.displayMode,
    this.displayFields,
  });

  factory SavedView.fromJson(Map<String, dynamic> j) => SavedView(
    id: j['id'] as int,
    name: (j['name'] ?? '') as String,
    showInSidebar: j['show_in_sidebar'] == true,
    showOnDashboard: j['show_on_dashboard'] == true,
    sortField: j['sort_field'] as String?,
    sortReverse: j['sort_reverse'] == true,
    rules: ((j['filter_rules'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(FilterRule.fromJson)
        .toList(),
    displayMode: j['display_mode'] as String?,
    displayFields: j['display_fields'] is List
        ? [for (final f in j['display_fields'] as List) '$f']
        : null,
  );
}

class Document {
  final int id;
  final String title;
  final int? correspondent;
  final int? documentType;
  final int? storagePath;
  final List<int> tags;
  final DateTime? created;
  final DateTime? added;
  final DateTime? modified;
  final int? asn;
  final String? originalFileName;
  final String? archivedFileName;
  final String? mimeType;
  final int? pageCount;
  final int notesCount;
  final String content;
  final List<CustomFieldValue> customFields;

  /// Treffer-Ausschnitt der Volltextsuche (HTML mit <span class="match">).
  final String? highlights;

  /// Versionen (Paperless ≥ 3.0), neueste zuerst. Leer bei älteren Servern.
  final List<DocVersion> versions;

  /// Im Papierkorb seit …
  final DateTime? deletedAt;
  final int? owner;

  const Document({
    required this.id,
    required this.title,
    this.correspondent,
    this.documentType,
    this.storagePath,
    this.tags = const [],
    this.created,
    this.added,
    this.modified,
    this.asn,
    this.originalFileName,
    this.archivedFileName,
    this.mimeType,
    this.pageCount,
    this.notesCount = 0,
    this.content = '',
    this.customFields = const [],
    this.highlights,
    this.versions = const [],
    this.deletedAt,
    this.owner,
  });

  bool get isPdfPreview =>
      archivedFileName != null || (mimeType ?? '') == 'application/pdf';
  bool get isImage => (mimeType ?? '').startsWith('image/');

  factory Document.fromJson(Map<String, dynamic> j) {
    final notes = j['notes'];
    final hit = j['__search_hit__'];
    return Document(
      id: j['id'] as int,
      title: (j['title'] ?? '') as String,
      correspondent: _int(j['correspondent']),
      documentType: _int(j['document_type']),
      storagePath: _int(j['storage_path']),
      tags: ((j['tags'] as List?) ?? const [])
          .map(_int)
          .whereType<int>()
          .toList(),
      created: _day(j['created']),
      added: _date(j['added']),
      modified: _date(j['modified']),
      asn: _int(j['archive_serial_number']),
      originalFileName: j['original_file_name'] as String?,
      archivedFileName: j['archived_file_name'] as String?,
      mimeType: j['mime_type'] as String?,
      pageCount: _int(j['page_count']),
      notesCount: notes is List ? notes.length : (_int(notes) ?? 0),
      content: (j['content'] ?? '') as String,
      customFields: ((j['custom_fields'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CustomFieldValue.fromJson)
          .toList(),
      highlights: hit is Map ? hit['highlights'] as String? : null,
      versions: ((j['versions'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(DocVersion.fromJson)
          .toList(),
      deletedAt: _date(j['deleted_at']),
      owner: _int(j['owner']),
    );
  }
}

/// Eine Version eines Dokuments (Paperless ≥ 3.0).
class DocVersion {
  final int id;
  final DateTime? added;
  final String? label;
  final String? checksum;
  final bool isRoot;
  const DocVersion({
    required this.id,
    this.added,
    this.label,
    this.checksum,
    this.isRoot = false,
  });

  factory DocVersion.fromJson(Map<String, dynamic> j) => DocVersion(
    id: j['id'] as int,
    added: _date(j['added']),
    label: (j['version_label'] as String?)?.trim().isEmpty ?? true
        ? null
        : j['version_label'] as String,
    checksum: j['checksum'] as String?,
    isRoot: j['is_root'] == true,
  );
}

/// Eintrag im Änderungsverlauf (/documents/{id}/history/).
class HistoryEntry {
  final int id;
  final DateTime? timestamp;

  /// create, update, delete
  final String action;

  /// Feld → [alt, neu] (oder bei Beziehungen {type, operation, objects}).
  final Map<String, dynamic> changes;
  final String? actor;

  const HistoryEntry({
    required this.id,
    this.timestamp,
    required this.action,
    this.changes = const {},
    this.actor,
  });

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
    id: _int(j['id']) ?? 0,
    timestamp: _date(j['timestamp']),
    action: '${j['action'] ?? ''}',
    changes: j['changes'] is Map
        ? Map<String, dynamic>.from(j['changes'] as Map)
        : const {},
    actor: j['actor'] is Map ? j['actor']['username'] as String? : null,
  );
}

/// Technische Angaben (/documents/{id}/metadata/).
class DocMetadata {
  final String? originalChecksum;
  final int? originalSize;
  final String? originalMimeType;
  final String? mediaFilename;
  final bool hasArchiveVersion;
  final String? archiveChecksum;
  final int? archiveSize;
  final String? archiveMediaFilename;
  final String? lang;
  final List<({String key, String value})> originalMetadata;

  const DocMetadata({
    this.originalChecksum,
    this.originalSize,
    this.originalMimeType,
    this.mediaFilename,
    this.hasArchiveVersion = false,
    this.archiveChecksum,
    this.archiveSize,
    this.archiveMediaFilename,
    this.lang,
    this.originalMetadata = const [],
  });

  factory DocMetadata.fromJson(Map<String, dynamic> j) => DocMetadata(
    originalChecksum: j['original_checksum'] as String?,
    originalSize: _int(j['original_size']),
    originalMimeType: j['original_mime_type'] as String?,
    mediaFilename: j['media_filename'] as String?,
    hasArchiveVersion: j['has_archive_version'] == true,
    archiveChecksum: j['archive_checksum'] as String?,
    archiveSize: _int(j['archive_size']),
    archiveMediaFilename: j['archive_media_filename'] as String?,
    lang: j['lang'] as String?,
    originalMetadata: ((j['original_metadata'] as List?) ?? const [])
        .whereType<Map>()
        .map(
          (e) => (
            key: [
              e['prefix'],
              e['key'],
            ].whereType<String>().where((x) => x.isNotEmpty).join(':'),
            value: '${e['value'] ?? ''}',
          ),
        )
        .where((e) => e.key.isNotEmpty)
        .toList(),
  );
}

class Note {
  final int id;
  final String text;
  final DateTime? created;
  final String? user;

  const Note({required this.id, required this.text, this.created, this.user});

  factory Note.fromJson(Map<String, dynamic> j) {
    final u = j['user'];
    String? user;
    if (u is Map) {
      final full = [
        u['first_name'],
        u['last_name'],
      ].whereType<String>().where((s) => s.isNotEmpty).join(' ');
      user = full.isNotEmpty ? full : u['username'] as String?;
    }
    return Note(
      id: j['id'] as int,
      text: (j['note'] ?? '') as String,
      created: _date(j['created']),
      user: user,
    );
  }
}

class Suggestions {
  final List<int> tags;
  final List<int> correspondents;
  final List<int> documentTypes;
  final List<int> storagePaths;
  final List<DateTime> dates;

  const Suggestions({
    this.tags = const [],
    this.correspondents = const [],
    this.documentTypes = const [],
    this.storagePaths = const [],
    this.dates = const [],
  });

  static List<int> _ids(dynamic v) =>
      ((v as List?) ?? const []).map(_int).whereType<int>().toList();

  factory Suggestions.fromJson(Map<String, dynamic> j) => Suggestions(
    tags: _ids(j['tags']),
    correspondents: _ids(j['correspondents']),
    documentTypes: _ids(j['document_types']),
    storagePaths: _ids(j['storage_paths']),
    dates: ((j['dates'] as List?) ?? const [])
        .map(_day)
        .whereType<DateTime>()
        .toList(),
  );
}

enum TaskState { pending, started, success, failure, unknown }

class TaskStatus {
  final TaskState state;
  final String? result;
  final int? documentId;

  const TaskStatus(this.state, this.result, this.documentId);

  factory TaskStatus.fromJson(Map<String, dynamic> j) {
    final s = '${j['status'] ?? ''}'.toUpperCase();
    final state = switch (s) {
      'PENDING' => TaskState.pending,
      'STARTED' => TaskState.started,
      'SUCCESS' => TaskState.success,
      'FAILURE' => TaskState.failure,
      _ => TaskState.unknown,
    };
    return TaskStatus(
      state,
      j['result'] as String?,
      _int(j['related_document']),
    );
  }
}

class PageResult<T> {
  final int count;
  final bool hasMore;
  final List<T> results;
  const PageResult(this.count, this.hasMore, this.results);
}

class ServerInfo {
  final String version;
  final int apiVersion;
  final String? username;
  final int? userId;

  /// Paperless-KI (ab Paperless-ngx 3.0) auf dem Server eingeschaltet.
  final bool aiEnabled;

  /// Superuser – sieht die Administration.
  final bool isAdmin;
  const ServerInfo(
    this.version,
    this.apiVersion,
    this.username, {
    this.aiEnabled = false,
    this.userId,
    this.isAdmin = false,
  });
}

/// Quelle einer Chat-Antwort (Dokument, auf das sich die KI stützt).
class ChatReference {
  final int id;
  final String title;
  const ChatReference(this.id, this.title);

  factory ChatReference.fromJson(Map<String, dynamic> j) =>
      ChatReference(_int(j['id']) ?? 0, '${j['title'] ?? ''}');
}

/// Ein Stück der gestreamten Chat-Antwort: Text (bisher gesamt) und – am
/// Ende – die Quellen.
class ChatChunk {
  final String text;
  final List<ChatReference>? references;
  final bool done;
  const ChatChunk(this.text, {this.references, this.done = false});
}

/// KI-Vorschläge (/api/documents/{id}/ai_suggestions/): IDs vorhandener
/// Objekte plus Namen, die es noch nicht gibt.
class AiSuggestions {
  final String? title;
  final List<int> tags;
  final List<String> newTags;
  final List<int> correspondents;
  final List<String> newCorrespondents;
  final List<int> documentTypes;
  final List<String> newDocumentTypes;
  final List<int> storagePaths;
  final List<DateTime> dates;

  const AiSuggestions({
    this.title,
    this.tags = const [],
    this.newTags = const [],
    this.correspondents = const [],
    this.newCorrespondents = const [],
    this.documentTypes = const [],
    this.newDocumentTypes = const [],
    this.storagePaths = const [],
    this.dates = const [],
  });

  static List<String> _names(dynamic v) => ((v as List?) ?? const [])
      .map((e) => '$e'.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  factory AiSuggestions.fromJson(Map<String, dynamic> j) => AiSuggestions(
    title: (j['title'] as String?)?.trim().isEmpty ?? true
        ? null
        : (j['title'] as String).trim(),
    tags: Suggestions._ids(j['tags']),
    newTags: _names(j['suggested_tags']),
    correspondents: Suggestions._ids(j['correspondents']),
    newCorrespondents: _names(j['suggested_correspondents']),
    documentTypes: Suggestions._ids(j['document_types']),
    newDocumentTypes: _names(j['suggested_document_types']),
    storagePaths: Suggestions._ids(j['storage_paths']),
    dates: ((j['dates'] as List?) ?? const [])
        .map(_day)
        .whereType<DateTime>()
        .toList(),
  );
}

/// Treffer der globalen Suche (/api/search/).
class GlobalSearchResult {
  final List<Document> documents;
  final List<Tag> tags;
  final List<NamedObject> correspondents;
  final List<NamedObject> documentTypes;
  final List<NamedObject> storagePaths;

  /// Weitere Treffer: (Gruppe, id, Name) – saved_views, users, groups,
  /// custom_fields, mail_accounts, mail_rules, workflows.
  final List<({String group, int id, String name})> others;

  const GlobalSearchResult({
    this.others = const [],
    this.documents = const [],
    this.tags = const [],
    this.correspondents = const [],
    this.documentTypes = const [],
    this.storagePaths = const [],
  });
}

/// Kennzahlen (/api/statistics/).
class Statistics {
  final int documentsTotal;
  final int documentsInbox;
  final int characterCount;
  final int tagCount;
  final int correspondentCount;
  final int documentTypeCount;
  final int storagePathCount;
  final int? currentAsn;
  final List<({String mimeType, int count})> fileTypes;

  const Statistics({
    this.documentsTotal = 0,
    this.documentsInbox = 0,
    this.characterCount = 0,
    this.tagCount = 0,
    this.correspondentCount = 0,
    this.documentTypeCount = 0,
    this.storagePathCount = 0,
    this.currentAsn,
    this.fileTypes = const [],
  });

  factory Statistics.fromJson(Map<String, dynamic> j) => Statistics(
    documentsTotal: _int(j['documents_total']) ?? 0,
    documentsInbox: _int(j['documents_inbox']) ?? 0,
    characterCount: _int(j['character_count']) ?? 0,
    tagCount: _int(j['tag_count']) ?? 0,
    correspondentCount: _int(j['correspondent_count']) ?? 0,
    documentTypeCount: _int(j['document_type_count']) ?? 0,
    storagePathCount: _int(j['storage_path_count']) ?? 0,
    currentAsn: _int(j['current_asn']),
    fileTypes: ((j['document_file_type_counts'] as List?) ?? const [])
        .whereType<Map>()
        .map(
          (e) => (
            mimeType: '${e['mime_type'] ?? ''}',
            count: _int(e['mime_type_count']) ?? 0,
          ),
        )
        .toList(),
  );
}

/// Freigabelink (/api/share_links/).
class ShareLink {
  final int id;
  final String slug;
  final DateTime? created;
  final DateTime? expiration;

  /// archive oder original
  final String fileVersion;
  const ShareLink({
    required this.id,
    required this.slug,
    this.created,
    this.expiration,
    this.fileVersion = 'archive',
  });

  bool get expired =>
      expiration != null && expiration!.isBefore(DateTime.now());

  factory ShareLink.fromJson(Map<String, dynamic> j) => ShareLink(
    id: j['id'] as int,
    slug: '${j['slug'] ?? ''}',
    created: _date(j['created']),
    expiration: _date(j['expiration']),
    fileVersion: '${j['file_version'] ?? 'archive'}',
  );
}

class User {
  final int id;
  final String username;
  final String fullName;
  const User(this.id, this.username, this.fullName);
  String get label => fullName.isEmpty ? username : '$fullName ($username)';

  factory User.fromJson(Map<String, dynamic> j) => User(
    j['id'] as int,
    '${j['username'] ?? ''}',
    [
      j['first_name'],
      j['last_name'],
    ].whereType<String>().where((s) => s.isNotEmpty).join(' '),
  );
}

class Group {
  final int id;
  final String name;
  const Group(this.id, this.name);
  factory Group.fromJson(Map<String, dynamic> j) =>
      Group(j['id'] as int, '${j['name'] ?? ''}');
}

/// Besitzer und Rechte eines Dokuments.
class DocPermissions {
  final int? owner;
  final List<int> viewUsers, viewGroups, changeUsers, changeGroups;
  final bool userCanChange;
  const DocPermissions({
    this.owner,
    this.viewUsers = const [],
    this.viewGroups = const [],
    this.changeUsers = const [],
    this.changeGroups = const [],
    this.userCanChange = true,
  });

  static List<int> _ids(dynamic m, String k) => m is Map
      ? ((m[k] as List?) ?? const []).map(_int).whereType<int>().toList()
      : const [];

  factory DocPermissions.fromJson(Map<String, dynamic> j) {
    final p = j['permissions'];
    final view = p is Map ? p['view'] : null;
    final change = p is Map ? p['change'] : null;
    return DocPermissions(
      owner: _int(j['owner']),
      viewUsers: _ids(view, 'users'),
      viewGroups: _ids(view, 'groups'),
      changeUsers: _ids(change, 'users'),
      changeGroups: _ids(change, 'groups'),
      userCanChange: j['user_can_change'] != false,
    );
  }

  Map<String, dynamic> toSetPermissions() => {
    'view': {'users': viewUsers, 'groups': viewGroups},
    'change': {'users': changeUsers, 'groups': changeGroups},
  };
}

/// Hintergrundaufgabe (/api/tasks/).
class PaperlessTask {
  final int id;
  final String taskId;
  final String? fileName;
  final String? name;
  final String type;
  final TaskState state;
  final String? result;
  final DateTime? created;
  final DateTime? done;
  final bool acknowledged;
  final int? documentId;

  const PaperlessTask({
    required this.id,
    required this.taskId,
    this.fileName,
    this.name,
    this.type = '',
    required this.state,
    this.result,
    this.created,
    this.done,
    this.acknowledged = false,
    this.documentId,
  });

  factory PaperlessTask.fromJson(Map<String, dynamic> j) => PaperlessTask(
    id: _int(j['id']) ?? 0,
    taskId: '${j['task_id'] ?? ''}',
    fileName: j['task_file_name'] as String?,
    name: j['task_name'] as String?,
    type: '${j['type'] ?? ''}',
    state: TaskStatus.fromJson(j).state,
    result: j['result']?.toString(),
    created: _date(j['date_created']),
    done: _date(j['date_done']),
    acknowledged: j['acknowledged'] == true,
    documentId: _int(j['related_document']),
  );
}
