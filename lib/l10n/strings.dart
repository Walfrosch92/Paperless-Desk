import 'package:flutter/widgets.dart';

/// Texte der App auf Deutsch und Englisch. Bewusst schlicht gehalten (zwei
/// Sprachen): jede Zeile enthält beide Fassungen.
class S {
  final bool de;
  const S(this.de);

  String _(String german, String english) => de ? german : english;

  // Allgemein
  String get cancel => _('Abbrechen', 'Cancel');
  String get close => _('Schließen', 'Close');
  String get apply => _('Anwenden', 'Apply');
  String get save => _('Speichern', 'Save');
  String get saved => _('Gespeichert', 'Saved');
  String get discard => _('Verwerfen', 'Discard');
  String get delete => _('Löschen', 'Delete');
  String get retry => _('Erneut versuchen', 'Try again');
  String get reload => _('Neu laden', 'Reload');
  String get none => _('Keine', 'None');
  String get more => _('Mehr', 'More');
  String get back => _('Zurück', 'Back');
  String get show => _('Anzeigen', 'Show');
  String get later => _('Später', 'Later');
  String get automatic => _('Automatisch', 'Automatic');
  String get noMatches => _('Keine Treffer', 'No matches');
  String get loadFailed => _('Laden fehlgeschlagen', 'Could not load');
  String get searchOrCreate => _('Suchen oder neu anlegen …', 'Search or create …');
  String createNamed(String n) => _('„$n“ anlegen', 'Create “$n”');
  String nSelected(int n) => _('$n ausgewählt', '$n selected');

  // Einrichtung
  String welcome(String app) => _('Willkommen bei $app', 'Welcome to $app');
  String get welcomeSub => _('Verbinde dich mit deinem Paperless-ngx-Server.',
      'Connect to your Paperless-ngx server.');
  String get serverAddress => _('Server-Adresse', 'Server address');
  String get enterServer => _('Bitte die Server-Adresse eingeben.', 'Please enter the server address.');
  String get apiToken => _('API-Token', 'API token');
  String get userPassword => _('Kennwort', 'Password');
  String get username => _('Benutzername', 'Username');
  String get password => _('Kennwort', 'Password');
  String get tokenHint => _(
      'Zu finden in Paperless unter Profil (oben rechts) → API-Token.',
      'Found in Paperless under Profile (top right) → API token.');
  String get passwordHint => _(
      'Das Kennwort wird nicht gespeichert – nur der damit erzeugte API-Token.',
      'The password is not stored – only the API token created with it.');
  String get connect => _('Verbinden', 'Connect');
  String legacyFound(String host) => _(
      'Einstellungen aus „Paperless Uploader“ gefunden ($host).',
      'Found settings from “Paperless Uploader” ($host).');
  String get takeOver => _('Übernehmen', 'Use them');
  String get languageSystem => _('Systemsprache', 'System language');
  String get serverNotReachable => _('Server nicht erreichbar', 'Server not reachable');
  String get changeConnection => _('Verbindung ändern', 'Change connection');
  String get changeConnectionMessage => _(
      'Du wirst abgemeldet und kannst einen anderen Server oder Token eintragen.',
      'You will be signed out and can enter a different server or token.');

  // Fehler
  String get errUnreachable => _(
      'Der Server ist nicht erreichbar. Adresse und Netzwerk prüfen.',
      'The server cannot be reached. Check the address and your network.');
  String get errUnauthorized => _('Zugangsdaten ungültig.', 'Invalid credentials.');
  String get errForbidden => _('Keine Berechtigung für diese Aktion.', 'You are not allowed to do this.');
  String get errNotFound => _('Nicht gefunden.', 'Not found.');
  String get errNotPaperless => _(
      'Unter dieser Adresse antwortet kein Paperless-ngx.',
      'No Paperless-ngx server answers at this address.');
  String get errCertificate => _(
      'Das Zertifikat des Servers ist ungültig oder nicht vertrauenswürdig.',
      'The server certificate is invalid or not trusted.');
  String get errTimeout => _('Zeitüberschreitung – der Server antwortet nicht.', 'Timed out – the server did not respond.');
  String get errServer => _('Fehler auf dem Server.', 'Server error.');
  String get errOther => _('Etwas ist schiefgegangen.', 'Something went wrong.');

  // Seitenleiste
  String get upload => _('Hochladen', 'Upload');
  String get library => _('Bibliothek', 'Library');
  String get inbox => _('Posteingang', 'Inbox');
  String get allDocuments => _('Alle Dokumente', 'All documents');
  String get savedViews => _('Ansichten', 'Views');
  String get tags => _('Tags', 'Tags');
  String get correspondents => _('Korrespondenten', 'Correspondents');
  String get documentTypes => _('Dokumenttypen', 'Document types');
  String get storagePaths => _('Speicherpfade', 'Storage paths');
  String get settings => _('Einstellungen', 'Settings');

