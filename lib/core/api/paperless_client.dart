import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'document_query.dart';
import 'models.dart';

enum ApiErrorKind {
  unreachable,
  unauthorized,
  forbidden,
  notFound,
  notPaperless,
  certificate,
  timeout,
  server,
  aiDisabled,
  other,
}

class ApiException implements Exception {
  final ApiErrorKind kind;
  final String detail;
  final int? statusCode;
  const ApiException(this.kind, [this.detail = '', this.statusCode]);

  @override
  String toString() => 'ApiException($kind, $statusCode, $detail)';

  static ApiException from(Object e) {
    if (e is ApiException) return e;
    if (e is DioException) {
      final code = e.response?.statusCode;
      final body = e.response?.data;
      String detail = '';
      if (body is Map) {
        // Paperless liefert Fehler als {"detail": "..."} oder Feldfehler
        // {"title": ["..."]}.
        detail =
            body['detail']?.toString() ??
            body.entries
                .map(
                  (x) =>
                      '${x.key}: ${x.value is List ? (x.value as List).join(' ') : x.value}',
                )
                .join('\n');
      } else if (body is String && body.length < 300) {
        detail = body;
      } else if (body is List) {
        detail = body.join('\n');
      }
      if (e.type == DioExceptionType.badCertificate ||
          e.error is HandshakeException) {
        return ApiException(ApiErrorKind.certificate, '${e.error ?? ''}');
      }
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.sendTimeout:
          return const ApiException(ApiErrorKind.timeout);
        case DioExceptionType.connectionError:
          return ApiException(
            ApiErrorKind.unreachable,
            '${e.error ?? e.message ?? ''}',
          );
        default:
          break;
      }
      if (code == 401)
        return ApiException(ApiErrorKind.unauthorized, detail, code);
      if (code == 403)
        return ApiException(ApiErrorKind.forbidden, detail, code);
      if (code == 404) return ApiException(ApiErrorKind.notFound, detail, code);
      if (code == 400 && detail.contains('AI is required')) {
        return ApiException(ApiErrorKind.aiDisabled, '', code);
      }
      if (code != null && code >= 500) {
        return ApiException(ApiErrorKind.server, detail, code);
      }
      return ApiException(
        ApiErrorKind.other,
        detail.isNotEmpty ? detail : (e.message ?? '$e'),
        code,
      );
    }
    if (e is SocketException) {
      return ApiException(ApiErrorKind.unreachable, e.message);
    }
    return ApiException(ApiErrorKind.other, '$e');
  }
}

/// Optionale Angaben beim Hochladen.
class UploadMeta {
  final String? title;
  final DateTime? created;
  final int? correspondent;
  final int? documentType;
  final int? storagePath;
  final List<int> tags;
  final int? asn;

  const UploadMeta({
    this.title,
    this.created,
    this.correspondent,
    this.documentType,
    this.storagePath,
    this.tags = const [],
    this.asn,
  });

  bool get isEmpty =>
      (title == null || title!.isEmpty) &&
      created == null &&
      correspondent == null &&
      documentType == null &&
      storagePath == null &&
      tags.isEmpty &&
      asn == null;
}

String formatApiDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Server-Adresse vereinheitlichen: Schema ergänzen, Schrägstrich und ein
/// versehentlich angehängtes „/api“ entfernen.
String normalizeServerUrl(String input) {
  var s = input.trim();
  if (s.isEmpty) return s;
  if (!s.startsWith(RegExp(r'https?://', caseSensitive: false))) {
    s = 'https://$s';
  }
  while (s.endsWith('/')) {
    s = s.substring(0, s.length - 1);
  }
  if (s.toLowerCase().endsWith('/api')) s = s.substring(0, s.length - 4);
  while (s.endsWith('/')) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}

/// Höchste API-Version, die diese App kennt. Der Server nennt seine eigene
/// höchste Version im Header `X-Api-Version`; verwendet wird das Minimum.
const int kMaxApiVersion = 9;

class PaperlessClient {
  final String baseUrl;
  final String token;
  final int apiVersion;
  late final Dio _dio;

