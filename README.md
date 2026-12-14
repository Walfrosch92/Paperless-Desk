<p align="center"><img src="tool/icon/icon_macos.png" width="128" alt="Paperless Desk"></p>

# 🖥️ Paperless Desk

**🇩🇪 Der Desktop-Client für deine selbst gehostete [Paperless-ngx](https://github.com/paperless-ngx/paperless-ngx)-Instanz – für Windows und macOS. Dokumente hochladen, finden, ansehen, ordnen und verwalten, ohne Browser.**
**🇬🇧 The desktop client for your self-hosted [Paperless-ngx](https://github.com/paperless-ngx/paperless-ngx) – for Windows and macOS. Upload, find, view, organize and manage documents, no browser needed.**

Nachfolger des / Successor of [PaperlessUploader](https://github.com/Walfrosch92/PaperlessUploader_by_Walfrosch92).

> ⚠️ **Hinweis / Note:** Paperless Desk ist ein unabhängiges Projekt und kein offizieller Teil von Paperless-ngx; es benötigt einen eigenen, laufenden Paperless-ngx-Server. ·
> Paperless Desk is an independent project and not an official part of Paperless-ngx; it requires your own running Paperless-ngx server.

---

☕ **Unterstützung willkommen / Support appreciated**
**Wenn dir diese App Zeit spart oder du sie nützlich findest, freue ich mich über eine kleine Unterstützung.**
**If this app saves you time or you find it helpful, I’d appreciate a small contribution on [Buy Me a Coffee](https://buymeacoffee.com/walfrosch92).**

---

## ⬇️ Download

**Immer die neueste Version unter [Releases](https://github.com/Walfrosch92/Paperless-Desk/releases/latest)**
- 🪟 Windows: `PaperlessDesk-Setup.exe`
- 🍏 macOS: `PaperlessDesk.dmg`

| | Voraussetzungen / Requirements |
|---|---|
| 🪟 Windows | Windows 10 / 11, 64-Bit |
| 🍏 macOS | macOS 12 (Monterey) oder neuer, Mac mit Apple-Chip (M1 und neuer) / Apple silicon |
| 📄 Paperless | Paperless-ngx 2.x oder 3.x, API-Token oder Benutzer & Passwort / API token or username & password |
| ✨ KI / AI | Paperless-ngx 3.0+ mit eingeschalteter KI / with AI enabled (optional) |

Die App sucht selbst nach Updates und installiert sie auf Wunsch. / The app checks for updates itself and installs them on request.

---

## 🇩🇪 Deutsch

### 📥 Posteingang & Dokumente

- 📬 **Posteingang abarbeiten**: Vorschläge von Paperless (Korrespondent, Typ, Tags, Datum) mit einem Klick übernehmen,
  danach **„Aus Posteingang“** – die Posteingangs-Tags werden entfernt
- 🗂 **Dreispaltig** wie Apple Mail: Seitenleiste · Liste oder Raster · PDF-Vorschau mit Inspektor
- ✏️ **Metadaten bearbeiten**: Titel, Datum, Korrespondent, Typ, Speicherpfad, Tags, ASN, eigene Felder – Neues direkt anlegen
- ☑️ **Mehrfachauswahl** (⌘/Strg- und Umschalt-Klick): Tags, Korrespondent, Typ, Speicherpfad, Rechte, E-Mail, ZIP, löschen
- 🔎 **Volltextsuche** mit Trefferausschnitt, **Befehlspalette** (⌘/Strg+K) und **Filter** (Tags, Korrespondent, Typ,
  Speicherpfad, Zeitraum, eigene Felder, ASN, Besitzer, ähnliche Dokumente) – **als Ansicht sichern**
- 📊 **Übersicht**: Kennzahlen, Dateitypen, zuletzt hinzugefügt und deine Ansichten
- 📝 Notizen, OCR-Inhalt, Versionen, technische Angaben und **Änderungsverlauf**

### ⬆️ Hochladen

- 📂 Dateien **ins Fenster** oder **aufs Dock-Symbol** (macOS) ziehen, **Rechtsklick → „Zu Paperless hochladen“** (Windows)
  oder per Dialog mit Titel, Korrespondent, Typ und Tags
- ⏳ Die App verfolgt die Verarbeitung in Paperless und meldet Fehler wie Duplikate

### 🛠 Werkzeuge

- 📄 **PDF**: drehen, Seiten bearbeiten (drehen, entfernen, umsortieren, teilen), zusammenfügen, Passwort entfernen, neu verarbeiten
- 🔗 **Freigabelinks** mit Ablaufdatum, **per E-Mail senden** über den Paperless-Mailserver, **ZIP-Download**
- 🔐 **Besitzer & Berechtigungen** für Benutzer und Gruppen
- 🗑 **Papierkorb**: wiederherstellen oder endgültig löschen
- 🏷 **Verwaltung**: Tags, Korrespondenten, Dokumenttypen, Speicherpfade und Ansichten – mit automatischer Zuordnung
- ⚙️ **Aufgaben & Protokolle**: Hintergrundaufgaben mit Status und Fehlern, Server-Logs mit Filter

### ✨ KI (Paperless-ngx 3.0+)

- 💬 **„Archiv fragen“** – Chat über alle Dokumente mit Quellenangaben (⌘/Strg+J), Chat zu einem einzelnen Dokument
- 💡 **KI-Vorschläge** für Titel, Korrespondent, Typ, Tags und Datum – erscheint nur, wenn die KI auf dem Server an ist

### 🛡 Administration (nur für Administratoren)

- 🔀 **Workflows**: Auslöser (Verarbeitung, hinzugefügt, geändert, zeitgesteuert) und Aktionen (zuweisen, entfernen)
- 📧 **Mail**: Mail-Konten mit Verbindungstest und „Jetzt abrufen“, Mail-Regeln
- 👥 **Benutzer & Gruppen** anlegen, bearbeiten, löschen

### 🪟 Windows

**Installation:** `PaperlessDesk-Setup.exe` starten – Installation pro Benutzer, keine Administratorrechte nötig.
Da das Setup nicht signiert ist, warnt Windows SmartScreen beim ersten Start: **„Weitere Informationen“** → **„Trotzdem ausführen“**.
**Deinstallation:** unter *Einstellungen → Apps*.

### 🍏 macOS

**Installation:** DMG öffnen, `Paperless Desk` auf `Programme` ziehen, App starten.
Da die App nicht von Apple notarisiert ist, blockiert macOS den ersten Start. Dann unter
*Systemeinstellungen → Datenschutz & Sicherheit* auf **„Dennoch öffnen“** klicken – oder im Terminal:
`xattr -dr com.apple.quarantine "/Applications/Paperless Desk.app"`
**Deinstallation:** App in den Papierkorb ziehen.

### 🌐 Gemeinsamkeiten

- 🌐 Deutsch & Englisch, 🌗 hell & dunkel
- 🔒 Anmeldung per API-Token oder Benutzer & Passwort; Einstellungen des PaperlessUploader werden übernommen
- ⌨️ Tastenkürzel für alle wichtigen Befehle – frei anpassbar unter *Einstellungen → Tastaturkürzel*

---

## 🇬🇧 English

### 📥 Inbox & documents

- 📬 **Work through your inbox**: apply Paperless suggestions (correspondent, type, tags, date) with one click,
  then **"Out of inbox"** – removes the inbox tags
- 🗂 **Three panes** like Apple Mail: sidebar · list or grid · PDF preview with inspector
- ✏️ **Edit metadata**: title, date, correspondent, type, storage path, tags, ASN, custom fields – create new ones inline
- ☑️ **Multi-select** (⌘/Ctrl and Shift click): tags, correspondent, type, storage path, permissions, email, ZIP, delete
- 🔎 **Full-text search** with highlights, **command palette** (⌘/Ctrl+K) and **filters** (tags, correspondent, type,
  storage path, date range, custom fields, ASN, owner, similar documents) – **save as view**
- 📊 **Dashboard**: statistics, file types, recently added and your views
- 📝 Notes, OCR content, versions, technical details and **history**

### ⬆️ Upload

- 📂 Drop files **into the window** or **onto the Dock icon** (macOS), **right-click → "Upload to Paperless"** (Windows)
  or use the dialog with title, correspondent, type and tags
- ⏳ The app follows processing in Paperless and reports errors such as duplicates

### 🛠 Tools

- 📄 **PDF**: rotate, edit pages (rotate, remove, reorder, split), merge, remove password, reprocess
- 🔗 **Share links** with expiry, **send by email** via the Paperless mail server, **ZIP download**
- 🔐 **Owner & permissions** for users and groups
- 🗑 **Trash**: restore or delete permanently
- 🏷 **Manage**: tags, correspondents, document types, storage paths and views – with automatic matching
- ⚙️ **Tasks & logs**: background tasks with status and errors, server logs with filter

### ✨ AI (Paperless-ngx 3.0+)

- 💬 **"Ask the archive"** – chat across all documents with sources (⌘/Ctrl+J), chat about a single document
- 💡 **AI suggestions** for title, correspondent, type, tags and date – only shown when AI is enabled on the server

### 🛡 Administration (administrators only)

- 🔀 **Workflows**: triggers (consumption, added, updated, scheduled) and actions (assignment, removal)
- 📧 **Mail**: mail accounts with connection test and "Process now", mail rules
- 👥 **Users & groups**: create, edit, delete

### 🪟 Windows

**Installation:** Run `PaperlessDesk-Setup.exe` – per-user installation, no administrator rights required.
The setup is not signed, so Windows SmartScreen warns on first launch: **"More info"** → **"Run anyway"**.
**Uninstall:** under *Settings → Apps*.

### 🍏 macOS

**Installation:** Open the DMG, drag `Paperless Desk` onto `Applications`, launch the app.
The app is not notarized by Apple, so macOS blocks the first launch. Click **"Open Anyway"** under
*System Settings → Privacy & Security* – or run in Terminal:
`xattr -dr com.apple.quarantine "/Applications/Paperless Desk.app"`
**Uninstall:** drag the app to the Trash.

### 🌐 Shared Features

- 🌐 English & German, 🌗 light & dark
- 🔒 Sign in with API token or username & password; PaperlessUploader settings are picked up
- ⌨️ Keyboard shortcuts for all main commands – fully customizable under *Settings → Keyboard shortcuts*

---

## 🛠 Bauen / Building

Releases werden von **GitHub Actions** gebaut (`.github/workflows/bauen.yml`) /
Releases are built by **GitHub Actions**:

1. Version in der Datei `VERSION` erhöhen (z. B. `1.0.0` → `1.1.0`) und pushen. /
   Increase the version in `VERSION` and push.
2. *Actions* → **„Bauen und veröffentlichen“** → *Run workflow*. /
   *Actions* → **"Bauen und veröffentlichen"** → *Run workflow*.
3. Der Workflow baut `PaperlessDesk-Setup.exe` (Flutter + Inno Setup) und `PaperlessDesk.dmg` und veröffentlicht das Release `v<VERSION>`. /
   The workflow builds both files and publishes release `v<VERSION>`.

Lokal / Local:

| | Voraussetzungen / Requirements | Befehl / Command |
|---|---|---|
| 🍏 macOS | Flutter 3.50+, Xcode | `flutter run -d macos` · `macos/make_dmg.sh` |
| 🪟 Windows | Flutter 3.50+, Visual Studio 2022 (C++), [Inno Setup 6.3+](https://jrsoftware.org/isdl.php) | `flutter run -d windows` |

Tests:

```bash
flutter test test                     # Logik / logic
python3 tool/mock_paperless/make_samples.py
python3 tool/mock_paperless/server.py 8765 &
flutter test integration_test -d macos --dart-define=SNAPSHOT_DIR=/tmp/shots   # ganze App gegen Paperless-Simulator / full app against a Paperless simulator
```

Aufbau / Structure:
- `lib/core` – Paperless-API, Zustand (Riverpod), Einstellungen, Updates / API, state, settings, updates
- `lib/features` – Oberfläche: Einrichtung, Dokumente, Upload, Suche, KI, Übersicht, Verwaltung, Administration / UI
- `lib/design` – Farben und Typografie / colors and typography
- `macos/`, `windows/` – native Teile: Dock-Ablage, Kontextmenü, Installer / native parts: Dock drop, context menu, installer
- `tool/` – Paperless-Simulator, App-Symbol / Paperless simulator, app icon