  // Liste
  String nDocuments(int n) => _(n == 1 ? '1 Dokument' : '$n Dokumente', n == 1 ? '1 document' : '$n documents');
  String get searchFulltext => _('Volltextsuche', 'Full-text search');
  String get listView => _('Listenansicht', 'List view');
  String get gridView => _('Rasteransicht', 'Grid view');
  String get tableView => _('Tabelle', 'Table');
  String get displayStyle => _('Darstellung', 'Display');
  String get sort => _('Sortieren', 'Sort');
  String get sortCreated => _('Erstellt', 'Created');
  String get sortAdded => _('Hinzugefügt am', 'Added');
  String get sortModified => _('Geändert am', 'Modified');
  String get sortTitle => _('Titel', 'Title');
  String get ascending => _('Aufsteigend', 'Ascending');
  String get descending => _('Absteigend', 'Descending');
  String get sortedByRelevance => _('Nach Relevanz sortiert', 'Sorted by relevance');
  String get inboxEmpty => _('Posteingang leer', 'Inbox zero');
  String get inboxEmptySub => _('Alles abgearbeitet. Neue Dokumente landen hier.',
      'All done. New documents will show up here.');
  String get noDocuments => _('Keine Dokumente', 'No documents');
  String get noDocumentsSearch => _('Andere Suchbegriffe versuchen.', 'Try different search terms.');
  String get documents => _('Dokumente', 'Documents');

  // Detail
  String get nothingSelected => _('Kein Dokument ausgewählt', 'No document selected');
  String get nothingSelectedSub => _(
      'Wähle links ein Dokument – oder zieh Dateien hierher, um sie hochzuladen.',
      'Pick a document on the left – or drop files here to upload them.');
  String get done => _('Erledigt', 'Done');
  String get doneShort => _('Aus Posteingang', 'Out of inbox');
  String get doneTooltip => _(
      'Dokument ist geprüft: entfernt die Posteingangs-Tags',
      'Document reviewed: removes the inbox tags');
  String get openWithSystem => _('Mit Standard-App öffnen', 'Open with default app');
  String get openInBrowser => _('In Paperless (Browser) öffnen', 'Open in Paperless (browser)');
  String get download => _('Herunterladen', 'Download');
  String get downloadArchived => _('PDF (archiviert) speichern …', 'Save PDF (archived) …');
  String get downloadOriginal => _('Original speichern …', 'Save original …');
  String get saveAs => _('Speichern als …', 'Save as');
  String get inspector => _('Informationen ein/aus', 'Toggle info panel');
  String get previewFailed => _('Vorschau nicht möglich', 'Preview not available');
  String get details => _('Details', 'Details');
  String get notes => _('Notizen', 'Notes');
  String get content => _('Inhalt', 'Content');
  String get noContent => _('Kein erkannter Text.', 'No recognized text.');
  String get title => _('Titel', 'Title');
  String get dateCreated => _('Ausstellungsdatum', 'Date created');
  String get correspondent => _('Korrespondent', 'Correspondent');
  String get documentType => _('Dokumenttyp', 'Document type');
  String get storagePath => _('Speicherpfad', 'Storage path');
  String get asn => _('Archiv-Seriennummer', 'Archive serial number');
  String get addTag => _('Tag', 'Tag');
  String get suggestions => _('Vorschläge – zum Übernehmen klicken', 'Suggestions – click to apply');
  String get customFields => _('Zusatzfelder', 'Custom fields');
  String get addField => _('Feld hinzufügen', 'Add field');
  String get added => _('Hinzugefügt am', 'Added');
  String get modified => _('Geändert am', 'Modified');
  String get originalFile => _('Originaldatei', 'Original file');
  String get pages => _('Seiten', 'Pages');
  String get fileType => _('Dateityp', 'File type');
  String get newNote => _('Neue Notiz …', 'New note …');
  String get addNote => _('Notiz hinzufügen', 'Add note');
  String get noNotes => _('Noch keine Notizen', 'No notes yet');
  String get deleteNote => _('Notiz löschen?', 'Delete note?');
  String deleteTitle(int n) => _(n == 1 ? 'Dokument löschen?' : '$n Dokumente löschen?',
      n == 1 ? 'Delete document?' : 'Delete $n documents?');
  String get deleteMessage => _(
      'Gelöschte Dokumente landen im Papierkorb und können dort wiederhergestellt werden.',
      'Deleted documents go to the trash and can be restored from there.');
  String markedDone(int n) => _(n == 1 ? 'Als erledigt markiert' : '$n als erledigt markiert',
      n == 1 ? 'Marked as done' : '$n marked as done');

  // Mehrfachauswahl
  String nDocumentsSelected(int n) => _('$n Dokumente ausgewählt', '$n documents selected');
  String get markDone => _('Posteingang: erledigt', 'Inbox: mark done');
  String get addTags => _('Tags hinzufügen …', 'Add tags …');
  String get removeTags => _('Tags entfernen …', 'Remove tags …');
  String get setCorrespondent => _('Korrespondent festlegen …', 'Set correspondent …');
  String get setDocumentType => _('Dokumenttyp festlegen …', 'Set document type …');
  String get setStoragePath => _('Speicherpfad festlegen …', 'Set storage path …');
  String bulkDone(int n) => _('$n Dokumente geändert', '$n documents updated');

