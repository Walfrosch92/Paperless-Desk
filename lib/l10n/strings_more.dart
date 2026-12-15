import 'dart:io';

import 'strings.dart';

/// Texte für Zusatzfelder, Profil, Konfiguration, globale Suche,
/// Benachrichtigungen, Ordnerüberwachung, Scannen, Drucken und Fenster.
/// Begriffe wie in der Paperless-Weboberfläche.
extension MoreStrings on S {
  String _t(String de, String en) => this.de ? de : en;

  // --- Zusatzfelder --------------------------------------------------------
  String get newCustomField => _t('Neues Zusatzfeld', 'New custom field');
  String get editCustomField => _t('Zusatzfeld bearbeiten', 'Edit custom field');
  String get dataType => _t('Datentyp', 'Data type');
  String get dataTypeLocked => _t(
      'Der Datentyp lässt sich nach dem Anlegen nicht mehr ändern.',
      'The data type cannot be changed after creation.');
  String cfType(String t) => switch (t) {
        'string' => _t('Text', 'Text'),
        'longtext' => _t('Langer Text', 'Long text'),
        'url' => _t('URL', 'URL'),
        'date' => _t('Datum', 'Date'),
        'boolean' => _t('Boolesch', 'Boolean'),
        'integer' => _t('Ganzzahl', 'Integer'),
        'float' => _t('Gleitkommazahl', 'Float'),
        'monetary' => _t('Geldbetrag', 'Monetary'),
        'documentlink' => _t('Dokumentverknüpfung', 'Document link'),
        'select' => _t('Auswahl', 'Select'),
        _ => t,
      };
  String get selectOptions => _t('Auswahlmöglichkeiten', 'Select options');
  String get addOption => _t('Option hinzufügen', 'Add option');
  String get option => _t('Option', 'Option');
  String get defaultCurrency => _t('Standardwährung', 'Default currency');
  String get defaultCurrencyHint =>
      _t('Dreistelliger Währungscode, z. B. EUR', 'Three-letter currency code, e.g. EUR');
  String nDocs(int n) => _t(n == 1 ? '1 Dokument' : '$n Dokumente', n == 1 ? '1 document' : '$n documents');
  String deleteCustomFieldMsg(String name) => _t(
      '„$name“ wird gelöscht und aus allen Dokumenten entfernt.',
      '"$name" will be deleted and removed from all documents.');

  // --- Profil --------------------------------------------------------------
  String get profile => _t('Profil', 'Profile');
  String get editProfile => _t('Profil bearbeiten …', 'Edit profile …');
  String get newPassword => _t('Neues Kennwort', 'New password');
  String get confirmPassword => _t('Kennwort bestätigen', 'Confirm password');
  String get passwordsDiffer => _t('Die Kennwörter stimmen nicht überein.', 'Passwords do not match.');
  String get profileSaved => _t('Profil gespeichert', 'Profile saved');
  String get apiToken => _t('API-Auth-Token', 'API Auth Token');
  String get regenerateToken => _t('Neu erzeugen', 'Regenerate');
  String get regenerateTokenMsg => _t(
      'Der bisherige Token wird ungültig. Paperless Desk übernimmt den neuen automatisch; andere Programme, die den alten Token nutzen (z. B. der Paperless Uploader), musst du anpassen.',
      'The current token becomes invalid. Paperless Desk switches to the new one automatically; other programs using the old token (e.g. Paperless Uploader) must be updated.');
  String get tokenRegenerated => _t('Neuer Token erzeugt und übernommen', 'New token generated and applied');
  String get copyToken => _t('Token kopieren', 'Copy token');
  String get tokenCopied => _t('Token kopiert', 'Token copied');
  String get twoFactor => _t('Zwei-Faktor-Authentifizierung', 'Two-factor authentication');
  String get twoFactorOn => _t('Aktiv', 'Enabled');
  String get twoFactorOff => _t('Nicht eingerichtet', 'Not set up');
  String get twoFactorSetup => _t('Einrichten …', 'Set up …');
  String get twoFactorDisable => _t('Deaktivieren', 'Disable');
  String get twoFactorScan => _t(
      'Scanne den QR-Code mit deiner Authenticator-App (z. B. Google Authenticator, 1Password) und gib den angezeigten Code ein.',
      'Scan the QR code with your authenticator app (e.g. Google Authenticator, 1Password) and enter the code shown.');
  String get secret => _t('Geheimschlüssel', 'Secret');
  String get code => _t('Code', 'Code');
  String get verify => _t('Bestätigen', 'Verify');
  String get recoveryCodes => _t('Wiederherstellungscodes', 'Recovery codes');
  String get recoveryCodesHint => _t(
      'Bewahre diese Codes sicher auf. Mit ihnen kommst du in dein Konto, wenn du keinen Zugriff auf die Authenticator-App hast.',
      'Keep these codes safe. They let you into your account if you lose access to your authenticator app.');
  String get twoFactorDisableMsg => _t(
      'Die Zwei-Faktor-Authentifizierung wird für dein Konto abgeschaltet.',
      'Two-factor authentication will be turned off for your account.');
  String get profileUnavailable => _t(
      'Dieser Paperless-Server bietet keine Profilverwaltung (ab Paperless-ngx 2.6).',
      'This Paperless server has no profile management (Paperless-ngx 2.6+).');

