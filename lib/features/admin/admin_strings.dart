import '../../l10n/strings.dart';

/// Texte der Administration.
extension AdminStrings on S {
  String _t(String de, String en) => this.de ? de : en;

  String get admin => _t('Administration', 'Administration');
  String get adminSub => _t(
    'Nur für Administratoren sichtbar.',
    'Only visible to administrators.',
  );
  String get workflows => _t('Arbeitsabläufe', 'Workflows');
  String get mail => _t('E-Mail', 'Mail');
  String get usersGroups => _t('Benutzer & Gruppen', 'Users & groups');
  String get newWorkflow => _t('Neuer Arbeitsablauf', 'New workflow');
  String get editWorkflow => _t('Arbeitsablauf bearbeiten', 'Edit workflow');
  String get noWorkflows => _t('Noch keine Arbeitsabläufe', 'No workflows yet');
  String get order => _t('Reihenfolge', 'Order');
  String get enabled => _t('Aktiviert', 'Enabled');
  String get triggers => _t('Auslöser', 'Triggers');
  String get actions => _t('Aktionen', 'Actions');
  String get addTrigger => _t('Auslöser hinzufügen', 'Add trigger');
  String get addAction => _t('Aktion hinzufügen', 'Add action');
  String get trigConsumption =>
      _t('Verarbeitung gestartet', 'Consumption started');
  String get trigAdded => _t('Dokument hinzugefügt', 'Document added');
  String get trigUpdated => _t('Dokument aktualisiert', 'Document updated');
  String get trigScheduled => _t('Geplant', 'Scheduled');
  String get sources => _t('Quellen', 'Sources');
  String get srcFolder => _t('Importordner', 'Consume folder');
  String get srcApi => _t('API-Upload', 'API upload');
  String get srcMail => _t('E-Mail-Abruf', 'Mail fetch');
  String get srcWeb => _t('Weboberfläche', 'Web UI');
  String get filterFilename =>
      _t('Dateiname (Muster, z. B. *.pdf)', 'File name (pattern, e.g. *.pdf)');
  String get filterPath => _t('Pfad (Muster)', 'Path (pattern)');
  String get filterHasTags =>
      _t('Hat beliebige dieser Tags', 'Has any of these tags');
  String get contentMatch => _t('Inhalt', 'Content');
  String get offsetDays => _t('Verzögerung (Tage)', 'Offset days');
  String get dateField => _t('Bezugsdatum', 'Date field');
  String get recurring => _t('Wiederkehrend', 'Recurring');
  String get intervalDays => _t('alle … Tage', 'every … days');
  String get actAssign => _t('Zuordnung', 'Assignment');
  String get actRemove => _t('Entfernung', 'Removal');
  String get actEmail => _t('E-Mail', 'Email');
  String get actWebhook => _t('Webhook', 'Webhook');
  String get actOther => _t('Weitere Aktion', 'Other action');
  String get editInWeb => _t(
    'Diese Aktion wird unverändert übernommen. Bearbeiten in der Weboberfläche.',
    'This action is kept unchanged. Edit it in the web interface.',
  );
  String get assignTitle => _t(
    'Titel (Platzhalter wie {correspondent} möglich)',
    'Title (placeholders like {correspondent} allowed)',
  );
  String get removeAllTags => _t('Alle Tags entfernen', 'Remove all tags');
  String get removeTheseTags => _t('Diese Tags entfernen', 'Remove these tags');
  String get removeCorrespondent =>
      _t('Korrespondent entfernen', 'Remove correspondent');
  String get removeDocType =>
      _t('Dokumenttyp entfernen', 'Remove document type');
  String get removeStoragePath =>
      _t('Speicherpfad entfernen', 'Remove storage path');
  String get removeOwner => _t('Eigentümer entfernen', 'Remove owner');
  String get removePermissions =>
      _t('Alle Rechte entfernen', 'Remove all permissions');
  String get choose => _t('Auswählen …', 'Choose …');
  String get none => _t('–', '–');
  String get openWeb => _t('Im Browser öffnen', 'Open in browser');
  String deleteQuestion(String name) =>
      _t('„$name“ löschen?', 'Delete “$name”?');
  String get cannotUndo =>
      _t('Das kann nicht rückgängig gemacht werden.', 'This cannot be undone.');
  String get saved => _t('Gespeichert', 'Saved');

