import 'package:paperless_desk/core/api/document_query.dart';
import 'package:paperless_desk/core/api/models.dart';
import 'package:flutter/services.dart';
import 'package:paperless_desk/core/api/paperless_client.dart';
import 'package:paperless_desk/core/state/shortcuts.dart';
import 'package:paperless_desk/core/update/updater.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizeServerUrl', () {
    test('ergänzt https und entfernt /api und Schrägstriche', () {
      expect(normalizeServerUrl(' paperless.local/ '), 'https://paperless.local');
      expect(normalizeServerUrl('http://nas:8000/api/'), 'http://nas:8000');
      expect(normalizeServerUrl('https://x.de/paperless/'), 'https://x.de/paperless');
      expect(normalizeServerUrl(''), '');
    });
  });

  group('savedViewParams', () {
    test('Listenregeln werden mit Komma verbunden', () {
      final p = savedViewParams(const [
        FilterRule(6, '2'),
        FilterRule(6, '5'),
        FilterRule(17, '1'),
        FilterRule(3, null),
        FilterRule(20, 'strom'),
        FilterRule(999, 'x'),
      ]);
      expect(p['tags__id__all'], '2,5');
      expect(p['tags__id__none'], '1');
      expect(p['correspondent__isnull'], '1');
      expect(p['query'], 'strom');
      expect(p.length, 4);
    });
  });

  group('DocumentQuery', () {
    test('Sortierung nur ohne Suchtext', () {
      const q = DocumentQuery(baseParams: {'is_in_inbox': 'true'});
      expect(q.toParams()['ordering'], '-created');
      final s = q.copyWith(search: 'rechnung').toParams();
      expect(s['query'], 'rechnung');
      expect(s.containsKey('ordering'), isFalse);
    });

    test('Gleichheit berücksichtigt Parameter', () {
      expect(const DocumentQuery(baseParams: {'a': '1'}),
          const DocumentQuery(baseParams: {'a': '1'}));
      expect(const DocumentQuery(baseParams: {'a': '1'}) == const DocumentQuery(baseParams: {'a': '2'}),
          isFalse);
    });
  });

  group('Modelle', () {
    test('Dokument: Datum ohne Zeitzonenverschiebung, Notizen als Liste oder Zahl', () {
      final d = Document.fromJson({
        'id': 3,
        'title': 'T',
        'created': '2026-03-01T00:00:00+01:00',
        'tags': [1, '2'],
        'notes': [{}, {}],
        '__search_hit__': {'highlights': '<span>x</span>'},
      });
      expect(d.created, DateTime(2026, 3, 1));
      expect(d.tags, [1, 2]);
      expect(d.notesCount, 2);
      expect(d.highlights, '<span>x</span>');
      expect(Document.fromJson({'id': 1, 'notes': 4}).notesCount, 4);
    });

    test('Farben', () {
      expect(parseHexColor('#fff').toARGB32(), 0xFFFFFFFF);
      expect(parseHexColor('#a6cee3').toARGB32(), 0xFFA6CEE3);
      expect(parseHexColor('kaputt').toARGB32(), 0xFF9E9E9E);
    });

    test('Task-Status', () {
      final t = TaskStatus.fromJson({'status': 'SUCCESS', 'related_document': '12'});
      expect(t.state, TaskState.success);
      expect(t.documentId, 12);
    });
  });

  group('Updater', () {
    test('Versionsvergleich', () {
      expect(isNewer('v1.2.0', '1.1.9'), isTrue);
      expect(isNewer('1.2', '1.2.0'), isFalse);
      expect(isNewer('v2.0.0', '10.0.0'), isFalse);
      expect(isNewer('', '1.0.0'), isFalse);
    });
  });

  group('KI-Chat', () {
    test('Antwort und Quellen trennen', () {
      final r = PaperlessClient.parseChatResponse(
          'Hallo **Welt**${PaperlessClient.chatMetadataDelimiter}{"references":[{"id":3,"title":"Rechnung"}]}');
      expect(r.text, 'Hallo **Welt**');
      expect(r.done, isTrue);
      expect(r.references!.single.id, 3);
      expect(r.references!.single.title, 'Rechnung');
    });

    test('ältere Server ohne Anhang', () {
      final r = PaperlessClient.parseChatResponse('Nur Text');
      expect(r.text, 'Nur Text');
      expect(r.references, isNull);
    });

    test('KI-Vorschläge', () {
      final a = AiSuggestions.fromJson({
        'title': ' Neuer Titel ',
        'tags': [1, 2],
        'suggested_tags': ['Energie', ''],
        'correspondents': [],
        'suggested_correspondents': ['Stadtwerke'],
        'dates': ['2026-12-04'],
      });
      expect(a.title, 'Neuer Titel');
      expect(a.tags, [1, 2]);
      expect(a.newTags, ['Energie']);
      expect(a.newCorrespondents, ['Stadtwerke']);
      expect(a.dates.single, DateTime(2026, 12, 4));
    });
  });

  group('Filterregeln', () {
    test('IDs setzen und lesen', () {
      var r = <FilterRule>[const FilterRule(Rule.inInbox, 'true')];
      r = r.withIds(Rule.tagsAll, [3, 4]);
      expect(r.ids(Rule.tagsAll), [3, 4]);
      expect(savedViewParams(r), {'is_in_inbox': 'true', 'tags__id__all': '3,4'});
      r = r.without([Rule.tagsAll]);
      expect(r, [const FilterRule(Rule.inInbox, 'true')]);
    });

    test('Vergleich ohne Reihenfolge', () {
      const a = [FilterRule(6, '1'), FilterRule(6, '2')];
      const b = [FilterRule(6, '2'), FilterRule(6, '1')];
      expect(a.sameAs(b), isTrue);
      expect(a.sameAs(const [FilterRule(6, '1')]), isFalse);
    });

    test('Zeitraum für alle Versionen', () {
      expect(dayBefore(DateTime(2026, 3, 1)), '2026-02-28');
      expect(dayAfter(DateTime(2026, 12, 31)), '2027-01-01');
      expect(savedViewParams(const [FilterRule(44, '2026-01-01'), FilterRule(42, '[1,"exists",true]')]),
          {'created__date__gte': '2026-01-01', 'custom_field_query': '[1,"exists",true]'});
    });

    test('Zuordnung und Versionen', () {
      final t = Tag.fromJson({'id': 1, 'name': 'A', 'color': '#ff0000', 'matching_algorithm': 4, 'match': 'x.*', 'is_insensitive': false});
      expect(t.rule.algorithm, MatchAlgorithm.regex);
      expect(t.rule.insensitive, isFalse);
      expect(colorToHex(t.color), '#ff0000');
      final d = Document.fromJson({'id': 1, 'versions': [{'id': 9, 'version_label': ' ', 'is_root': true}]});
      expect(d.versions.single.isRoot, isTrue);
      expect(d.versions.single.label, isNull);
    });
  });

  group('Server-Modelle', () {
    test('Statistik mit Dateitypen', () {
      final st = Statistics.fromJson({
        'documents_total': 12,
        'documents_inbox': 3,
        'document_file_type_counts': [
          {'mime_type': 'application/pdf', 'mime_type_count': 11},
          {'mime_type': 'image/png', 'mime_type_count': 1},
        ],
        'current_asn': null,
      });
      expect(st.documentsTotal, 12);
      expect(st.fileTypes.first.count, 11);
      expect(st.currentAsn, isNull);
    });

    test('Berechtigungen hin und zurück', () {
      final p = DocPermissions.fromJson({
        'owner': 1,
        'user_can_change': true,
        'permissions': {
          'view': {'users': [2], 'groups': []},
          'change': {'users': [], 'groups': [1]},
        },
      });
      expect(p.viewUsers, [2]);
      expect(p.changeGroups, [1]);
      expect(p.toSetPermissions()['view'], {'users': [2], 'groups': []});
    });

    test('Aufgabe (API v9) und Freigabelink', () {
      final t = PaperlessTask.fromJson({
        'id': 2,
        'task_id': 'abc',
        'task_file_name': 'x.pdf',
        'status': 'FAILURE',
        'result': 'kaputt',
        'acknowledged': false,
        'related_document': null,
      });
      expect(t.state, TaskState.failure);
      expect(t.fileName, 'x.pdf');
      final l = ShareLink.fromJson({'id': 1, 'slug': 'abc', 'expiration': '2000-01-01T00:00:00Z'});
      expect(l.expired, isTrue);
      expect(l.fileVersion, 'archive');
    });
  });

  group('Tastenkürzel', () {
    test('Kombination speichern und lesen', () {
      const c = KeyCombo(LogicalKeyboardKey.keyE, primary: true, shift: true);
      expect(KeyCombo.decode(c.encode()), c);
      expect(KeyCombo.decode('kaputt'), isNull);
    });
    test('Standardbelegung ohne doppelte Kürzel', () {
      final d = defaultShortcuts();
      expect(d.length, ShortcutAction.values.length);
      expect(d.values.toSet().length, d.length);
    });
  });
}
