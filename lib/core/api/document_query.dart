import 'models.dart';

/// Sortierung der Dokumentliste (Feldname der API, ohne Vorzeichen).
enum SortField {
  created('created'),
  added('added'),
  modified('modified'),
  title('title'),
  correspondent('correspondent__name'),
  asn('archive_serial_number');

  final String api;
  const SortField(this.api);

  static SortField fromApi(String? s) =>
      SortField.values.firstWhere((f) => f.api == s, orElse: () => created);
}

/// Was in der Dokumentliste angezeigt wird: Grundfilter aus der Seitenleiste
/// (bzw. gespeicherten Ansicht) plus Suchtext und Sortierung.
class DocumentQuery {
  /// Fertige Filter-Parameter (aus Seitenleiste oder gespeicherter Ansicht).
  final Map<String, String> baseParams;
  final String search;
  final SortField sort;
  final bool descending;

  const DocumentQuery({
    this.baseParams = const {},
    this.search = '',
    this.sort = SortField.created,
    this.descending = true,
  });

  DocumentQuery copyWith({
    Map<String, String>? baseParams,
    String? search,
    SortField? sort,
    bool? descending,
  }) => DocumentQuery(
    baseParams: baseParams ?? this.baseParams,
    search: search ?? this.search,
    sort: sort ?? this.sort,
    descending: descending ?? this.descending,
  );

  Map<String, String> toParams() {
    final p = <String, String>{...baseParams};
    final q = search.trim();
    if (q.isNotEmpty) {
      // Volltextsuche (Whoosh): Treffer sind nach Relevanz sortiert, deshalb
      // dann keine eigene Sortierung.
      p['query'] = q;
    } else {
      p['ordering'] = '${descending ? '-' : ''}${sort.api}';
    }
    return p;
  }

  @override
  bool operator ==(Object other) =>
      other is DocumentQuery &&
      other.search == search &&
      other.sort == sort &&
      other.descending == descending &&
      _mapEquals(other.baseParams, baseParams);

  @override
  int get hashCode => Object.hash(
    search,
    sort,
    descending,
    Object.hashAllUnordered(
      baseParams.entries.map((e) => '${e.key}=${e.value}'),
    ),
  );

  static bool _mapEquals(Map<String, String> a, Map<String, String> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }
}

/// Übersetzt die Filterregeln einer gespeicherten Ansicht in Parameter der
/// Dokument-API – wie die Weboberfläche von Paperless-ngx
/// (src-ui/src/app/data/filter-rule-type.ts). Unbekannte Regeln werden
/// ignoriert.
Map<String, String> savedViewParams(List<FilterRule> rules) {
  // Parameter mit Listenwerten (… __in / __all / __none) werden gesammelt
  // und mit Komma verbunden.
  final multi = <String, List<String>>{};
  final single = <String, String>{};

  void add(String key, String? value, {bool list = false}) {
    if (value == null) return;
    if (list) {
      multi.putIfAbsent(key, () => []).add(value);
    } else {
      single[key] = value;
    }
  }

  for (final r in rules) {
    final v = r.value;
    switch (r.type) {
      case 0:
        add('title__icontains', v);
      case 1:
        add('content__icontains', v);
      case 2:
        add('archive_serial_number', v);
      case 3:
        v == null
            ? add('correspondent__isnull', '1')
            : add('correspondent__id', v);
      case 4:
        v == null
            ? add('document_type__isnull', '1')
            : add('document_type__id', v);
      case 5:
        add('is_in_inbox', v ?? '1');
      case 6:
        add('tags__id__all', v, list: true);
      case 7:
        add('is_tagged', v ?? '1');
      case 8:
        add('created__date__lt', v);
      case 9:
        add('created__date__gt', v);
      case 10:
        add('created__year', v);
      case 11:
        add('created__month', v);
      case 12:
        add('created__day', v);
      case 13:
        add('added__date__lt', v);
      case 14:
        add('added__date__gt', v);
      case 15:
        add('modified__date__lt', v);
      case 16:
        add('modified__date__gt', v);
      case 17:
        add('tags__id__none', v, list: true);
      case 18:
        add('archive_serial_number__isnull', v ?? '1');
      case 19:
        add('title_content', v);
      case 20:
        add('query', v);
      case 21:
        add('more_like_id', v);
      case 22:
        add('tags__id__in', v, list: true);
      case 23:
        add('archive_serial_number__gt', v);
      case 24:
        add('archive_serial_number__lt', v);
      case 25:
        v == null
            ? add('storage_path__isnull', '1')
            : add('storage_path__id', v);
      case 26:
        add('correspondent__id__in', v, list: true);
      case 27:
        add('correspondent__id__none', v, list: true);
      case 28:
        add('document_type__id__in', v, list: true);
      case 29:
        add('document_type__id__none', v, list: true);
      case 30:
        add('storage_path__id__in', v, list: true);
      case 31:
        add('storage_path__id__none', v, list: true);
      case 32:
        add('owner__id', v);
      case 33:
        add('owner__id__in', v, list: true);
      case 34:
        add('owner__isnull', v ?? '1');
      case 35:
        add('owner__id__none', v, list: true);
      case 36:
        add('custom_fields__icontains', v);
      case 37:
        add('shared_by__id', v);
      case 38:
        add('custom_fields__id__all', v, list: true);
      case 39:
        add('custom_fields__id__in', v, list: true);
      case 40:
        add('custom_fields__id__none', v, list: true);
      case 41:
        add('has_custom_fields', v ?? '1');
      case 42:
        add('custom_field_query', v);
      case 43:
        add('created__date__lte', v);
      case 44:
        add('created__date__gte', v);
      case 45:
        add('added__date__lte', v);
      case 46:
        add('added__date__gte', v);
      case 47:
        add('mime_type', v);
      case 48:
        add('title_search', v);
      case 49:
        add('text', v);
      case 50:
        add('has_duplicates', v ?? '1');
      default:
        break;
    }
  }
  return {...single, for (final e in multi.entries) e.key: e.value.join(',')};
}