  // --- Anwendungskonfiguration --------------------------------------------
  String get configuration => _t('Konfiguration', 'Configuration');
  String get configHint => _t(
      'Einstellungen in der Datenbank – sie haben Vorrang vor den Umgebungsvariablen des Servers. Leere Felder = Wert aus der Server-Konfiguration.',
      'Settings stored in the database – they override the server environment. Empty = value from the server configuration.');
  String get cfgGeneral => _t('Allgemeine Einstellungen', 'General Settings');
  String get cfgOcr => _t('OCR-Einstellungen', 'OCR Settings');
  String get cfgBarcodes => _t('Barcodes', 'Barcodes');
  String get appTitle => _t('Anwendungstitel', 'Application title');
  String get appLogo => _t('Anwendungslogo', 'Application logo');
  String get chooseLogo => _t('Logo wählen …', 'Choose logo …');
  String get removeLogo => _t('Logo entfernen', 'Remove logo');
  String get logoUploaded => _t('Logo hochgeladen', 'Logo uploaded');
  String get configSaved => _t('Konfiguration gespeichert', 'Configuration saved');
  String get cfgOutputType => _t('Ausgabetyp', 'Output Type');
  String get cfgLanguage => _t('Sprache (Tesseract, z. B. deu+eng)', 'Language (Tesseract, e.g. deu+eng)');
  String get cfgPages => _t('Seiten', 'Pages');
  String get cfgMode => _t('Modus', 'Mode');
  String get cfgSkipArchive => _t('Archivdatei überspringen', 'Skip Archive File');
  String get cfgImageDpi => _t('Bild-DPI', 'Image DPI');
  String get cfgClean => _t('Bereinigen', 'Clean');
  String get cfgDeskew => _t('Schräglage korrigieren', 'Deskew');
  String get cfgRotate => _t('Seiten drehen', 'Rotate Pages');
  String get cfgRotateThreshold => _t('Schwellwert für Drehung', 'Rotate Pages Threshold');
  String get cfgMaxPixels => _t('Max. Bildpixel', 'Max Image Pixels');
  String get cfgColor => _t('Farbkonvertierungsstrategie', 'Color Conversion Strategy');
  String get cfgUserArgs => _t('OCR-Argumente (JSON)', 'OCR Arguments (JSON)');
  String get cfgBarcodesEnabled => _t('Barcodes aktivieren', 'Enable Barcodes');
  String get cfgBarcodeAsn => _t('ASN-Barcode erkennen', 'Enable ASN Barcode');
  String get cfgBarcodeTag => _t('Tag-Barcodes erkennen', 'Enable Tag Barcode');
  String get cfgBarcodeString => _t('Trenn-Barcode-Text', 'Barcode String');
  String get cfgDefault => _t('Server-Standard', 'Server default');
  String get invalidJson => _t('Kein gültiges JSON', 'Invalid JSON');

  // --- Anzeige pro Ansicht ---------------------------------------------------
  String get viewDisplay => _t('Anzeige dieser Ansicht', 'Display of this view');
  String get displayFields => _t('Angezeigte Felder', 'Show');
  String get savedForView => _t('Für diese Ansicht gespeichert', 'Saved for this view');
  String get resetDisplay => _t('Anzeige zurücksetzen', 'Reset display');