  // Upload
  String uploadDocuments(int n) => _(n == 1 ? 'Dokument hochladen' : '$n Dokumente hochladen',
      n == 1 ? 'Upload document' : 'Upload $n documents');
  String get uploadMetaHint => _(
      'Alle Angaben sind optional – Paperless ordnet den Rest selbst zu.',
      'Everything is optional – Paperless assigns the rest by itself.');
  String get uploadFiles => _('Dateien hochladen …', 'Upload files …');
  String uploadingN(int n) => _(n == 1 ? 'Wird hochgeladen …' : '$n Dateien werden hochgeladen …',
      n == 1 ? 'Uploading …' : 'Uploading $n files …');
  String uploadingFile(String f) => _('Lade „$f“ hoch …', 'Uploading “$f” …');
  String processingN(int n) => _('Paperless verarbeitet $n …', 'Paperless is processing $n …');
  String uploadsFailed(int n) => _('$n Upload(s) fehlgeschlagen', '$n upload(s) failed');
  String uploadsDone(int n) => _('$n hochgeladen und verarbeitet', '$n uploaded and processed');
  String get uploads => _('Uploads', 'Uploads');
  String get noUploads => _('Keine Uploads', 'No uploads');
  String get waiting => _('Wartet', 'Waiting');
  String get uploading => _('Hochladen …', 'Uploading');
  String get processing => _('Wird von Paperless verarbeitet …', 'Being processed by Paperless …');
  String get finished => _('Fertig', 'Done');
  String get failed => _('Fehlgeschlagen', 'Failed');
  String get clearFinished => _('Abgeschlossene entfernen', 'Clear finished');
  String get dropToUpload => _('Loslassen zum Hochladen', 'Drop to upload');
  String dropAltHint(String key) => _('Mit gedrückter $key-Taste: vorher Angaben machen',
      'Hold $key to add details first');

  // Befehlspalette
  String get paletteHint => _('Dokumente, Tags, Korrespondenten oder Befehle suchen …',
      'Search documents, tags, correspondents or commands …');
  String get commands => _('Befehle', 'Commands');
  String fulltextFor(String q) => _('Volltextsuche nach „$q“', 'Full-text search for “$q”');

  // Einstellungen
  String get connection => _('Verbindung', 'Connection');
  String get signedInAs => _('Angemeldet als', 'Signed in as');
  String get appearance => _('Erscheinungsbild', 'Appearance');
  String get language => _('Sprache', 'Language');
  String get theme => _('Erscheinungsbild', 'Theme');
  String get themeSystem => _('System', 'System');
  String get themeLight => _('Hell', 'Light');
  String get themeDark => _('Dunkel', 'Dark');
  String get updates => _('Updates', 'Updates');
  String get autoUpdateCheck => _('Beim Start nach Updates suchen', 'Check for updates on launch');
  String version(String v) => _('Version $v', 'Version $v');
  String get checkForUpdates => _('Nach Updates suchen', 'Check for updates');
  String upToDate(String v) => _('$v ist die neueste Version.', '$v is the latest version.');
  String get updateCheckFailed => _('Update-Prüfung fehlgeschlagen.', 'Update check failed.');
  String get updatesUnavailable => _(
      'Update-Prüfung nicht möglich: Das GitHub-Repository ist privat. Neue Versionen bitte von der Release-Seite laden.',
      'Update check not possible: the GitHub repository is private. Please download new versions from the releases page.');
  String get shortcuts => _('Tastenkürzel', 'Keyboard shortcuts');
  String get scPalette => _('Befehlspalette', 'Command palette');
  String get scSearch => _('Suchen', 'Search');
  String get scNavigate => _('Nächstes / vorheriges Dokument', 'Next / previous document');
  String get scDone => _('Posteingang: erledigt', 'Inbox: done');
  String get scSelectAll => _('Alles auswählen', 'Select all');
  String get scSave => _('Änderungen speichern', 'Save changes');
  String get scNext => _('Nächstes Dokument', 'Next document');
  String get scPrevious => _('Vorheriges Dokument', 'Previous document');
  String get scNone => _('–', '–');
  String get scHint => _(
      'Eintrag anklicken und neue Tastenkombination drücken. Die Pfeiltasten blättern immer, Entf löscht immer, Esc hebt die Auswahl auf. '
          'Kürzel ohne ⌘/Strg/Alt wirken nicht, solange du in ein Feld tippst.',
      'Click an entry and press a new key combination. Arrow keys always browse, Delete always deletes, Esc clears the selection. '
          'Shortcuts without ⌘/Ctrl/Alt are ignored while you type in a field.');
  String get scResetAll => _('Alle zurücksetzen', 'Reset all');
  String get scPress => _('Neue Tastenkombination drücken … (Esc bricht ab)', 'Press the new key combination … (Esc cancels)');
  String get scRemove => _('Kein Kürzel', 'No shortcut');
  String scMoved(String combo, String other) =>
      _('$combo war für „$other“ belegt – dort ist jetzt kein Kürzel.', '$combo was used by “$other” – it now has none.');
  String get about => _('Über', 'About');
  String get aboutText => _('Desktop-Client für Paperless-ngx · von Walfrosch92',
      'Desktop client for Paperless-ngx · by Walfrosch92');
  String get licenses => _('Lizenzen', 'Licenses');
  String get resetApp => _('App zurücksetzen', 'Reset app');
  String get resetAppMessage => _(
      'Alle Einstellungen und Zugangsdaten werden gelöscht. Deine Dokumente in Paperless bleiben unberührt.',
      'All settings and credentials will be deleted. Your documents in Paperless are not affected.');