  // Mail
  String get mailAccounts => _t('E-Mail-Konten', 'Mail accounts');
  String get mailRules => _t('E-Mail-Regeln', 'Mail rules');
  String get newAccount => _t('Neues Konto', 'New account');
  String get newRule => _t('Neue Regel', 'New rule');
  String get noAccounts => _t('Noch keine E-Mail-Konten', 'No mail accounts yet');
  String get noRules => _t('Noch keine E-Mail-Regeln', 'No mail rules yet');
  String get imapServer => _t('IMAP-Server', 'IMAP server');
  String get port => _t('Port', 'Port');
  String get security => _t('Verschlüsselung', 'Security');
  String get secNone => _t('Keine', 'None');
  String get username => _t('Benutzername', 'Username');
  String get password => _t('Kennwort', 'Password');
  String get passwordKeep =>
      _t('leer lassen = unverändert', 'leave empty to keep');
  String get charset => _t('Zeichensatz', 'Character set');
  String get testConnection => _t('Verbindung testen', 'Test connection');
  String get connectionOk =>
      _t('Verbindung erfolgreich', 'Connection successful');
  String get processNow => _t('Jetzt abrufen', 'Process now');
  String get processStarted => _t('Abruf gestartet', 'Processing started');
  String get oauthAccount => _t(
    'OAuth-Konto (Gmail/Outlook) – die Anmeldung erneuerst du über „Gmail/Outlook verbinden“.',
    'OAuth account (Gmail/Outlook) – renew the sign-in via "Connect Gmail/Outlook".',
  );
  String get account => _t('Konto', 'Account');
  String get folder => _t('Ordner', 'Folder');
  String get filterFrom => _t('Absender enthält', 'From contains');
  String get filterTo => _t('Empfänger enthält', 'To contains');
  String get filterSubject => _t('Betreff enthält', 'Subject contains');
  String get filterBody => _t('Text enthält', 'Body contains');
  String get maxAge => _t('Maximales Alter (Tage)', 'Maximum age (days)');
  String get attachmentType => _t('Anhänge', 'Attachments');
  String get attOnlyAttachments => _t('Nur Anhänge', 'Only attachments');
  String get attEverything =>
      _t('Alle Dateien inkl. eingebetteter', 'All files incl. inline');
  String get scope => _t('Verarbeitungsumfang', 'Consumption scope');
  String get scopeAttachments => _t('Nur Anhänge', 'Only attachments');
  String get scopeEml => _t('Ganze Mail als .eml', 'Full mail as .eml');
  String get scopeEverything => _t('Mail und Anhänge', 'Mail and attachments');
  String get afterwards => _t('Danach mit der Mail', 'Afterwards');
  String get mailDelete => _t('Löschen', 'Delete');
  String get mailMove => _t('In Ordner verschieben', 'Move to folder');
  String get mailRead => _t('Als gelesen markieren', 'Mark as read');
  String get mailFlag => _t('Markieren (Flag)', 'Flag');
  String get mailTag => _t('Schlagwort setzen', 'Tag with keyword');
  String get actionParameter =>
      _t('Ordner bzw. Schlagwort', 'Folder or keyword');
  String get titleFrom => _t('Titel aus', 'Title from');
  String get titleSubject => _t('Betreff', 'Subject');
  String get titleFilename => _t('Dateiname', 'File name');
  String get titleNone => _t('Nicht setzen', 'Do not assign');
  String get correspondentFrom => _t('Korrespondent aus', 'Correspondent from');
  String get corrNothing => _t('Nicht setzen', 'Do not assign');
  String get corrEmail => _t('Absender-Adresse', 'Sender address');
  String get corrName => _t('Absender-Name', 'Sender name');
  String get corrCustom => _t('Fester Korrespondent', 'Fixed correspondent');
  String get ownerFromRule => _t(
    'Eigentümer der Regel als Dokumenteigentümer',
    'Rule owner becomes document owner',
  );

  // Benutzer
  String get newUser => _t('Neuer Benutzer', 'New user');
  String get newGroup => _t('Neue Gruppe', 'New group');
  String get firstName => _t('Vorname', 'First name');
  String get lastName => _t('Nachname', 'Last name');
  String get email => _t('E-Mail', 'Email');
  String get active => _t('Aktiv', 'Active');
  String get superuser =>
      _t('Administrator (alle Rechte)', 'Superuser (all permissions)');
  String get staff => _t('Zugang zur Django-Verwaltung', 'Django admin access');
  String get groupName => _t('Name der Gruppe', 'Group name');
  String get you => _t('du', 'you');
  String get inactive => _t('inaktiv', 'inactive');
  String nUsers(int n) =>
      _t(n == 1 ? '1 Benutzer' : '$n Benutzer', n == 1 ? '1 user' : '$n users');

