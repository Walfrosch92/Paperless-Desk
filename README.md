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

## 📸 Screenshots

<p align="center"><img src="docs/screenshots/detail.png" width="860" alt="Posteingang mit Dokument / Inbox with document"></p>

| Startseite / Dashboard | Archiv fragen / Ask your archive |
|---|---|
| <img src="docs/screenshots/dashboard.png" alt="Startseite / Dashboard"> | <img src="docs/screenshots/chat.png" alt="Archiv fragen / Ask your archive"> |

<p align="center"><img src="docs/screenshots/dark.png" width="860" alt="Dunkles Design / Dark mode"></p>

<sub>Beispieldaten / Sample data</sub>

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
- ⚡ **Posteingang-Modus**: Dokument für Dokument per Tastatur – Vorschläge übernehmen (⌘/Strg+⇧+V),
  **erledigt & weiter** (⌘/Strg+↵), überspringen (⌘/Strg+→)
- 🗂 **Dreispaltig** wie Apple Mail: Seitenleiste · Liste, Raster oder Tabelle · PDF-Vorschau mit Inspektor;
  erneuter Klick auf das offene Dokument schließt die Ansicht
- ✏️ **Metadaten bearbeiten**: Titel, Datum, Korrespondent, Typ, Speicherpfad, Tags, ASN, eigene Felder – Neues direkt anlegen;
  **OCR-Inhalt** bearbeiten; bei ungespeicherten Änderungen fragt die App nach (**Speichern** / **Verwerfen**)
- ☑️ **Mehrfachauswahl** (⌘/Strg- und Umschalt-Klick): Tags, Korrespondent, Typ, Speicherpfad, Rechte, E-Mail, ZIP, löschen –
  mit Anzeige, wie viele der ausgewählten Dokumente einen Tag oder Korrespondenten schon haben („3 von 5“)
- 🔎 **Volltextsuche** mit Trefferausschnitt – die **Treffer werden im PDF markiert** (springen mit ‹ ›),
  **Befehlspalette** (⌘/Strg+K) und **Filter** (Tags, Korrespondent, Typ, Speicherpfad, Zeitraum, eigene Felder, ASN,
  Besitzer, ähnliche Dokumente) – **als Ansicht sichern**
- 📊 **Übersicht**: Kennzahlen, Dateitypen, zuletzt hinzugefügt und deine Ansichten
- 📝 Notizen, Versionen, technische Angaben und **Änderungsverlauf**
- 🫳 **Herausziehen**: Dokument aus der Liste direkt in Finder/Explorer, Mail oder auf den Schreibtisch ziehen

### ⬆️ Hochladen

- 📂 Dateien **ins Fenster**, **aufs Dock-Symbol** oder **aufs Menüleisten-Symbol** (macOS) ziehen,
  **Rechtsklick → „Zu Paperless hochladen“** (Windows-Explorer, macOS-Finder unter *Dienste*)
  oder per Dialog mit Titel, Korrespondent, Typ und Tags
- ⏳ Die App verfolgt die Verarbeitung in Paperless (live, wenn der Server es zulässt) und meldet Fehler wie Duplikate
- 🖨 **Direkt scannen** (macOS: Image Capture, Windows: WIA) und **Ordner überwachen** – neue Dateien werden automatisch hochgeladen
- 🔔 **Mitteilung**, wenn ein Dokument fertig ist – ein Klick öffnet es zum Bearbeiten
- 📌 **Symbol in Menüleiste bzw. Taskleiste**: Hochladen, Scannen, Suchen und laufende Uploads, ohne das Hauptfenster

### 🛠 Werkzeuge

- 📄 **PDF**: drehen, Seiten bearbeiten (drehen, entfernen, umsortieren, teilen), zusammenfügen, Passwort entfernen, neu verarbeiten
- 🔗 **Freigabelinks** mit Ablaufdatum, **per E-Mail senden** über den Paperless-Mailserver, **ZIP-Download**
- 🔐 **Besitzer & Berechtigungen** für Benutzer und Gruppen
- 🗑 **Papierkorb**: wiederherstellen oder endgültig löschen
- 🖨 **Drucken** und Dokument **in eigenem Fenster** öffnen
- 🏷 **Verwaltung**: Tags, Korrespondenten, Dokumenttypen, Speicherpfade, Ansichten und Zusatzfelder – mit automatischer
  Zuordnung; **mehrere auf einmal löschen oder mit Berechtigungen versehen**; **Speicherpfad an einem Beispieldokument testen**;
  Anzeige und Spalten je Ansicht