  // Update
  String updateAvailable(String v) => _('Version $v ist verfügbar', 'Version $v is available');
  String get whatsNew => _('Was ist neu?', 'What’s new?');
  String get installNow => _('Jetzt installieren', 'Install now');
  String get skipVersion => _('Überspringen', 'Skip');
  String get releasePage => _('Release-Seite', 'Release page');
  String get updateInstalling => _('Wird geladen – die App startet danach neu.',
      'Downloading – the app will restart afterwards.');
  String get updateFailed => _('Update fehlgeschlagen.', 'Update failed.');

  // KI (Paperless AI)
  String get askArchive => _('Archiv fragen', 'Ask your archive');
  String get askArchiveSub => _(
      'Stell Fragen in normaler Sprache – die KI von Paperless sucht passende Dokumente und nennt ihre Quellen.',
      'Ask questions in plain language – Paperless AI finds matching documents and cites its sources.');
  String get askDocument => _('Frag dieses Dokument', 'Ask this document');
  String get askDocumentSub => _('Die Antwort stützt sich nur auf dieses Dokument.',
      'The answer is based on this document only.');
  String get chatExample1 => _('Wie hoch war meine letzte Stromrechnung?', 'How much was my last electricity bill?');
  String get chatExample2 => _('Welche Versicherungen habe ich und was kosten sie?', 'Which insurance policies do I have and what do they cost?');
  String get chatExample3 => _('Wann läuft die Garantie meiner Waschmaschine ab?', 'When does my washing machine warranty expire?');
  String get chatDocExample1 => _('Fasse das Dokument kurz zusammen.', 'Summarize this document briefly.');
  String get chatDocExample2 => _('Welche Beträge und Fristen stehen darin?', 'Which amounts and deadlines does it mention?');
  String get chatDocExample3 => _('Muss ich hier etwas tun?', 'Do I need to take any action?');
  String get chatHintArchive => _('Frage an dein Archiv …', 'Ask your archive …');
  String get chatHintDocument => _('Fragen zu diesem Dokument stellen …', 'Ask about this document …');
  String get chatDisclaimer => _('KI-Antworten können falsch sein – Quellen prüfen.',
      'AI answers can be wrong – check the sources.');
  String get chatTab => _('KI', 'AI');
  String get send => _('Senden (Enter)', 'Send (Enter)');
  String get stop => _('Stopp', 'Stop');
  String get newChat => _('Neuer Chat', 'New chat');
  String get sources => _('Quellen', 'Sources');
  String get openDocument => _('Dokument öffnen', 'Open document');
  String get aiOffTitle => _('Paperless-KI ist nicht eingeschaltet', 'Paperless AI is not enabled');
  String get aiOffShort => _('Auf dem Server ausgeschaltet (ab Paperless-ngx 3.0).',
      'Disabled on the server (Paperless-ngx 3.0 or later).');
  String get aiOffMessage => _(
      'Der Chat nutzt die KI-Funktion von Paperless-ngx (ab Version 3.0). Ein Administrator schaltet sie in Paperless unter Einstellungen → KI ein oder per PAPERLESS_AI_ENABLED mit einem LLM (z. B. Ollama oder OpenAI).',
      'The chat uses the AI feature of Paperless-ngx (version 3.0 or later). An administrator enables it in Paperless under Settings → AI or via PAPERLESS_AI_ENABLED with an LLM (e.g. Ollama or OpenAI).');
  String get aiStatus => _('Paperless-KI', 'Paperless AI');
  String get aiOn => _('Eingeschaltet – Chat und KI-Vorschläge verfügbar', 'Enabled – chat and AI suggestions available');
  String get askAi => _('KI fragen', 'Ask AI');
  String get aiSuggestions => _('KI-Vorschläge', 'AI suggestions');
  String get aiThinking => _('Die KI liest das Dokument …', 'AI is reading the document …');
  String get aiNothingNew => _('Keine neuen Vorschläge.', 'No new suggestions.');
  String get newBadge => _('NEU', 'NEW');
  String get errAiDisabled => _('Die KI ist auf dem Server nicht eingeschaltet.', 'AI is not enabled on the server.');