// ---------------------------------------------------------------------------
// Filterregeln bearbeiten (Typen wie src-ui/src/app/data/filter-rule-type.ts)
// ---------------------------------------------------------------------------

abstract final class Rule {
  static const titleContains = 0;
  static const contentContains = 1;
  static const asn = 2;
  static const correspondent = 3;
  static const documentType = 4;
  static const inInbox = 5;
  static const tagsAll = 6;
  static const isTagged = 7;
  static const createdBefore = 8;
  static const createdAfter = 9;
  static const addedBefore = 13;
  static const addedAfter = 14;
  static const tagsNone = 17;
  static const asnIsNull = 18;
  static const titleContent = 19;
  static const fulltext = 20;
  static const moreLike = 21;
  static const tagsAny = 22;
  static const storagePath = 25;
  static const correspondentAny = 26;
  static const correspondentNone = 27;
  static const documentTypeAny = 28;
  static const documentTypeNone = 29;
  static const storagePathAny = 30;
  static const storagePathNone = 31;
  static const owner = 32;
  static const ownerIsNull = 34;
  static const customFieldQuery = 42;
  static const createdTo = 43;
  static const createdFrom = 44;
  static const addedTo = 45;
  static const addedFrom = 46;
  static const simpleTitle = 48;
  static const simpleText = 49;

  /// Regeln mit einer Liste von IDs (eine Regel je ID).
  static const idLists = {
    tagsAll,
    tagsAny,
    tagsNone,
    correspondentAny,
    correspondentNone,
    documentTypeAny,
    documentTypeNone,
    storagePathAny,
    storagePathNone,
  };
}

extension FilterRuleList on List<FilterRule> {
  List<int> ids(int type) => [
    for (final r in this)
      if (r.type == type && r.value != null) ?int.tryParse(r.value!),
  ];

  String? value(int type) => where((r) => r.type == type).firstOrNull?.value;
  bool has(int type) => any((r) => r.type == type);

  List<FilterRule> without(Iterable<int> types) {
    final t = types.toSet();
    return where((r) => !t.contains(r.type)).toList();
  }

  List<FilterRule> withIds(int type, Iterable<int> ids) => [
    ...without([type]),
    for (final id in ids) FilterRule(type, '$id'),
  ];

  List<FilterRule> withValue(int type, String? value) => [
    ...without([type]),
    if (value != null) FilterRule(type, value),
  ];

  /// Gleiche Regeln, Reihenfolge egal.
  bool sameAs(List<FilterRule> other) {
    if (length != other.length) return false;
    final a = map((r) => '${r.type}=${r.value}').toList()..sort();
    final b = other.map((r) => '${r.type}=${r.value}').toList()..sort();
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// „Erstellt ab“ als Regel „nach dem Vortag“ – das verstehen auch ältere
/// Paperless-Versionen (die von/bis-Regeln gibt es erst seit 2.16).
String dayBefore(DateTime d) => formatDay(d.subtract(const Duration(days: 1)));
String dayAfter(DateTime d) => formatDay(d.add(const Duration(days: 1)));
String formatDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime? parseDay(String? v) =>
    v == null || v.length < 10 ? null : DateTime.tryParse(v.substring(0, 10));