  // --- Globale Suche ---------------------------------------------------------
  String get globalSearch => _t('Globale Suche', 'Global search');
  String get searchEverything =>
      _t('Dokumente, Tags, Korrespondenten, Ansichten … durchsuchen', 'Search documents, tags, correspondents, views …');
  String get searchAdvanced => _t('Erweiterte Suche', 'Advanced search');
  String gsGroup(String key) => switch (key) {
        'documents' => _t('Dokumente', 'Documents'),
        'saved_views' => _t('Gespeicherte Ansichten', 'Saved views'),
        'tags' => _t('Tags', 'Tags'),
        'correspondents' => _t('Korrespondenten', 'Correspondents'),
        'document_types' => _t('Dokumenttypen', 'Document types'),
        'storage_paths' => _t('Speicherpfade', 'Storage paths'),
        'users' => _t('Benutzer', 'Users'),
        'groups' => _t('Gruppen', 'Groups'),
        'custom_fields' => _t('Zusatzfelder', 'Custom fields'),
        'mail_accounts' => _t('E-Mail-Konten', 'Mail accounts'),
        'mail_rules' => _t('E-Mail-Regeln', 'Mail rules'),
        'workflows' => _t('Arbeitsabläufe', 'Workflows'),
        _ => key,
      };

  // --- Verarbeitete E-Mails ---------------------------------------------------
  String get processedMail => _t('Verarbeitete E-Mails', 'Processed mail');
  String get processedMailEmpty => _t('Noch keine E-Mails verarbeitet', 'No mail processed yet');
  String get received => _t('Empfangen', 'Received');
  String get processedAt => _t('Verarbeitet', 'Processed');
  String get statusLabel => _t('Status', 'Status');
  String get deleteSelected => _t('Ausgewählte löschen', 'Delete selected');
  String get processedMailHint => _t(
      'Gelöschte Einträge werden beim nächsten Abruf erneut verarbeitet.',
      'Deleted entries will be processed again on the next fetch.');

  // --- Arbeitsabläufe: E-Mail und Webhook ----------------------------------------
  String get emailSubject => _t('E-Mail-Betreff', 'Email subject');
  String get emailBody => _t('E-Mail-Text', 'Email body');
  String get emailTo => _t('E-Mail-Empfänger (durch Komma getrennt)', 'Email recipients (comma separated)');
  String get includeDocument => _t('Dokument anhängen', 'Attach document');
  String get webhookUrl => _t('Webhook-URL', 'Webhook url');
  String get webhookUseParams => _t('Parameter verwenden', 'Use parameters for webhook body');
  String get webhookAsJson => _t('Als JSON senden', 'Send webhook payload as JSON');
  String get webhookParams => _t('Parameter (Name=Wert je Zeile)', 'Parameters (name=value per line)');
  String get webhookBody => _t('Webhook-Inhalt', 'Webhook body');
  String get webhookHeaders => _t('Header (Name: Wert je Zeile)', 'Headers (name: value per line)');
  String get placeholdersHint => _t(
      'Platzhalter wie {doc_title}, {correspondent}, {doc_url} sind möglich.',
      'Placeholders such as {doc_title}, {correspondent}, {doc_url} are supported.');

  // --- OAuth-Mailkonten --------------------------------------------------------
  String get connectGmail => _t('Gmail verbinden', 'Connect Gmail');
  String get connectOutlook => _t('Outlook verbinden', 'Connect Outlook');
  String get oauthHint => _t(
      'Die Anmeldung läuft im Browser. Danach erscheint das Konto hier – ggf. „Neu laden“ drücken.',
      'Sign-in happens in your browser. The account then shows up here – press "Reload" if needed.');

  // --- Live-Status -------------------------------------------------------------
  String get liveConnected => _t('Live-Verbindung aktiv', 'Live connection active');
  String get livePolling => _t('Status wird regelmäßig abgefragt', 'Status is polled regularly');
  String docAddedElsewhere(String name) =>
      _t('Neues Dokument: „$name“', 'New document: "$name"');

  String get unsavedTitle => _t('Ungespeicherte Änderungen', 'Unsaved changes');
  String get unsavedMessage => _t(
      'Dieses Dokument hat ungespeicherte Änderungen. Möchtest du sie speichern?',
      'This document has unsaved changes. Do you want to save them?');
  String get discard => _t('Verwerfen', 'Discard');
  String get editContent => _t('Bearbeiten', 'Edit');
  String get editContentHint => _t(
      'Der Inhalt ist der erkannte Text des Dokuments – Paperless durchsucht ihn bei der Volltextsuche.',
      'The content is the recognized text of the document – Paperless uses it for full-text search.');

  String get desktopFeatures => _t('Desktop-Funktionen', 'Desktop features');

  // --- Benachrichtigungen ---------------------------------------------------------
  String get notifications => _t('Mitteilungen', 'Notifications');
  String get notifyDone => _t('Mitteilung, wenn ein Upload fertig verarbeitet ist',
      'Notify when an upload has been processed');
  String get notifyDoneHint => _t(
      'Auch wenn Paperless Desk im Hintergrund läuft. Ein Klick öffnet das Dokument zum Bearbeiten.',
      'Even when Paperless Desk is in the background. Clicking opens the document for editing.');
  String get notifyTitle => _t('Dokument verarbeitet', 'Document processed');
  String notifyBody(String name) => _t('„$name“ ist bereit zum Bearbeiten.', '"$name" is ready to edit.');
  String get notifyFailedTitle => _t('Upload fehlgeschlagen', 'Upload failed');