  // Filter
  String get filter => _('Filter', 'Filter');
  String get filterTagsAll => _('Hat alle Tags …', 'Has all tags …');
  String get filterTagsAny => _('Hat einen der Tags …', 'Has any of the tags …');
  String get filterTagsNone => _('Hat keinen der Tags …', 'Has none of the tags …');
  String get filterUntagged => _('Ohne Tags', 'Without tags');
  String get filterTagged => _('Mit Tags', 'With tags');
  String get filterCorrespondentIs => _('Korrespondent ist …', 'Correspondent is …');
  String get filterCorrespondentNot => _('Korrespondent ist nicht …', 'Correspondent is not …');
  String get filterTypeIs => _('Dokumenttyp ist …', 'Document type is …');
  String get filterTypeNot => _('Dokumenttyp ist nicht …', 'Document type is not …');
  String get filterPathIs => _('Speicherpfad ist …', 'Storage path is …');
  String get filterPathNot => _('Speicherpfad ist nicht …', 'Storage path is not …');
  String get filterDates => _('Zeitraum …', 'Date range …');
  String get filterInInbox => _('Im Posteingang', 'In inbox');
  String get filterOwnerMe => _('Eigentümer: ich', 'Owner: me');
  String get filterNoOwner => _('Ohne Eigentümer', 'No owner');
  String get filterNoAsn => _('Ohne ASN', 'Without ASN');
  String get filterHasAsn => _('Mit ASN', 'With ASN');
  String get filterCustomField => _('Zusatzfeld …', 'Custom field …');
  String get cfExists => _('ist gesetzt', 'is set');
  String get cfContains => _('enthält', 'contains');
  String get cfEquals => _('entspricht', 'equals');
  String get value => _('Wert', 'Value');
  String get field => _('Feld', 'Field');
  String similarTo(String t) => _('Ähnlich wie „$t“', 'Similar to “$t”');
  String get similarDocuments => _('Ähnliche Dokumente', 'Similar documents');
  String textRule(String t) => _('Text: $t', 'Text: $t');
  String ruleN(int n) => _('Regel $n', 'Rule $n');
  String get created => _('Erstellt', 'Created');
  String get from => _('Von', 'From');
  String get to => _('Bis', 'To');
  String createdRange(String r) => _('Erstellt $r', 'Created $r');
  String addedRange(String r) => _('Hinzugefügt $r', 'Added $r');
  String fromDate(String d) => _('ab $d', 'from $d');
  String toDate(String d) => _('bis $d', 'until $d');
  String get resetFilter => _('Zurücksetzen', 'Reset');
  String get saveAsView => _('Als Ansicht speichern …', 'Save as view …');
  String get updateView => _('Ansicht aktualisieren', 'Update view');
  String get viewUpdated => _('Ansicht aktualisiert', 'View updated');
  String get viewSaved => _('Ansicht gesichert', 'View saved');
  String get viewName => _('Name der Ansicht', 'View name');
  String get showInSidebar => _('In Seitenleiste zeigen', 'Show in sidebar');

  // Verwaltung
  String get manage => _('Verwaltung', 'Manage');
  String get newObject => _('Neu', 'New');
  String get edit => _('Bearbeiten …', 'Edit …');
  String get name => _('Name', 'Name');
  String get color => _('Farbe', 'Color');
  String get inboxTag => _('Posteingangs-Tag', 'Inbox tag');
  String get inboxTagHint => _('Neue Dokumente bekommen diesen Tag automatisch.',
      'New documents get this tag automatically.');
  String get path => _('Pfad', 'Path');
  String get pathHint => _('z. B. {{ correspondent }}/{{ created_year }}/{{ title }}',
      'e.g. {{ correspondent }}/{{ created_year }}/{{ title }}');
  String get matching => _('Automatische Zuordnung', 'Automatic matching');
  String get matchPattern => _('Suchbegriff', 'Match');
  String get caseInsensitive => _('Groß-/Kleinschreibung ignorieren', 'Ignore case');
  String get matchNone => _('Keine', 'None');
  String get matchAny => _('Irgendein Wort', 'Any word');
  String get matchAll => _('Alle Wörter', 'All words');
  String get matchLiteral => _('Exakter Text', 'Exact text');
  String get matchRegex => _('Regulärer Ausdruck', 'Regular expression');
  String get matchFuzzy => _('Ungefähr (unscharf)', 'Fuzzy');
  String get matchAuto => _('Automatisch (lernt aus deinen Zuordnungen)', 'Auto (learns from your assignments)');
  String deleteObjectTitle(String n) => _('„$n“ löschen?', 'Delete “$n”?');
  String deleteObjectMessage(int n) => _(
      n == 0
          ? 'Es ist keinem Dokument zugeordnet.'
          : 'Die Zuordnung wird bei ${n == 1 ? 'einem Dokument' : '$n Dokumenten'} entfernt. Die Dokumente selbst bleiben erhalten.',
      n == 0
          ? 'It is not assigned to any document.'
          : 'It will be removed from ${n == 1 ? 'one document' : '$n documents'}. The documents themselves are kept.');
  String get showDocuments => _('Dokumente zeigen', 'Show documents');
  String get nothingYet => _('Noch nichts angelegt', 'Nothing here yet');
  String get filterList => _('Filtern …', 'Filter …');
  String get newTag => _('Neuer Tag', 'New tag');
  String get newCorrespondent => _('Neuer Korrespondent', 'New correspondent');
  String get newDocumentType => _('Neuer Dokumenttyp', 'New document type');
  String get newStoragePath => _('Neuer Speicherpfad', 'New storage path');
  String get rename => _('Umbenennen …', 'Rename …');
  String get viewsHint => _(
      'Neue Ansichten legst du in der Dokumentliste an: „Filter“ wählen, dann „Als Ansicht speichern“.',
      'Create new views in the document list: choose “Filter”, then “Save as view”.');
  String get nameRequired => _('Bitte einen Namen eingeben.', 'Please enter a name.');

