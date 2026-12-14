# Paperless Desk

Desktop-Client für [Paperless-ngx](https://github.com/paperless-ngx/paperless-ngx) – für **Windows 10/11 (x64)** und **macOS 12+ auf Apple-Chips**.
Nachfolger des [Paperless Uploader](https://github.com/Walfrosch92/PaperlessUploader_by_Walfrosch92): Dokumente nicht nur hochladen, sondern auch finden, ansehen und ordnen.

> Paperless Desk ist ein unabhängiges Projekt und kein offizieller Teil von Paperless-ngx.

## Funktionen

- **Posteingang abarbeiten**: Vorschläge von Paperless (Korrespondent, Typ, Tags, Datum) mit einem Klick übernehmen, mit **E** als erledigt markieren
- **Dreispaltig** wie Apple Mail: Seitenleiste (Posteingang, Ansichten, Tags, Korrespondenten, Typen, Speicherpfade) · Liste oder Raster · PDF-Vorschau mit Inspektor
- **Metadaten bearbeiten**: Titel, Datum, Korrespondent, Typ, Speicherpfad, Tags, ASN, eigene Felder – neue Tags/Korrespondenten direkt anlegen
- **Mehrfachauswahl** (⌘/Strg- und Umschalt-Klick): Tags hinzufügen/entfernen, Korrespondent/Typ/Speicherpfad setzen, erledigt, löschen
- **Volltextsuche** mit Trefferausschnitt, **Befehlspalette** (⌘/Strg+K) über Dokumente, Tags, Korrespondenten und Befehle
- **Gespeicherte Ansichten** aus Paperless in der Seitenleiste
- **Hochladen**: Dateien ins Fenster ziehen, aufs Dock-Symbol ziehen (macOS), Rechtsklick → „Zu Paperless hochladen“ (Windows) oder per Dialog mit Angaben;
  die App verfolgt die Verarbeitung in Paperless und zeigt Fehler wie Duplikate an
- Notizen, OCR-Inhalt, Herunterladen (PDF/Original), mit Standard-App öffnen
- **KI (Paperless AI, ab Paperless-ngx 3.0)**: „Archiv fragen“ – Chat über alle Dokumente mit Quellenangaben (⌘/Strg+J),
  Chat zu einem einzelnen Dokument im Inspektor, **KI-Vorschläge** für Titel, Korrespondent, Typ, Tags und Datum
  (noch nicht vorhandene Tags/Korrespondenten/Typen werden auf Klick angelegt). Erscheint nur, wenn die KI auf dem Server eingeschaltet ist.
- **Filter** über der Liste: Tags (alle/einer/keiner), Korrespondent, Typ, Speicherpfad, Zeitraum, eigene Felder, ASN, Besitzer,
  „ähnliche Dokumente“ – und **als Ansicht sichern** bzw. bestehende Ansicht aktualisieren
- **Verwaltung**: Tags, Korrespondenten, Dokumenttypen, Speicherpfade (Name, Farbe, Posteingangs-Tag, Pfadmuster,
  automatische Zuordnung) und gespeicherte Ansichten anlegen, bearbeiten, löschen – auch per Rechtsklick in der Seitenleiste
- **Papierkorb**: wiederherstellen, endgültig löschen, leeren
- **PDF-Werkzeuge**: drehen, Seiten bearbeiten (drehen, entfernen, umsortieren, teilen), zusammenfügen, Passwort entfernen,
  neu verarbeiten, mehrere Dokumente als ZIP herunterladen
- **Info-Tab**: Versionen (Paperless ≥ 3.0: neue Version hochladen, ältere ansehen, benennen, löschen), technische Angaben,
  Änderungsverlauf
- Anmeldung per **API-Token oder Benutzer/Passwort**; Einstellungen des alten Uploaders werden erkannt
- Deutsch/Englisch, hell/dunkel, Updates aus der App (GitHub-Releases)

### Tastatur

| ⌘/Strg+K | Befehlspalette | ↑ ↓ / J K | Nächstes/vorheriges Dokument |
|---|---|---|---|
| ⌘/Strg+F | Suchen | E | Posteingang: erledigt |
| ⌘/Strg+O | Hochladen | ⌘/Strg+S | Änderungen sichern |
| ⌘/Strg+I | Inspektor ein/aus | ⌘/Strg+A | Alle auswählen |
| ⌘/Strg+R | Neu laden | ⌘⌫ / Entf | Löschen |

## Design

„Ruhige Werkbank“: Die Dokumente sind der Inhalt, die Oberfläche tritt zurück. Ein gedecktes Tinten-Grün (`#2F6B5A`) als Akzent,
neutrale Flächen (Seitenleiste, Liste, Leinwand hinter der Vorschau, Inspektor), Systemschriften (SF Pro / Segoe UI), kompakte Desktop-Dichte.
Tags erscheinen in ihren Paperless-Farben. Unter macOS ist die Titelleiste durchsichtig, die Ampel-Knöpfe liegen über der Seitenleiste.
Alles Gestalterische steht in `lib/design/theme.dart`.

## Aufbau

```
lib/
  core/api        Paperless-API (dio), Modelle, Filter gespeicherter Ansichten
  core/state      Riverpod: Sitzung, Stammdaten, Liste/Auswahl, Upload-Warteschlange
  core/storage    Einstellungen + Token (Windows: DPAPI, macOS: Datei 0600 – siehe Kommentar)
  core/platform   Dateien von außen (Dock / Kontextmenü)
  core/update     Update über GitHub-Releases
  design/         Farben, Flächen, Typografie
  features/       setup · shell · documents · upload · search · settings
macos/Runner      AppDelegate (Dock-Ablage), transparente Titelleiste, keine Sandbox
windows/runner    eine Instanz: weitere Starts reichen Dateien per WM_COPYDATA weiter
windows/installer Inno-Setup-Skript (Kontextmenü, Installation pro Benutzer)
tool/             Paperless-Simulator, Symbol-Erzeugung
```

## Entwickeln

```bash
flutter run -d macos            # oder -d windows
flutter test test               # Logik-Tests

# Durchgang durch die echte App gegen einen Paperless-Simulator:
python3 tool/mock_paperless/make_samples.py
python3 tool/mock_paperless/server.py 8765 &
flutter test integration_test -d macos --dart-define=SNAPSHOT_DIR=/tmp/shots
```

Der Simulator akzeptiert den Token `testtoken` bzw. Benutzer `michael` / Passwort `geheim`.
Er simuliert auch die Paperless-KI (Chat-Stream mit Quellen, KI-Vorschläge); mit `MOCK_AI=0` ist sie ausgeschaltet.
App-Symbol neu erzeugen: `tool/icon/make_icons.sh`.

## Bauen und veröffentlichen

Wie beim Uploader über GitHub Actions (`.github/workflows/bauen.yml`): `VERSION` erhöhen, pushen,
*Actions → „Bauen und veröffentlichen“ → Run workflow*. Ergebnis: Release mit `PaperlessDesk-Setup.exe` und `PaperlessDesk.dmg`.
Lokal (Mac): `macos/make_dmg.sh`.

Die Apps sind nicht signiert: Windows SmartScreen → „Weitere Informationen“ → „Trotzdem ausführen“;
macOS → *Systemeinstellungen → Datenschutz & Sicherheit → „Dennoch öffnen“*.