  PaperlessClient({
    required this.baseUrl,
    required this.token,
    required this.apiVersion,
  }) {
    _dio = Dio(
      BaseOptions(
        baseUrl: '$baseUrl/api',
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 60),
        headers: authHeaders,
      ),
    );
  }

  Map<String, String> get authHeaders => {
    'Authorization': 'Token $token',
    'Accept': 'application/json; version=$apiVersion',
  };

  /// Nur der Token – für Vorschaubilder/PDF (dort darf kein JSON-Accept
  /// mitgeschickt werden).
  Map<String, String> get imageHeaders => {'Authorization': 'Token $token'};

  // -------------------------------------------------------------------------
  // Anmeldung / Verbindung
  // -------------------------------------------------------------------------

  static Dio _bare() => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
    ),
  );

  /// Benutzername + Passwort → API-Token.
  static Future<String> obtainToken(
    String baseUrl,
    String username,
    String password,
  ) async {
    try {
      final r = await _bare().post(
        '$baseUrl/api/token/',
        data: {'username': username, 'password': password},
        options: Options(contentType: Headers.jsonContentType),
      );
      final token = (r.data is Map) ? r.data['token'] as String? : null;
      if (token == null || token.isEmpty) {
        throw const ApiException(ApiErrorKind.notPaperless);
      }
      return token;
    } on DioException catch (e) {
      // /api/token/ antwortet bei falschen Zugangsdaten mit 400.
      if (e.response?.statusCode == 400) {
        throw const ApiException(ApiErrorKind.unauthorized);
      }
      throw ApiException.from(e);
    }
  }

  /// Verbindung prüfen und Server-Version ermitteln. Wirft [ApiException].
  static Future<PaperlessClient> connect(String baseUrl, String token) async {
    try {
      final r = await _bare().get(
        '$baseUrl/api/ui_settings/',
        options: Options(
          headers: {
            'Authorization': 'Token $token',
            'Accept': 'application/json',
          },
        ),
      );
      if (r.data is! Map) throw const ApiException(ApiErrorKind.notPaperless);
      final serverApi = int.tryParse(r.headers.value('x-api-version') ?? '');
      final api = serverApi == null
          ? 3
          : (serverApi < kMaxApiVersion ? serverApi : kMaxApiVersion);
      final client = PaperlessClient(
        baseUrl: baseUrl,
        token: token,
        apiVersion: api,
      );
      client._serverVersion = r.headers.value('x-version') ?? '';
      final user = (r.data as Map)['user'];
      client._username = user is Map ? user['username'] as String? : null;
      client._userId = user is Map ? user['id'] as int? : null;
      client._isAdmin = user is Map && user['is_superuser'] == true;
      final settings = (r.data as Map)['settings'];
      client._aiEnabled = settings is Map && settings['ai_enabled'] == true;
      final theme = settings is Map ? settings['theme'] : null;
      final color = theme is Map ? theme['color'] : null;
      client._themeColor = color is String && color.isNotEmpty ? color : null;
      final logo = settings is Map ? settings['app_logo'] : null;
      client._appLogo = logo is String && logo.isNotEmpty ? logo : null;
      final title = settings is Map ? settings['app_title'] : null;
      client._appTitle = title is String && title.isNotEmpty ? title : null;
      if (settings is Map) {
        for (final k in const ['gmail_oauth_url', 'outlook_oauth_url']) {
          if (settings[k] is String && (settings[k] as String).isNotEmpty) client._oauth[k] = settings[k] as String;
        }
      }
      return client;
    } catch (e) {
      final ex = ApiException.from(e);
      // HTML statt JSON (falsche Adresse, Proxy-Seite …)
      if (ex.kind == ApiErrorKind.notFound) {
        throw ApiException(ApiErrorKind.notPaperless, ex.detail, ex.statusCode);
      }
      throw ex;
    }
  }

  String _serverVersion = '';
  String? _username;
  int? _userId;
  bool _aiEnabled = false;
  bool _isAdmin = false;
  String? _themeColor;
  String? _appLogo;
  String? _appTitle;
  final _oauth = <String, String>{};

  /// OAuth-Start-URLs für Mailkonten (gmail_oauth_url, outlook_oauth_url),
  /// sofern auf dem Server eingerichtet.
  Map<String, String> get oauthUrls => _oauth;

  /// Verarbeitete E-Mails einer Regel.
  Future<List<Map<String, dynamic>>> processedMail(int ruleId) =>
      _all('/processed_mail/', (m) => m, query: 'rule=$ruleId');

  Future<void> deleteProcessedMail(List<int> ids) =>
      _call(() => _dio.post('/processed_mail/bulk_delete/', data: {'mail_ids': ids}));

  /// Eigener Titel aus der Paperless-Konfiguration (null = Standard).
  String? get appTitle => _appTitle;

  /// Pfad des eigenen Logos (z. B. /logo/firma.png) oder null.
  String? get appLogoPath => _appLogo;

  /// Lädt das eigene Logo der Weboberfläche. Liefert (Bytes, istSvg) oder null.
  Future<(Uint8List, bool)?> appLogo() async {
    final path = _appLogo;
    if (path == null) return null;
    final url = path.startsWith('http') ? path : '$baseUrl${path.startsWith('/') ? '' : '/'}$path';
    try {
      final r = await _dio.get<List<int>>(url, options: Options(responseType: ResponseType.bytes));
      final bytes = Uint8List.fromList(r.data ?? const []);
      if (bytes.isEmpty) return null;
      final type = r.headers.value('content-type') ?? '';
      final svg = type.contains('svg') || path.toLowerCase().split('?').first.endsWith('.svg');
      return (bytes, svg);
    } catch (_) {
      return null;
    }
  }

  /// Designfarbe der Paperless-Weboberfläche (#rrggbb) oder null.
  String? get themeColor => _themeColor;
  ServerInfo get info => ServerInfo(
    _serverVersion,
    apiVersion,
    _username,
    aiEnabled: _aiEnabled,
    userId: _userId,
    isAdmin: _isAdmin,
  );

  // -------------------------------------------------------------------------
  // Administration (Workflows, Mail, Benutzer) – Rohdaten, damit Felder, die
  // die App nicht kennt, beim Speichern erhalten bleiben.
  // -------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> rawList(String kind) =>
      _all('/$kind/', (m) => m);

  Future<Map<String, dynamic>> rawSave(
    String kind,
    int? id,
    Map<String, dynamic> data,
  ) => _call(() async {
    final r = id == null
        ? await _dio.post('/$kind/', data: data)
        : await _dio.patch('/$kind/$id/', data: data);
    return Map<String, dynamic>.from(r.data as Map);
  });

  Future<void> rawDelete(String kind, int id) =>
      _call(() => _dio.delete('/$kind/$id/'));

  /// Prüft die Zugangsdaten eines Mail-Kontos (ohne zu speichern).
  Future<void> testMailAccount(Map<String, dynamic> data) => _call(() async {
    final r = await _dio.post('/mail_accounts/test/', data: data);
    if (r.data is Map && (r.data as Map)['success'] != true) {
      throw const ApiException(ApiErrorKind.other, 'Verbindung fehlgeschlagen');
    }
  });

  Future<void> processMailAccount(int id) =>
      _call(() => _dio.post('/mail_accounts/$id/process/'));

  /// Reihenfolge der gespeicherten Ansichten aus den UI-Einstellungen
  /// (gemeinsam mit der Weboberfläche). [where]: 'dashboard' oder 'sidebar'.
  Future<List<int>> viewOrder(String where) => _call(() async {
    final r = await _dio.get('/ui_settings/');
    final sv = ((r.data as Map)['settings'] as Map?)?['saved_views'];
    final list = sv is Map ? sv['${where}_views_sort_order'] : null;
    return [for (final e in (list is List ? list : const [])) if (e is int) e];
  });

  Future<void> setViewOrder(String where, List<int> ids) => _call(() async {
    // POST ersetzt alle Einstellungen – daher zuerst lesen und nur den Schlüssel ändern.
    final r = await _dio.get('/ui_settings/');
    final settings = Map<String, dynamic>.from(((r.data as Map)['settings'] as Map?) ?? const {});
    final sv = Map<String, dynamic>.from((settings['saved_views'] as Map?) ?? const {});
    sv['${where}_views_sort_order'] = ids;
    settings['saved_views'] = sv;
    await _dio.post('/ui_settings/', data: {'settings': settings});
  });

  // -------------------------------------------------------------------------
  // Anwendungskonfiguration (Admin)
  // -------------------------------------------------------------------------

  Future<Map<String, dynamic>> appConfig() => _call(() async {
    final r = await _dio.get('/config/');
    final d = r.data;
    final list = d is List ? d : (d is Map ? (d['results'] as List? ?? const []) : const []);
    if (list.isEmpty) return <String, dynamic>{};
    return Map<String, dynamic>.from(list.first as Map);
  });

  Future<void> saveAppConfig(int id, Map<String, dynamic> data) =>
      _call(() => _dio.patch('/config/$id/', data: data));

  Future<void> uploadAppLogo(int id, String path) => _call(() async {
    final name = path.split(RegExp(r'[/\\]')).last;
    await _dio.patch('/config/$id/',
        data: FormData.fromMap({'app_logo': await MultipartFile.fromFile(path, filename: name)}));
  });

  /// Liest Titel, Logo und Designfarbe aus den UI-Einstellungen neu.
  Future<void> refreshUiSettings() => _call(() async {
    final r = await _dio.get('/ui_settings/');
    final settings = (r.data as Map)['settings'];
    final theme = settings is Map ? settings['theme'] : null;
    final color = theme is Map ? theme['color'] : null;
    _themeColor = color is String && color.isNotEmpty ? color : null;
    final logo = settings is Map ? settings['app_logo'] : null;
    _appLogo = logo is String && logo.isNotEmpty ? logo : null;
    final title = settings is Map ? settings['app_title'] : null;
    _appTitle = title is String && title.isNotEmpty ? title : null;
  });

  // -------------------------------------------------------------------------
  // Profil (ab Paperless-ngx 2.6)
  // -------------------------------------------------------------------------

  Future<Map<String, dynamic>> profile() => _call(() async {
    final r = await _dio.get('/profile/');
    return Map<String, dynamic>.from(r.data as Map);
  });

  Future<void> saveProfile(Map<String, dynamic> data) =>
      _call(() => _dio.patch('/profile/', data: data));

  /// Erzeugt einen neuen API-Token; der alte wird ungültig.
  Future<String> regenerateToken() => _call(() async {
    final r = await _dio.post('/profile/generate_auth_token/');
    final d = r.data;
    if (d is String) return d.replaceAll('"', '').trim();
    if (d is Map && d['token'] is String) return d['token'] as String;
    throw const ApiException(ApiErrorKind.other, 'Kein Token erhalten');
  });

  /// Neue TOTP-Einrichtung: {url, qr_svg, secret}.
  Future<Map<String, dynamic>> totpSetup() => _call(() async {
    final r = await _dio.get('/profile/totp/');
    return Map<String, dynamic>.from(r.data as Map);
  });

  /// Aktiviert TOTP. Liefert die Wiederherstellungscodes.
  Future<List<String>> totpActivate(String secret, String code) => _call(() async {
    final r = await _dio.post('/profile/totp/', data: {'secret': secret, 'code': code});
    final d = r.data;
    if (d is Map && d['success'] == true) {
      return [for (final c in (d['recovery_codes'] as List? ?? const [])) '$c'];
    }
    throw const ApiException(ApiErrorKind.other, 'Code ungültig');
  });

  Future<void> totpDisable() => _call(() => _dio.delete('/profile/totp/'));

  /// Systemzustand (nur Administratoren): Speicher, Datenbank, Index,
  /// Klassifikator, Integritätsprüfung.
  Future<Map<String, dynamic>> systemStatus() => _call(() async {
    final r = await _dio.get('/status/');
    return Map<String, dynamic>.from(r.data as Map);
  });

  /// Wartungsaufgabe starten: check_sanity, index_optimize, train_classifier.
  Future<void> runTask(String name) =>
      _call(() => _dio.post('/tasks/run/', data: {'task_name': name}));

  // -------------------------------------------------------------------------
  // Hilfen
  // -------------------------------------------------------------------------

  Future<T> _call<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// Alle Seiten einer Listen-Ressource laden.
  Future<List<T>> _all<T>(String path, T Function(Map<String, dynamic>) parse, {String? query}) {
    return _call(() async {
      final out = <T>[];
      String? next = '$path?page_size=1000${query == null ? '' : '&$query'}';
      var guard = 0;
      while (next != null && guard++ < 200) {
        final r = await _dio.get(next);
        final data = r.data as Map;
        out.addAll(
          (data['results'] as List).whereType<Map<String, dynamic>>().map(
            parse,
          ),
        );
        final n = data['next'] as String?;
        // „next“ ist eine absolute URL – Dio nimmt sie unverändert, aber der
        // Server kennt evtl. eine andere Basisadresse (Reverse-Proxy). Daher
        // nur den Pfad + Query übernehmen.
        if (n == null) {
          next = null;
        } else {
          final u = Uri.parse(n);
          final p = u.path.replaceFirst(RegExp(r'^.*?/api'), '');
          next = '$p?${u.query}';
        }
      }
      return out;
    });
  }

  // -------------------------------------------------------------------------
  // Stammdaten
  // -------------------------------------------------------------------------

  Future<List<Tag>> tags() => _all('/tags/', Tag.fromJson);
  Future<List<NamedObject>> correspondents() =>
      _all('/correspondents/', NamedObject.fromJson);
  Future<List<NamedObject>> documentTypes() =>
      _all('/document_types/', NamedObject.fromJson);
  Future<List<NamedObject>> storagePaths() =>
      _all('/storage_paths/', NamedObject.fromJson);
  Future<List<CustomField>> customFields() =>
      _all('/custom_fields/', CustomField.fromJson);
  Future<List<SavedView>> savedViews() =>
      _all('/saved_views/', SavedView.fromJson);

  Future<Tag> createTag(String name, {String? color}) => _call(() async {
    final r = await _dio.post(
      '/tags/',
      data: {
        'name': name,
        if (color != null) 'color': color,
        'matching_algorithm': 0,
      },
    );
    return Tag.fromJson(r.data as Map<String, dynamic>);
  });

  /// [kind]: correspondents, document_types, storage_paths
  Future<NamedObject> createNamed(String kind, String name) => _call(() async {
    final r = await _dio.post(
      '/$kind/',
      data: {
        'name': name,
        'matching_algorithm': 0,
        // Speicherpfade brauchen ein Muster.
        if (kind == 'storage_paths') 'path': name,
      },
    );
    return NamedObject.fromJson(r.data as Map<String, dynamic>);
  });

  // -------------------------------------------------------------------------
  // Verwaltung: Tags, Korrespondenten, Typen, Speicherpfade, Ansichten
  // -------------------------------------------------------------------------

  /// [kind]: tags, correspondents, document_types, storage_paths
  Future<Map<String, dynamic>> createObject(
    String kind,
    Map<String, dynamic> data,
  ) => _call(() async {
    final r = await _dio.post('/$kind/', data: data);
    return r.data as Map<String, dynamic>;
  });

  Future<Map<String, dynamic>> updateObject(
    String kind,
    int id,
    Map<String, dynamic> patch,
  ) => _call(() async {
    final r = await _dio.patch('/$kind/$id/', data: patch);
    return r.data as Map<String, dynamic>;
  });

  Future<void> deleteObject(String kind, int id) =>
      _call(() => _dio.delete('/$kind/$id/'));

  Future<SavedView> createSavedView(Map<String, dynamic> data) =>
      _call(() async {
        final r = await _dio.post('/saved_views/', data: data);
        return SavedView.fromJson(r.data as Map<String, dynamic>);
      });

  Future<SavedView> updateSavedView(int id, Map<String, dynamic> patch) =>
      _call(() async {
        final r = await _dio.patch('/saved_views/$id/', data: patch);
        return SavedView.fromJson(r.data as Map<String, dynamic>);
      });

  Future<Statistics> statistics() => _call(() async {
    final r = await _dio.get('/statistics/');
    return Statistics.fromJson(r.data as Map<String, dynamic>);
  });

  // -------------------------------------------------------------------------
  // Freigabelinks, E-Mail, Berechtigungen
  // -------------------------------------------------------------------------

  Future<List<ShareLink>> shareLinks(int docId) => _call(() async {
    final r = await _dio.get('/documents/$docId/share_links/');
    final d = r.data;
    final list = d is List
        ? d
        : (d is Map ? d['results'] as List? ?? const [] : const []);
    return list
        .whereType<Map<String, dynamic>>()
        .map(ShareLink.fromJson)
        .toList();
  });

  Future<ShareLink> createShareLink(
    int docId, {
    DateTime? expiration,
    String fileVersion = 'archive',
  }) => _call(() async {
    final r = await _dio.post(
      '/share_links/',
      data: {
        'document': docId,
        'expiration': expiration?.toUtc().toIso8601String(),
        'file_version': fileVersion,
      },
    );
    return ShareLink.fromJson(r.data as Map<String, dynamic>);
  });

  Future<void> deleteShareLink(int id) =>
      _call(() => _dio.delete('/share_links/$id/'));

  String shareUrl(String slug) => '$baseUrl/share/$slug';

  /// Dokumente per E-Mail senden. Paperless 3: ein Aufruf für alle;
  /// ältere Server: je Dokument (/documents/{id}/email/).
  Future<void> emailDocuments(
    List<int> ids, {
    required String addresses,
    required String subject,
    required String message,
    bool useArchive = true,
  }) async {
    final body = {
      'addresses': addresses,
      'subject': subject,
      'message': message,
      'use_archive_version': useArchive,
    };
    try {
      await _dio.post('/documents/email/', data: {'documents': ids, ...body});
      return;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code != 404 && code != 405) throw ApiException.from(e);
    }
    await _call(() async {
      for (final id in ids) {
        await _dio.post('/documents/$id/email/', data: body);
      }
    });
  }

  /// Benutzer/Gruppen – leer, wenn die Berechtigung fehlt.
  Future<List<User>> users() async {
    try {
      return await _all('/users/', User.fromJson);
    } on ApiException catch (e) {
      if (e.kind == ApiErrorKind.forbidden || e.kind == ApiErrorKind.notFound)
        return const [];
      rethrow;
    }
  }

  Future<List<Group>> groups() async {
    try {
      return await _all('/groups/', Group.fromJson);
    } on ApiException catch (e) {
      if (e.kind == ApiErrorKind.forbidden || e.kind == ApiErrorKind.notFound)
        return const [];
      rethrow;
    }
  }

  Future<DocPermissions> permissions(int docId) => _call(() async {
    final r = await _dio.get(
      '/documents/$docId/',
      queryParameters: {'full_perms': 'true'},
    );
    return DocPermissions.fromJson(r.data as Map<String, dynamic>);
  });

  Future<void> setPermissions(List<int> ids, DocPermissions p) =>
      _call(() async {
        if (ids.length == 1) {
          await _dio.patch(
            '/documents/${ids.first}/',
            data: {'owner': p.owner, 'set_permissions': p.toSetPermissions()},
          );
        } else {
          await _dio.post(
            '/documents/bulk_edit/',
            data: {
              'documents': ids,
              'method': 'set_permissions',
              'parameters': {
                'owner': p.owner,
                'set_permissions': p.toSetPermissions(),
                'merge': false,
              },
            },
          );
        }
      });

  /// Mehrere Tags/Korrespondenten/Typen/Speicherpfade auf einmal
  /// löschen oder mit Berechtigungen versehen (wie die Weboberfläche).
  Future<void> bulkEditObjects(
    String objectType,
    List<int> ids,
    String operation, {
    DocPermissions? permissions,
  }) => _call(
    () => _dio.post(
      '/bulk_edit_objects/',
      data: {
        'objects': ids,
        'object_type': objectType,
        'operation': operation,
        if (permissions != null) ...{
          'owner': permissions.owner,
          'permissions': permissions.toSetPermissions(),
          'merge': false,
        },
      },
    ),
  );

  /// Vorschau eines Speicherpfads für ein Beispieldokument. null = ungültig.
  Future<String?> testStoragePath(String path, int documentId) => _call(() async {
    final r = await _dio.post(
      '/storage_paths/test/',
      data: {'path': path, 'document': documentId},
    );
    final v = r.data;
    return v is String ? v : v?.toString();
  });

  /// Wie viele der ausgewählten Dokumente haben welchen Tag/Korrespondenten …
  /// Ergebnis: Art ('tags' …) → (Objekt-ID → Anzahl).
  Future<Map<String, Map<int, int>>> selectionData(List<int> ids) => _call(() async {
    final r = await _dio.post('/documents/selection_data/', data: {'documents': ids});
    final j = r.data as Map<String, dynamic>;
    Map<int, int> part(String key) => {
      for (final e in (j[key] as List? ?? const []))
        if ((e as Map)['id'] is int) e['id'] as int: (e['document_count'] as num? ?? 0).toInt(),
    };
    return {
      'tags': part('selected_tags'),
      'correspondents': part('selected_correspondents'),
      'document_types': part('selected_document_types'),
      'storage_paths': part('selected_storage_paths'),
      'custom_fields': part('selected_custom_fields'),
    };
  });

  /// Neue Paperless-Version verfügbar? (version, updateAvailable) oder null.
  Future<(String, bool)?> remoteVersion() async {
    try {
      final r = await _dio.get('/remote_version/');
      final j = r.data as Map<String, dynamic>;
      return ('${j['version'] ?? ''}', j['update_available'] == true);
    } catch (_) {
      return null;
    }
  }

  // -------------------------------------------------------------------------
  // Aufgaben und Protokolle
  // -------------------------------------------------------------------------

  Future<List<PaperlessTask>> tasks() => _call(() async {
    final r = await _dio.get('/tasks/', queryParameters: {'page_size': 200});
    final d = r.data;
    final list = d is List
        ? d
        : (d is Map ? d['results'] as List? ?? const [] : const []);
    return list
        .whereType<Map<String, dynamic>>()
        .map(PaperlessTask.fromJson)
        .toList();
  });

  /// [ids] null = alle als gelesen markieren.
  Future<void> acknowledgeTasks(List<int>? ids) => _call(
    () => _dio.post(
      '/tasks/acknowledge/',
      data: ids == null ? {'all': true} : {'tasks': ids},
    ),
  );

  Future<List<String>> logNames() => _call(() async {
    final r = await _dio.get('/logs/');
    return (r.data as List).map((e) => '$e').toList();
  });

  Future<List<String>> log(String name) => _call(() async {
    final r = await _dio.get('/logs/$name/');
    return (r.data as List).map((e) => '$e').toList();
  });

  /// Anzahl im Posteingang (null, wenn kein Posteingangs-Tag existiert).
  Future<int?> inboxCount() => _call(() async {
    final r = await _dio.get('/statistics/');
    final d = r.data as Map;
    return d['documents_inbox'] as int?;
  });

  // -------------------------------------------------------------------------
  // Dokumente
  // -------------------------------------------------------------------------

  Future<PageResult<Document>> documents(
    DocumentQuery q, {
    int page = 1,
    int pageSize = 50,
  }) => _call(() async {
    final r = await _dio.get(
      '/documents/',
      queryParameters: {
        ...q.toParams(),
        'page': page,
        'page_size': pageSize,
        'truncate_content': 'true',
      },
    );
    final d = r.data as Map;
    return PageResult(
      (d['count'] ?? 0) as int,
      d['next'] != null,
      (d['results'] as List)
          .whereType<Map<String, dynamic>>()
          .map(Document.fromJson)
          .toList(),
    );
  });

  Future<Document> document(int id) => _call(() async {
    final r = await _dio.get('/documents/$id/');
    return Document.fromJson(r.data as Map<String, dynamic>);
  });

  Future<Document> updateDocument(int id, Map<String, dynamic> patch) =>
      _call(() async {
        final r = await _dio.patch('/documents/$id/', data: patch);
        return Document.fromJson(r.data as Map<String, dynamic>);
      });

  Future<void> deleteDocument(int id) =>
      _call(() => _dio.delete('/documents/$id/'));

  /// method: add_tag, remove_tag, modify_tags, set_correspondent,
  /// set_document_type, set_storage_path, delete, reprocess …
  Future<void> bulkEdit(
    List<int> ids,
    String method,
    Map<String, dynamic> parameters,
  ) => _call(
    () => _dio.post(
      '/documents/bulk_edit/',
      data: {'documents': ids, 'method': method, 'parameters': parameters},
    ),
  );

  // -------------------------------------------------------------------------
  // Dokument-Werkzeuge (Drehen, Zusammenfügen, Seiten bearbeiten …)
  // -------------------------------------------------------------------------

  /// Paperless 3 hat dafür eigene Endpunkte (/documents/rotate/ …); ältere
  /// Server kennen nur bulk_edit mit „method“. Erst den neuen Weg versuchen,
  /// bei 404/405 den alten. Ergebnis: Task-ID, falls der Server eine nennt.
  Future<String?> documentOperation(
    String operation,
    List<int> ids,
    Map<String, dynamic> parameters,
  ) async {
    try {
      final r = await _dio.post(
        '/documents/$operation/',
        data: {'documents': ids, ...parameters},
      );
      final d = r.data;
      return d is Map ? d['task_id'] as String? : null;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code != 404 && code != 405) throw ApiException.from(e);
    }
    return _call(() async {
      final r = await _dio.post(
        '/documents/bulk_edit/',
        data: {'documents': ids, 'method': operation, 'parameters': parameters},
      );
      final d = r.data;
      return d is Map ? d['task_id'] as String? : null;
    });
  }

  /// Mehrere Dokumente als ZIP. [content]: archive, originals, both.
  Future<Uint8List> bulkDownload(List<int> ids, {String content = 'archive'}) =>
      _call(() async {
        final r = await _dio.post<List<int>>(
          '/documents/bulk_download/',
          data: {
            'documents': ids,
            'content': content,
            'compression': 'deflated',
          },
          options: Options(
            responseType: ResponseType.bytes,
            receiveTimeout: const Duration(minutes: 10),
          ),
        );
        return Uint8List.fromList(r.data ?? const []);
      });

  // -------------------------------------------------------------------------
  // Papierkorb
  // -------------------------------------------------------------------------

  Future<PageResult<Document>> trash({int page = 1}) => _call(() async {
    final r = await _dio.get(
      '/trash/',
      queryParameters: {'page': page, 'page_size': 100},
    );
    final d = r.data as Map;
    return PageResult(
      (d['count'] ?? 0) as int,
      d['next'] != null,
      (d['results'] as List)
          .whereType<Map<String, dynamic>>()
          .map(Document.fromJson)
          .toList(),
    );
  });

  Future<void> restoreFromTrash(List<int> ids) => _call(
    () => _dio.post('/trash/', data: {'documents': ids, 'action': 'restore'}),
  );

  /// Endgültig löschen – [ids] null = Papierkorb leeren.
  Future<void> emptyTrash([List<int>? ids]) => _call(
    () => _dio.post('/trash/', data: {'action': 'empty', 'documents': ?ids}),
  );

  // -------------------------------------------------------------------------
  // Verlauf, technische Angaben, Versionen
  // -------------------------------------------------------------------------

  Future<List<HistoryEntry>> history(int id) => _call(() async {
    final r = await _dio.get('/documents/$id/history/');
    return (r.data as List)
        .whereType<Map<String, dynamic>>()
        .map(HistoryEntry.fromJson)
        .toList();
  });

  Future<DocMetadata> metadata(int id) => _call(() async {
    final r = await _dio.get('/documents/$id/metadata/');
    return DocMetadata.fromJson(r.data as Map<String, dynamic>);
  });

  /// Neue Version hochladen (Paperless ≥ 3.0). Liefert die Task-ID.
  Future<String> uploadVersion(int id, File file, {String? label}) =>
      _call(() async {
        final name = file.uri.pathSegments.isNotEmpty
            ? file.uri.pathSegments.last
            : 'document';
        final form = FormData.fromMap({
          'document': await MultipartFile.fromFile(file.path, filename: name),
          if (label != null && label.trim().isNotEmpty)
            'version_label': label.trim(),
        });
        final r = await _dio.post(
          '/documents/$id/update_version/',
          data: form,
          options: Options(sendTimeout: const Duration(minutes: 10)),
        );
        final d = r.data;
        return d is String ? d.replaceAll('"', '') : '$d';
      });

  Future<void> setVersionLabel(int id, int versionId, String? label) => _call(
    () => _dio.patch(
      '/documents/$id/versions/$versionId/',
      data: {'version_label': label},
    ),
  );

  Future<void> deleteVersion(int id, int versionId) =>
      _call(() => _dio.delete('/documents/$id/versions/$versionId/'));

  Future<Suggestions> suggestions(int id) => _call(() async {
    final r = await _dio.get('/documents/$id/suggestions/');
    return Suggestions.fromJson(r.data as Map<String, dynamic>);
  });

  Future<List<Note>> notes(int id) => _call(() async {
    final r = await _dio.get('/documents/$id/notes/');
    return (r.data as List)
        .whereType<Map<String, dynamic>>()
        .map(Note.fromJson)
        .toList();
  });

  Future<void> addNote(int id, String text) =>
      _call(() => _dio.post('/documents/$id/notes/', data: {'note': text}));

  Future<void> deleteNote(int id, int noteId) => _call(
    () => _dio.delete('/documents/$id/notes/', queryParameters: {'id': noteId}),
  );

  String thumbUrl(int id) => '$baseUrl/api/documents/$id/thumb/';
  String previewUrl(int id, {int? version}) =>
      '$baseUrl/api/documents/$id/preview/${version != null ? '?version=$version' : ''}';
  String webUrl(int id) => '$baseUrl/documents/$id/details';

  /// Vorschau (archivierte PDF bzw. Bild) als Bytes – z. B. zum Drucken.
  Future<Uint8List> previewBytes(int id) => _call(() async {
    final r = await _dio.get<List<int>>(
      '/documents/$id/preview/',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(r.data ?? const []);
  });

  /// Datei herunterladen (archivierte PDF oder Original).
  Future<void> download(
    int id,
    String targetPath, {
    bool original = false,
    void Function(int received, int total)? onProgress,
  }) => _call(
    () => _dio.download(
      '/documents/$id/download/',
      targetPath,
      queryParameters: {if (original) 'original': 'true'},
      onReceiveProgress: onProgress,
    ),
  );

  // -------------------------------------------------------------------------
  // Upload
  // -------------------------------------------------------------------------

  /// Gibt die Task-ID der Verarbeitung zurück.
  Future<String> upload(
    File file,
    UploadMeta meta, {
    void Function(int sent, int total)? onProgress,
    CancelToken? cancel,
  }) => _call(() async {
    final name = file.uri.pathSegments.isNotEmpty
        ? file.uri.pathSegments.last
        : 'document';
    final form = FormData();
    form.files.add(
      MapEntry(
        'document',
        await MultipartFile.fromFile(file.path, filename: name),
      ),
    );
    if (meta.title?.trim().isNotEmpty ?? false) {
      form.fields.add(MapEntry('title', meta.title!.trim()));
    }
    if (meta.created != null) {
      form.fields.add(MapEntry('created', formatApiDate(meta.created!)));
    }
    if (meta.correspondent != null) {
      form.fields.add(MapEntry('correspondent', '${meta.correspondent}'));
    }
    if (meta.documentType != null) {
      form.fields.add(MapEntry('document_type', '${meta.documentType}'));
    }
    if (meta.storagePath != null) {
      form.fields.add(MapEntry('storage_path', '${meta.storagePath}'));
    }
    for (final t in meta.tags) {
      form.fields.add(MapEntry('tags', '$t'));
    }
    if (meta.asn != null) {
      form.fields.add(MapEntry('archive_serial_number', '${meta.asn}'));
    }
    final r = await _dio.post(
      '/documents/post_document/',
      data: form,
      onSendProgress: onProgress,
      cancelToken: cancel,
      options: Options(
        sendTimeout: const Duration(minutes: 10),
        receiveTimeout: const Duration(minutes: 2),
      ),
    );
    final d = r.data;
    return d is String ? d.replaceAll('"', '') : '$d';
  });

  Future<TaskStatus?> task(String taskId) => _call(() async {
    final r = await _dio.get('/tasks/', queryParameters: {'task_id': taskId});
    final d = r.data;
    final list = d is List ? d : (d is Map ? d['results'] as List? : null);
    if (list == null || list.isEmpty) return null;
    return TaskStatus.fromJson(list.first as Map<String, dynamic>);
  });

  // -------------------------------------------------------------------------
  // Paperless-KI (ab 3.0, nur wenn auf dem Server eingeschaltet)
  // -------------------------------------------------------------------------

  /// Trennt die gestreamte Antwort von den angehängten Quellen
  /// (src/paperless_ai/chat.py: CHAT_METADATA_DELIMITER).
  static const chatMetadataDelimiter = '\n\n__PAPERLESS_CHAT_METADATA__';

  /// Frage an die KI – über ein Dokument ([documentId]) oder das ganze
  /// Archiv. Liefert den jeweils bisherigen Antworttext; das letzte Element
  /// hat `done` und ggf. die Quellen.
  Stream<ChatChunk> chat(
    String question, {
    int? documentId,
    CancelToken? cancel,
  }) async* {
    final Response<ResponseBody> r;
    try {
      r = await _dio.post<ResponseBody>(
        '/documents/chat/',
        data: {'q': question, 'document_id': ?documentId},
        cancelToken: cancel,
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: const Duration(minutes: 5),
        ),
      );
    } on DioException catch (e) {
      // Fehlertext steckt im Stream – lesen, damit er angezeigt werden kann.
      final body = e.response?.data;
      if (body is ResponseBody) {
        final text = await utf8.decodeStream(body.stream);
        throw ApiException(
          e.response?.statusCode == 400 && text.contains('AI is required')
              ? ApiErrorKind.aiDisabled
              : ApiException.from(e).kind,
          text.length < 300 ? text : '',
          e.response?.statusCode,
        );
      }
      throw ApiException.from(e);
    }
    var raw = '';
    await for (final part in r.data!.stream.cast<List<int>>().transform(
      utf8.decoder,
    )) {
      raw += part;
      yield ChatChunk(_visibleChatText(raw));
    }
    yield parseChatResponse(raw);
  }

  /// Text ohne Quellen-Anhang; ein angefangener Trenner am Ende wird
  /// zurückgehalten, damit er nicht kurz aufblitzt.
  static String _visibleChatText(String raw) {
    final i = raw.indexOf(chatMetadataDelimiter);
    if (i >= 0) return raw.substring(0, i);
    for (var n = chatMetadataDelimiter.length - 1; n > 0; n--) {
      if (raw.endsWith(chatMetadataDelimiter.substring(0, n))) {
        return raw.substring(0, raw.length - n);
      }
    }
    return raw;
  }

  static ChatChunk parseChatResponse(String raw) {
    final i = raw.indexOf(chatMetadataDelimiter);
    if (i < 0) return ChatChunk(raw, done: true);
    final text = raw.substring(0, i);
    try {
      final meta = jsonDecode(raw.substring(i + chatMetadataDelimiter.length));
      final refs =
          ((meta is Map ? meta['references'] : null) as List? ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(ChatReference.fromJson)
              .toList();
      return ChatChunk(text, references: refs, done: true);
    } catch (_) {
      return ChatChunk(text, done: true);
    }
  }

  Future<AiSuggestions> aiSuggestions(int id) => _call(() async {
    final r = await _dio.get(
      '/documents/$id/ai_suggestions/',
      options: Options(receiveTimeout: const Duration(minutes: 3)),
    );
    return AiSuggestions.fromJson(r.data as Map<String, dynamic>);
  });

  // -------------------------------------------------------------------------
  // Suche
  // -------------------------------------------------------------------------

  Future<List<String>> autocomplete(String term) => _call(() async {
    final r = await _dio.get(
      '/search/autocomplete/',
      queryParameters: {'term': term, 'limit': 8},
    );
    return (r.data as List).map((e) => '$e').toList();
  });

  /// Globale Suche (Paperless ≥ 2.7). Fällt bei älteren Servern auf eine
  /// Titel-/Inhaltssuche in den Dokumenten zurück.
  Future<GlobalSearchResult> globalSearch(String query) async {
    try {
      final r = await _dio.get(
        '/search/',
        queryParameters: {'query': query, 'db_only': 'true'},
      );
      final d = r.data as Map;
      List<Map<String, dynamic>> list(String k) => ((d[k] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      return GlobalSearchResult(
        documents: list('documents').map(Document.fromJson).toList(),
        tags: list('tags').map(Tag.fromJson).toList(),
        correspondents: list('correspondents')
            .map(NamedObject.fromJson)
            .toList(),
        documentTypes: list('document_types')
            .map(NamedObject.fromJson)
            .toList(),
        storagePaths: list('storage_paths').map(NamedObject.fromJson).toList(),
        others: [
          for (final g in const [
            'saved_views',
            'custom_fields',
            'users',
            'groups',
            'mail_accounts',
            'mail_rules',
            'workflows',
          ])
            for (final o in list(g))
              if (o['id'] is int)
                (group: g, id: o['id'] as int, name: '${o['name'] ?? o['username'] ?? ''}'),
        ],
      );
    } on DioException catch (e) {
      if (e.response?.statusCode != 404) throw ApiException.from(e);
      final page = await documents(
        DocumentQuery(baseParams: {'title_content': query}),
        pageSize: 10,
      );
      return GlobalSearchResult(documents: page.results);
    }
  }
}