  // Papierkorb
  String get trash => _('Papierkorb', 'Trash');
  String get trashSub => _(
      'Gelöschte Dokumente bleiben hier, bis die in Paperless eingestellte Frist abläuft (Standard: 30 Tage).',
      'Deleted documents stay here until the period set in Paperless expires (default: 30 days).');
  String get restore => _('Wiederherstellen', 'Restore');
  String get deleteForever => _('Endgültig löschen', 'Delete permanently');
  String get emptyTrash => _('Papierkorb leeren', 'Empty trash');
  String get trashEmpty => _('Der Papierkorb ist leer', 'The trash is empty');
  String deletedOn(String d) => _('Gelöscht am $d', 'Deleted on $d');
  String get emptyTrashMessage => _(
      'Alle Dokumente im Papierkorb werden endgültig gelöscht. Das lässt sich nicht rückgängig machen.',
      'All documents in the trash will be deleted permanently. This cannot be undone.');
  String deleteForeverTitle(int n) => _(
      n == 1 ? 'Dokument endgültig löschen?' : '$n Dokumente endgültig löschen?',
      n == 1 ? 'Delete document permanently?' : 'Delete $n documents permanently?');
  String get deleteForeverMessage =>
      _('Das lässt sich nicht rückgängig machen.', 'This cannot be undone.');
  String restored(int n) => _(n == 1 ? 'Wiederhergestellt' : '$n wiederhergestellt',
      n == 1 ? 'Restored' : '$n restored');

  // Werkzeuge
  String get rotateLeft => _('Nach links drehen', 'Rotate left');
  String get rotateRight => _('Nach rechts drehen', 'Rotate right');
  String get editPages => _('Seiten bearbeiten …', 'Edit pages …');
  String get removePassword => _('Kennwort entfernen …', 'Remove password …');
  String get reprocess => _('Erneut verarbeiten', 'Reprocess');
  String get reprocessMessage => _(
      'Paperless liest das Original erneut ein (Texterkennung). Von Hand geänderter Inhalt wird dabei ersetzt.',
      'Paperless reads the original again (OCR). Manually edited content will be replaced.');
  String get merge => _('Zusammenführen …', 'Merge …');
  String get mergeTitle => _('Dokumente zusammenführen', 'Merge documents');
  String get mergeHint => _('Die Seiten werden in dieser Reihenfolge zu einem neuen Dokument zusammengefügt.',
      'The pages are merged into a new document in this order.');
  String get metadataFrom => _('Metadaten übernehmen von', 'Take metadata from');
  String get noMetadata => _('Keinem (ohne Metadaten)', 'None (no metadata)');
  String get deleteOriginals => _('Originale danach löschen', 'Delete originals afterwards');
  String get downloadZip => _('Als ZIP herunterladen', 'Download as ZIP');
  String get zipArchived => _('Archivierte PDFs', 'Archived PDFs');
  String get zipOriginals => _('Originale', 'Originals');
  String get zipBoth => _('Beides', 'Both');
  String get processingStarted => _('In Bearbeitung …', 'Processing …');
  String get processingDone => _('Fertig verarbeitet', 'Processing finished');
  String get processingFailed => _('Verarbeitung fehlgeschlagen', 'Processing failed');
  String get pageEditorHint => _(
      'Seiten drehen, entfernen, umsortieren oder das Dokument an einer Stelle teilen.',
      'Rotate, remove or reorder pages, or split the document.');
  String pageN(int n) => _('Seite $n', 'Page $n');
  String get splitHere => _('Danach teilen', 'Split after');
  String get removePage => _('Seite entfernen', 'Remove page');
  String get keepPage => _('Seite behalten', 'Keep page');
  String get moveEarlier => _('Nach vorne', 'Move earlier');
  String get moveLater => _('Nach hinten', 'Move later');
  String get replaceOriginal => _('Original ersetzen', 'Replace original');
  String get asNewDocuments => _('Als neues Dokument anlegen', 'Create as new document');
  String get deleteOriginalAfter => _('Original danach löschen', 'Delete original afterwards');
  String pagesResult(int docs, int pages) => _(
      '${docs == 1 ? 'Ein Dokument' : '$docs Dokumente'} mit zusammen $pages ${pages == 1 ? 'Seite' : 'Seiten'}',
      '${docs == 1 ? 'One document' : '$docs documents'} with $pages ${pages == 1 ? 'page' : 'pages'} in total');
  String get noPagesLeft => _('Mindestens eine Seite muss bleiben.', 'At least one page must remain.');
  String get passwordPdfHint => _('Kennwort der PDF-Datei', 'Password of the PDF file');