  // --- Ordner überwachen ----------------------------------------------------------
  String get watchFolder => _t('Ordner überwachen', 'Watch folder');
  String get watchFolderHint => _t(
      'Neue Dateien in diesem Ordner (z. B. Scanner-Zielordner) werden automatisch hochgeladen, solange Paperless Desk läuft.',
      'New files in this folder (e.g. your scanner\'s target folder) are uploaded automatically while Paperless Desk is running.');
  String get chooseFolder => _t('Ordner wählen …', 'Choose folder …');
  String get noFolder => _t('Kein Ordner gewählt', 'No folder chosen');
  String get afterUpload => _t('Nach dem Upload', 'After upload');
  String get afterUploadMove => _t('In Unterordner „Hochgeladen“ verschieben', 'Move to subfolder "Uploaded"');
  String get afterUploadDelete => _t('Löschen', 'Delete');
  String get afterUploadKeep => _t('Liegen lassen', 'Keep');
  String get uploadedFolderName => _t('Hochgeladen', 'Uploaded');
  String watchActive(String path) => _t('Überwacht: $path', 'Watching: $path');

  // --- Scannen -----------------------------------------------------------------
  String get scan => _t('Scannen …', 'Scan …');
  String get scanTitle => _t('Scannen', 'Scan');
  String get scanNoDevice => _t('Kein Scanner gefunden.', 'No scanner found.');
  String get scanCancelled => _t('Scannen abgebrochen', 'Scan cancelled');
  String get scanFailed => _t('Scannen fehlgeschlagen', 'Scan failed');