  // Globale Rechte (wie Weboberfläche)
  String get permissionsGlobal => _t('Berechtigungen', 'Permissions');
  String get permissionsGlobalHint => _t(
    'Globale Rechte für alle Objekte dieser Art. Ausgegraute Häkchen kommen aus einer Gruppe.',
    'Global permissions for all objects of a type. Greyed-out checks are inherited from a group.',
  );
  String get permAll => _t('Alle', 'All');
  String get permView => _t('Anzeigen', 'View');
  String get permAdd => _t('Hinzufügen', 'Add');
  String get permChange => _t('Bearbeiten', 'Change');
  String get permDelete => _t('Löschen', 'Delete');
  String permType(String model) => switch (model) {
    'document' => _t('Dokument', 'Document'),
    'tag' => _t('Tag', 'Tag'),
    'correspondent' => _t('Korrespondent', 'Correspondent'),
    'documenttype' => _t('Dokumenttyp', 'Document Type'),
    'storagepath' => _t('Speicherpfad', 'Storage Path'),
    'savedview' => _t('Gespeicherte Ansicht', 'Saved View'),
    'paperlesstask' => _t('Aufgabe', 'Task'),
    'applicationconfiguration' => _t('Anwendungskonfiguration', 'App Config'),
    'uisettings' => _t('UI-Einstellungen', 'UI Settings'),
    'logentry' => _t('Verlauf', 'History'),
    'note' => _t('Notiz', 'Note'),
    'mailaccount' => _t('E-Mail-Konto', 'Mail Account'),
    'mailrule' => _t('E-Mail-Regel', 'Mail Rule'),
    'user' => _t('Benutzer', 'User'),
    'group' => _t('Gruppe', 'Group'),
    'sharelink' => _t('Linkfreigabe', 'Share Link'),
    'customfield' => _t('Zusatzfeld', 'Custom Field'),
    'workflow' => _t('Arbeitsablauf', 'Workflow'),
    'processedmail' => _t('Verarbeitete E-Mail', 'Processed Mail'),
    _ => model,
  };

  // Systemzustand
  String get system => _t('System', 'System');
  String get systemStatus => _t('Systemstatus', 'System Status');
  String get environment => _t('Umgebung', 'Environment');
  String get paperlessVersion => _t('Paperless-ngx-Version', 'Paperless-ngx Version');
  String get installType => _t('Installationsart', 'Install Type');
  String get serverOs => _t('Server-Betriebssystem', 'Server OS');
  String get mediaStorage => _t('Medienspeicher', 'Media Storage');
  String storageFree(String avail, String total) =>
      _t('$avail frei von $total', '$avail available of $total');
  String get database => _t('Datenbank', 'Database');
  String get dbStatus => _t('Status', 'Status');
  String get migrations => _t('Migrationen', 'Migration Status');
  String get migrationsOk => _t('Aktuell', 'Up to date');
  String nPendingMigrations(int n) => _t('$n ausstehend', '$n pending');
  String get tasksQueue => _t('Aufgabenwarteschlange', 'Tasks Queue');
  String get redisStatus => _t('Redis-Status', 'Redis Status');
  String get celeryStatus => _t('Celery-Status', 'Celery Status');
  String get health => _t('Zustand', 'Health');
  String get searchIndex => _t('Suchindex', 'Search Index');
  String get classifier => _t('Klassifikator', 'Classifier');
  String get sanityChecker => _t('Integritätsprüfung', 'Sanity Checker');
  String lastRun(String when) => _t('Zuletzt: $when', 'Last run: $when');
  String get runNow => _t('Jetzt ausführen', 'Run Task');
  String get taskStarted => _t('Aufgabe gestartet – Ergebnis unter Aufgaben.', 'Task started – see Tasks for the result.');
  String get statusOk => _t('OK', 'OK');
  String get statusError => _t('Fehler', 'Error');
  String get statusWarning => _t('Warnung', 'Warning');
}