- ⚙️ **Aufgaben & Protokolle**: Hintergrundaufgaben mit Status und Fehlern, Server-Logs mit Filter
- ✈️ **Offline lesen**: die zuletzt geöffneten Dokumente (höchstens 20 / 300 MB) und alle als „Offline verfügbar“
  markierten bleiben ohne Verbindung lesbar

### ✨ KI (Paperless-ngx 3.0+)

- 💬 **„Archiv fragen“** – Chat über alle Dokumente mit Quellenangaben (⌘/Strg+J), Chat zu einem einzelnen Dokument
- 💡 **KI-Vorschläge** für Titel, Korrespondent, Typ, Tags und Datum – erscheint nur, wenn die KI auf dem Server an ist

### 🛡 Administration (nur für Administratoren)

- 🔀 **Workflows**: Auslöser (Verarbeitung, hinzugefügt, geändert, zeitgesteuert) und Aktionen (zuweisen, entfernen, E-Mail, Webhook)
- 📧 **Mail**: Mail-Konten (auch Gmail/Outlook per OAuth) mit Verbindungstest und „Jetzt abrufen“, Mail-Regeln mit Liste der verarbeiteten E-Mails
- 🔧 **Konfiguration**: OCR, Barcodes, Titel und Logo der Anwendung
- 👥 **Benutzer & Gruppen** anlegen, bearbeiten, löschen – mit globalen Berechtigungen
- 🩺 **Systemstatus**: Speicher, Datenbank, Suchindex, Klassifikator, Integritätsprüfung
- 🆕 **Hinweis auf eine neue Paperless-ngx-Version** des Servers

### 🪟 Windows

**Installation:** `PaperlessDesk-Setup.exe` starten – Installation pro Benutzer, keine Administratorrechte nötig.
Da das Setup nicht signiert ist, warnt Windows SmartScreen beim ersten Start: **„Weitere Informationen“** → **„Trotzdem ausführen“**.
**Deinstallation:** unter *Einstellungen → Apps*.

### 🍏 macOS

**Installation:** DMG öffnen, `Paperless Desk` auf `Programme` ziehen, App starten.
Die App ist mit einer Apple-Developer-ID **signiert und von Apple notarisiert** – sie startet ohne Warnung.
**Deinstallation:** App in den Papierkorb ziehen.

### 🌐 Gemeinsamkeiten

- 🌐 Deutsch & Englisch, 🌗 hell & dunkel – Begriffe wie in der Paperless-Weboberfläche
- 🎨 Designfarbe wie in der Weboberfläche oder frei wählbar; das eigene Logo des Servers erscheint in Seitenleiste und Startseite
- 🗂 Liste, Raster oder Tabelle; schmale Seitenleiste; Ansichten auf Startseite und Seitenleiste sortierbar
- 🔒 Anmeldung per API-Token oder Benutzer & Passwort; Einstellungen des PaperlessUploader werden übernommen
- 🔀 **Mehrere Server** speichern und mit einem Klick wechseln (Menü unten in der Seitenleiste)
- 👤 **Eigenes Profil**: Name, E-Mail, Kennwort, neues API-Token, Zwei-Faktor-Authentifizierung
- 🔍 **Globale Suche** über Dokumente, Ansichten, Stammdaten und Admin-Objekte – auch **systemweit per Tastenkürzel** (z. B. ⌃⌥P)
- ⌨️ Tastenkürzel für alle wichtigen Befehle – frei anpassbar unter *Einstellungen → Tastenkürzel*

---

## 🇬🇧 English

### 📥 Inbox & documents

- 📬 **Work through your inbox**: apply Paperless suggestions (correspondent, type, tags, date) with one click,
  then **"Out of inbox"** – removes the inbox tags
- ⚡ **Inbox mode**: document by document from the keyboard – apply suggestions (⌘/Ctrl+⇧+V),
  **done & next** (⌘/Ctrl+↵), skip (⌘/Ctrl+→)
- 🗂 **Three panes** like Apple Mail: sidebar · list, grid or table · PDF preview with inspector;
  clicking the open document again closes it
- ✏️ **Edit metadata**: title, date, correspondent, type, storage path, tags, ASN, custom fields – create new ones inline;
  edit the **OCR content**; the app asks about unsaved changes (**Save** / **Discard**)
