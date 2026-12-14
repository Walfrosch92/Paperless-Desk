/// Name und Herkunft der App an einer Stelle – beim Umbenennen nur hier
/// (plus Bundle-ID/Fenstertitel in macos/ und windows/) ändern.
class AppInfo {
  static const name = 'Paperless Desk';

  /// GitHub-Repo für die Update-Prüfung (Releases).
  static const repo = 'Walfrosch92/Paperless-Desk';

  /// Dateinamen der Release-Dateien.
  static const windowsAsset = 'PaperlessDesk-Setup.exe';
  static const macAsset = 'PaperlessDesk.dmg';

  /// Ordnername für Einstellungen (Application Support / %APPDATA%).
  static const configDirName = 'Paperless Desk';

  /// Alte Uploader-App – deren Einstellungen werden beim ersten Start
  /// angeboten.
  static const legacyConfigDirName = 'PaperlessUploader';
}