  // Info, Versionen, Verlauf
  String get info => _('Info', 'Info');
  String get versions => _('Versionen', 'Versions');
  String get currentVersion => _('aktuell', 'current');
  String get originalVersion => _('Original', 'Original');
  String versionN(int n) => _('Version $n', 'Version $n');
  String get uploadVersion => _('Neue Version hochladen …', 'Upload new version …');
  String get versionLabel => _('Bezeichnung (optional)', 'Label (optional)');
  String get showVersion => _('In der Vorschau zeigen', 'Show in preview');
  String viewingVersion(String l) => _('Vorschau zeigt: $l', 'Preview shows: $l');
  String get backToCurrent => _('Aktuelle Version zeigen', 'Show current version');
  String get deleteVersion => _('Version löschen?', 'Delete version?');
  String get renameVersion => _('Bezeichnung ändern …', 'Change label …');
  String get versionUploaded => _('Neue Version wird verarbeitet …', 'New version is being processed …');
  String get technical => _('Technische Angaben', 'Technical details');
  String get fileName => _('Dateiname', 'File name');
  String get fileSize => _('Größe', 'Size');
  String get checksum => _('Prüfsumme (MD5)', 'Checksum (MD5)');
  String get archivePdf => _('Archiv-PDF', 'Archive PDF');
  String get yes => _('Ja', 'Yes');
  String get no => _('Nein', 'No');
  String get embeddedMetadata => _('Eingebettete Metadaten', 'Embedded metadata');
  String get history => _('Verlauf', 'History');
  String get historyDisabled => _(
      'Der Änderungsverlauf ist auf dem Server ausgeschaltet (PAPERLESS_AUDIT_LOG_ENABLED).',
      'The audit log is disabled on the server (PAPERLESS_AUDIT_LOG_ENABLED).');
  String get historyForbidden =>
      _('Keine Berechtigung, den Verlauf zu sehen.', 'No permission to view the history.');
  String get actionCreate => _('Erstellt', 'Created');
  String get actionUpdate => _('Geändert', 'Changed');
  String get actionDelete => _('Gelöscht', 'Deleted');
  String get noHistory => _('Noch keine Einträge', 'No entries yet');
  String get system => _('System', 'System');
  String get owner => _('Eigentümer', 'Owner');

  // Übersicht
  String get dashboard => _('Startseite', 'Dashboard');
  String get statDocuments => _('Dokumente', 'Documents');
  String get statInbox => _('Im Posteingang', 'In inbox');
  String get statCharacters => _('Zeichen erkannt', 'Characters');
  String get statTags => _('Tags', 'Tags');
  String get statCorrespondents => _('Korrespondenten', 'Correspondents');
  String get statTypes => _('Dokumenttypen', 'Document types');
  String get statPaths => _('Speicherpfade', 'Storage paths');
  String get statNextAsn => _('Nächste ASN', 'Next ASN');
  String get fileTypes => _('Dateitypen', 'File types');
  String get otherTypes => _('Sonstige', 'Other');
  String get recentlyAdded => _('Zuletzt hinzugefügt', 'Recently added');
  String get showAll => _('Alle anzeigen', 'Show all');
  String get dashboardViewsHint => _(
      'Gespeicherte Ansichten erscheinen hier, wenn „Auf Startseite zeigen“ aktiv ist (Verwaltung → Ansichten).',
      'Saved views appear here when “Show on dashboard” is on (Manage → Views).');
  String get showOnDashboard => _('Auf Startseite zeigen', 'Show on dashboard');
  String get noDocumentsHere => _('Keine Dokumente', 'No documents');

  // Freigabelinks
  String get shareLinks => _('Linkfreigaben …', 'Share links …');
  String get shareLinksTitle => _('Linkfreigaben', 'Share links');
  String get shareLinksSub => _(
      'Jeder mit dem Link kann das Dokument ohne Anmeldung herunterladen.',
      'Anyone with the link can download the document without signing in.');
  String get noShareLinks => _('Noch keine Linkfreigaben', 'No share links yet');
  String get createLink => _('Link erstellen', 'Create link');
  String get expiresIn => _('Gültig', 'Valid');
  String get never => _('unbegrenzt', 'forever');
  String days(int n) => _(n == 1 ? '1 Tag' : '$n Tage', n == 1 ? '1 day' : '$n days');
  String get fileArchived => _('Archiv-PDF', 'Archived PDF');
  String get fileOriginal => _('Original', 'Original');
  String get linkCopied => _('Link kopiert', 'Link copied');
  String get copyLink => _('Link kopieren', 'Copy link');
  String get deleteLink => _('Link löschen', 'Delete link');
  String get expired => _('abgelaufen', 'expired');
  String expiresOn(String d) => _('bis $d', 'until $d');