- ☑️ **Multi-select** (⌘/Ctrl and Shift click): tags, correspondent, type, storage path, permissions, email, ZIP, delete –
  showing how many of the selected documents already have a tag or correspondent ("3 of 5")
- 🔎 **Full-text search** with highlights – **matches are highlighted in the PDF** (jump with ‹ ›),
  **command palette** (⌘/Ctrl+K) and **filters** (tags, correspondent, type, storage path, date range, custom fields, ASN,
  owner, similar documents) – **save as view**
- 📊 **Dashboard**: statistics, file types, recently added and your views
- 📝 Notes, versions, technical details and **history**
- 🫳 **Drag out**: drag a document from the list straight into Finder/Explorer, Mail or onto the desktop

### ⬆️ Upload

- 📂 Drop files **into the window**, **onto the Dock icon** or **onto the menu bar icon** (macOS),
  **right-click → "Upload to Paperless"** (Windows Explorer, macOS Finder under *Services*)
  or use the dialog with title, correspondent, type and tags
- ⏳ The app follows processing in Paperless (live when the server allows it) and reports errors such as duplicates
- 🖨 **Scan directly** (macOS: Image Capture, Windows: WIA) and **watch a folder** – new files are uploaded automatically
- 🔔 **Notification** when a document is ready – one click opens it for editing
- 📌 **Menu bar / taskbar icon**: upload, scan, search and running uploads without the main window

### 🛠 Tools

- 📄 **PDF**: rotate, edit pages (rotate, remove, reorder, split), merge, remove password, reprocess
- 🔗 **Share links** with expiry, **send by email** via the Paperless mail server, **ZIP download**
- 🔐 **Owner & permissions** for users and groups
- 🗑 **Trash**: restore or delete permanently
- 🖨 **Print** and open a document **in its own window**
- 🏷 **Manage**: tags, correspondents, document types, storage paths, views and custom fields – with automatic matching;
  **delete several at once or set their permissions**; **test a storage path on a sample document**;
  display and columns per view
- ⚙️ **Tasks & logs**: background tasks with status and errors, server logs with filter
- ✈️ **Read offline**: recently opened documents (at most 20 / 300 MB) and all marked "Keep available offline"
  stay readable without a connection

### ✨ AI (Paperless-ngx 3.0+)

- 💬 **"Ask the archive"** – chat across all documents with sources (⌘/Ctrl+J), chat about a single document
- 💡 **AI suggestions** for title, correspondent, type, tags and date – only shown when AI is enabled on the server

### 🛡 Administration (administrators only)

- 🔀 **Workflows**: triggers (consumption, added, updated, scheduled) and actions (assignment, removal, email, webhook)
- 📧 **Mail**: mail accounts (including Gmail/Outlook via OAuth) with connection test and "Process now", mail rules with a list of processed mail
- 🔧 **Configuration**: OCR, barcodes, application title and logo
- 👥 **Users & groups**: create, edit, delete – with global permissions
- 🩺 **System status**: storage, database, search index, classifier, sanity checker
- 🆕 **Notice about a new Paperless-ngx version** for the server

### 🪟 Windows

**Installation:** Run `PaperlessDesk-Setup.exe` – per-user installation, no administrator rights required.
The setup is not signed, so Windows SmartScreen warns on first launch: **"More info"** → **"Run anyway"**.
**Uninstall:** under *Settings → Apps*.

### 🍏 macOS

**Installation:** Open the DMG, drag `Paperless Desk` onto `Applications`, launch the app.
The app is **signed with an Apple Developer ID and notarized by Apple** – it launches without warnings.
**Uninstall:** drag the app to the Trash.

### 🌐 Shared Features

- 🌐 English & German, 🌗 light & dark – same terms as the Paperless web UI
- 🎨 Theme color from the web UI or your own; the server's custom logo is shown in the sidebar and on the dashboard
- 🗂 List, grid or table; slim sidebar; sortable views on dashboard and sidebar
- 🔒 Sign in with API token or username & password; PaperlessUploader settings are picked up
- 🔀 **Several servers**: save them and switch with one click (menu at the bottom of the sidebar)
- 👤 **Your profile**: name, email, password, new API token, two-factor authentication
- 🔍 **Global search** across documents, views, metadata and admin objects – also **system-wide via hotkey** (e.g. ⌃⌥P)
- ⌨️ Keyboard shortcuts for all main commands – fully customizable under *Settings → Keyboard shortcuts*