  // --- Drucken / Fenster / Schnellsuche -----------------------------------------------
  String get print => _t('Drucken …', 'Print …');
  String get openInWindow => _t('In neuem Fenster öffnen', 'Open in new window');
  String get quickSearch => _t('Schnellsuche (systemweit)', 'Quick search (system-wide)');
  String get quickSearchHint => _t(
      'Holt Paperless Desk aus jedem Programm nach vorne und öffnet die Suche.',
      'Brings Paperless Desk to the front from any app and opens search.');
  // Massenbearbeitung in der Verwaltung
  String get selectAll => _t('Alle auswählen', 'Select all');
  String get clearSelection => _t('Auswahl aufheben', 'Clear selection');
  String deleteObjectsTitle(int n) => _t('$n Einträge löschen?', 'Delete $n items?');
  String deleteObjectsMessage(int docs) => _t(
      docs == 0
          ? 'Sie sind keinem Dokument zugeordnet.'
          : 'Sie werden von $docs Dokumentzuordnungen entfernt. Die Dokumente selbst bleiben erhalten.',
      docs == 0
          ? 'They are not assigned to any document.'
          : 'They will be removed from $docs document assignments. The documents themselves are kept.');
  String nItems(int n) => _t('$n Einträge', '$n items');
  String get deletedN => _t('Gelöscht.', 'Deleted.');
  String nOfM(int n, int m) => _t('$n von $m', '$n of $m');
  String matchOf(int i, int n) => _t('Treffer $i von $n', 'Match $i of $n');
  String get previousMatch => _t('Vorheriger Treffer', 'Previous match');
  String get nextMatch => _t('Nächster Treffer', 'Next match');
  // Menüleiste / Taskleiste
  String get trayUpload => _t('Hochladen …', 'Upload …');
  String get trayScan => _t('Scannen …', 'Scan …');
  String get trayOpen => _t('Paperless Desk öffnen', 'Open Paperless Desk');
  String get trayQuit => _t('Paperless Desk beenden', 'Quit Paperless Desk');
  String get traySearch => _t('Suchen …', 'Search …');
  String get trayNoUploads => _t('Keine Uploads aktiv', 'No active uploads');
  String trayUploads(int n) => _t(n == 1 ? '1 Upload läuft' : '$n Uploads laufen', n == 1 ? '1 upload running' : '$n uploads running');
  String get showTray => _t(
      Platform.isMacOS ? 'Symbol in der Menüleiste' : 'Symbol im Infobereich der Taskleiste',
      Platform.isMacOS ? 'Icon in the menu bar' : 'Icon in the taskbar notification area');
  String get showTrayHint => _t(
      Platform.isMacOS
          ? 'Menü zum Hochladen, Scannen und Suchen; Dateien auf das Symbol ziehen lädt sie hoch. Zeigt laufende Uploads.'
          : 'Menü zum Hochladen, Scannen und Suchen. Zeigt laufende Uploads.',
      Platform.isMacOS
          ? 'Menu to upload, scan and search; drop files on the icon to upload them. Shows running uploads.'
          : 'Menu to upload, scan and search. Shows running uploads.');
  // Offline lesen
  String get keepOffline => _t('Offline verfügbar halten', 'Keep available offline');
  String get offlinePinned => _t('Bleibt offline verfügbar.', 'Kept available offline.');
  String get offlineUnpinned => _t('Nicht mehr dauerhaft offline.', 'No longer kept offline.');
  String get offline => _t('Offline', 'Offline');
  String get offlineDocuments => _t('Offline-Dokumente', 'Offline documents');
  String get offlineEnabled => _t('Zuletzt geöffnete Dokumente offline speichern', 'Save recently opened documents for offline use');
  String get offlineEnabledHint => _t(
      'Die letzten 20 geöffneten Dokumente und alle als „Offline verfügbar“ markierten bleiben lesbar, auch ohne Verbindung zum Server. Sie liegen nur auf diesem Computer, nur für dein Benutzerkonto lesbar.',
      'The last 20 opened documents and all marked “Keep available offline” stay readable without a connection. They are stored only on this computer, readable only by your user account.');
  String offlineStored(int n, int pinned) =>
      _t('$n gespeichert, davon $pinned dauerhaft', '$n stored, $pinned kept permanently');
  String get offlineClear => _t('Offline-Speicher leeren', 'Clear offline storage');
  String get offlineShow => _t('Offline-Dokumente anzeigen', 'Show offline documents');
  String get offlineNone => _t('Noch keine Dokumente offline gespeichert.', 'No documents stored offline yet.');
  String get offlineLimits => _t(
      'Automatisch gemerkt werden höchstens 20 Dokumente mit zusammen 300 MB; Dateien über 50 MB nur, wenn du sie markierst. Die ältesten fallen zuerst heraus.',
      'At most 20 documents totalling 300 MB are kept automatically; files over 50 MB only when you mark them. The oldest are removed first.');
  String get offlineReadOnly => _t('Offline – nur lesen', 'Offline – read only');
  // Mehrere Server
  String get addServer => _t('Server hinzufügen …', 'Add server …');
  String get addAndSwitch => _t('Hinzufügen & wechseln', 'Add & switch');
  String get switchToServer => _t('Zu diesem Server wechseln', 'Switch to this server');
  String switchedTo(String h) => _t('Verbunden mit $h', 'Connected to $h');
  String get remove => _t('Entfernen', 'Remove');
  String removeServerTitle(String h) => _t('„$h“ entfernen?', 'Remove “$h”?');
  String get removeServerMessage => _t(
      'Die gespeicherte Anmeldung für diesen Server wird gelöscht. Auf dem Server selbst ändert sich nichts.',
      'The saved sign-in for this server is deleted. Nothing changes on the server itself.');
  String get usernamePassword => _t('Benutzer & Kennwort', 'Username & password');
  String get servers => _t('Server', 'Servers');
  // Posteingang-Modus
  String get inboxMode => _t('Posteingang abarbeiten', 'Process inbox');
  String get inboxModeEmpty => _t('Posteingang ist leer', 'Inbox is empty');
  String inboxModeDoneN(int n) => _t('$n erledigt – gut gemacht!', '$n done – well done!');
  String get skip => _t('Überspringen', 'Skip');
  String get back => _t('Zurück', 'Back');
  String get applySuggestions => _t('Vorschläge übernehmen', 'Apply suggestions');
  String get doneAndNext => _t('Erledigt & weiter', 'Done & next');
  // Speicherpfad testen
  String get testPath => _t('Pfad testen', 'Test path');
  String get testPathDocument => _t('Beispieldokument', 'Sample document');
  String get testPathResult => _t('Ergebnis', 'Result');
  String get testPathInvalid => _t('Ungültiger Pfad – bitte Platzhalter prüfen.', 'Invalid path – please check the placeholders.');
  String get testPathNoDocs => _t('Keine Dokumente zum Testen vorhanden.', 'No documents to test with.');
  // Server-Update
  String paperlessUpdate(String v) => _t(
      'Paperless-ngx $v ist verfügbar.', 'Paperless-ngx $v is available.');
  String get quickSearchTaken => _t(
      'Dieses Kürzel ist schon von einem anderen Programm belegt.',
      'This shortcut is already used by another app.');
}