  // E-Mail
  String get sendEmail => _('Per E-Mail senden …', 'Send by email …');
  String get emailTitle => _('Per E-Mail senden', 'Send by email');
  String get emailTo => _('Empfänger', 'Recipients');
  String get emailToHint => _('mehrere mit Komma trennen', 'separate several with commas');
  String get emailSubject => _('Betreff', 'Subject');
  String get emailMessage => _('Nachricht', 'Message');
  String get emailUseArchive => _('Archiv-PDF statt Original senden', 'Send archived PDF instead of original');
  String get sendNow => _('Senden', 'Send');
  String get emailSent => _('E-Mail gesendet', 'Email sent');
  String get emailServerHint => _(
      'Paperless verschickt die E-Mail über den auf dem Server eingerichteten Mailserver (PAPERLESS_EMAIL_HOST).',
      'Paperless sends the email via the mail server configured on the server (PAPERLESS_EMAIL_HOST).');

  // Berechtigungen
  String get permissions => _('Berechtigungen …', 'Permissions …');
  String get permissionsTitle => _('Eigentümer und Berechtigungen', 'Owner and permissions');
  String permissionsFor(int n) =>
      _(n == 1 ? 'für 1 Dokument' : 'für $n Dokumente', n == 1 ? 'for 1 document' : 'for $n documents');
  String get noOwner => _('Kein Eigentümer (für alle sichtbar)', 'No owner (visible to everyone)');
  String get canView => _('Anzeigen', 'View');
  String get canEdit => _('Bearbeiten', 'Edit');
  String get users => _('Benutzer', 'Users');
  String get groups => _('Gruppen', 'Groups');
  String get permissionsSaved => _('Berechtigungen gespeichert', 'Permissions saved');
  String get permissionsReplaceHint => _(
      'Die Rechte ersetzen die bisherigen Rechte aller ausgewählten Dokumente.',
      'These permissions replace the existing permissions of all selected documents.');
  String get noUserAccess => _(
      'Benutzer und Gruppen können nicht gelesen werden – dafür fehlt die Berechtigung.',
      'Users and groups cannot be read – permission missing.');
  String get add => _('Hinzufügen', 'Add');
  String get readOnlyDoc => _('Nur der Eigentümer kann die Rechte ändern.', 'Only the owner can change permissions.');

  // Aufgaben und Protokolle
  String get tasks => _('Aufgaben', 'Tasks');
  String get logs => _('Protokolle', 'Logs');
  String get tasksSub => _('Hintergrundaufgaben des Servers: Verarbeitung, Prüfungen, Index.',
      'Background tasks on the server: consumption, checks, index.');
  String get noTasks => _('Keine Aufgaben', 'No tasks');
  String get markRead => _('Als gelesen markieren', 'Mark as read');
  String get markAllRead => _('Alle als gelesen markieren', 'Mark all as read');
  String get taskQueued => _('Wartet', 'Queued');
  String get taskRunning => _('Läuft', 'Running');
  String get taskDone => _('Erfolgreich', 'Succeeded');
  String get taskFailed => _('Fehlgeschlagen', 'Failed');
  String get allStates => _('Alle', 'All');
  String get logsForbidden =>
      _('Keine Berechtigung, die Protokolle zu lesen.', 'No permission to read the logs.');
  String get filterLog => _('Protokoll filtern …', 'Filter log …');
  String get onlyErrors => _('Nur Warnungen und Fehler', 'Only warnings and errors');
  String get copyText => _('Kopieren', 'Copy');
  String get autoRefresh => _('Automatisch aktualisieren', 'Auto refresh');

  // Designfarbe
  String get themeColor => _('Designfarbe', 'Theme color');
  String get themeColorDefault => _('Standard', 'Default');
  String get themeColorServer => _('Wie Weboberfläche', 'Same as web UI');
  String get themeColorServerNone => _(
      'In der Paperless-Weboberfläche ist keine Designfarbe eingestellt – es gilt die Standardfarbe.',
      'No theme color is set in the Paperless web UI – the default color is used.');
  String get themeColorCustom => _('Eigene Farbe', 'Custom color');
  String get hexColor => _('Farbcode (#rrggbb)', 'Color code (#rrggbb)');
  String get showServerLogo => _('Logo der Weboberfläche anzeigen', 'Show web UI logo');
  String get showServerLogoHint => _('Das eigene Logo aus der Paperless-Konfiguration erscheint in der Seitenleiste und auf der Startseite.',
      'The custom logo from the Paperless configuration appears in the sidebar and on the dashboard.');
  String get noServerLogo => _('In Paperless ist kein eigenes Logo eingestellt (Konfiguration → Anwendungslogo).',
      'No custom logo is set in Paperless (Configuration → Application logo).');
  String get reorderViews => _('Ansichten anordnen', 'Reorder views');
  String get collapseSidebar => _('Seitenleiste verkleinern', 'Collapse sidebar');
  String get expandSidebar => _('Seitenleiste erweitern', 'Expand sidebar');
  String uploadReady(String name) => _('„$name“ ist fertig verarbeitet.', '"$name" has been processed.');
  String uploadsReady(int n) => _('$n Dokumente sind fertig verarbeitet.', '$n documents have been processed.');
  String get editNow => _('Bearbeiten', 'Edit');
}

extension SContext on BuildContext {
  S get s => S(Localizations.localeOf(this).languageCode == 'de');
}
