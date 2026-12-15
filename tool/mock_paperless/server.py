"""Mini-Simulator der Paperless-ngx-API – nur zum Testen von Paperless Desk.

Vorher einmal: python3 make_samples.py
Start:         python3 server.py 8765
Anmeldung:     Token „testtoken“ oder Benutzer „demo“ / Passwort „geheim“.
Dateien mit „duplicate“ im Namen schlagen bei der Verarbeitung fehl.
"""
import io, json, os, re, sys, threading, time, uuid, zipfile
from email.parser import BytesParser
from email.policy import default as email_default
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data")
TOKEN = "testtoken"
AI_ENABLED = os.environ.get("MOCK_AI", "1") == "1"
CHAT_DELIMITER = "\n\n__PAPERLESS_CHAT_METADATA__"
LOG = []

tags = [
    {"id": 1, "name": "Posteingang", "color": "#3b82f6", "is_inbox_tag": True},
    {"id": 2, "name": "Rechnung", "color": "#e0b341", "is_inbox_tag": False},
    {"id": 3, "name": "Versicherung", "color": "#7c5cbf", "is_inbox_tag": False},
    {"id": 4, "name": "Steuer", "color": "#d9534f", "is_inbox_tag": False},
    {"id": 5, "name": "Wohnung", "color": "#4c8c76", "is_inbox_tag": False},
    {"id": 6, "name": "Gesundheit", "color": "#4f9aa8", "is_inbox_tag": False},
]
correspondents = [{"id": i, "name": n} for i, n in enumerate(
    ["Stadtwerke Musterstadt", "HUK Versicherung", "Dr. Weber", "Muster GmbH", "Finanzamt", "Sparkasse", "Elektro Markt"], 1)]
doc_types = [{"id": i, "name": n} for i, n in enumerate(["Rechnung", "Vertrag", "Bescheid", "Abrechnung", "Kontoauszug"], 1)]
storage_paths = [{"id": 1, "name": "Privat", "path": "privat/{title}"}]
custom_fields = [{"id": 1, "name": "Betrag", "data_type": "monetary"},
                 {"id": 2, "name": "Bezahlt", "data_type": "boolean"}]
saved_views = [{"id": 1, "name": "Rechnungen", "show_in_sidebar": True, "show_on_dashboard": True, "sort_field": "created",
                "sort_reverse": True, "filter_rules": [{"rule_type": 6, "value": "2"}]},
               {"id": 2, "name": "Neueste", "show_in_sidebar": False, "show_on_dashboard": True, "sort_field": "added",
                "sort_reverse": True, "filter_rules": []}]

base = json.load(open(os.path.join(HERE, "docs.json")))
meta = [  # corr, type, tags, created
    (1, 1, [1, 2], "2026-12-04"), (2, 1, [1, 3], "2026-12-01"), (3, 1, [1, 6, 2], "2026-12-03"),
    (4, 4, [], "2026-11-28"), (None, 2, [5], "2024-03-01"), (5, 3, [4], "2026-07-15"),
    (7, None, [], "2025-05-20"), (6, 5, [], "2026-11-30")]
documents = []
for i, (b, m) in enumerate(zip(base, meta), 1):
    documents.append({
        "id": i, "title": b["title"], "content": b["content"], "correspondent": m[0], "document_type": m[1],
        "storage_path": None, "tags": m[2], "created": m[3], "added": "2026-12-%02dT10:%02d:00+01:00" % (min(i + 5, 28), i),
        "modified": "2026-12-10T09:00:00+01:00", "archive_serial_number": (100 + i) if i % 3 == 0 else None,
        "original_file_name": "scan_%d.pdf" % i, "archived_file_name": "%d.pdf" % i, "mime_type": "application/pdf",
        "page_count": 1, "notes": [], "custom_fields": [{"field": 1, "value": "EUR84.20"}] if i == 1 else [],
        "file": "%d" % i,
    })
notes = {1: [{"id": 1, "note": "Per Lastschrift bezahlt.", "created": "2026-12-05T08:00:00+01:00",
              "user": {"id": 1, "username": "demo", "first_name": "", "last_name": ""}}]}
documents[0]["notes"] = notes[1]
tasks = {}
task_list = [
    {"id": 1, "task_id": "t-1", "task_file_name": "scan_2026_12_01.pdf", "task_name": "consume_file", "type": "file",
     "status": "SUCCESS", "date_created": "2026-12-14T08:10:00+01:00", "date_done": "2026-12-14T08:10:20+01:00",
     "result": "Success. New document id 1 created", "acknowledged": False, "related_document": 1},
    {"id": 2, "task_id": "t-2", "task_file_name": "kaputt.pdf", "task_name": "consume_file", "type": "file",
     "status": "FAILURE", "date_created": "2026-12-14T08:12:00+01:00", "date_done": "2026-12-14T08:12:03+01:00",
     "result": "kaputt.pdf: Not consuming kaputt.pdf: It is a duplicate of Stromrechnung (#1).",
     "acknowledged": False, "related_document": None},
    {"id": 3, "task_id": "t-3", "task_file_name": None, "task_name": "check_sanity", "type": "scheduled_task",
     "status": "SUCCESS", "date_created": "2026-12-13T00:30:00+01:00", "date_done": "2026-12-13T00:30:40+01:00",
     "result": "No issues detected.", "acknowledged": True, "related_document": None},
]
logs = {"paperless": [
    "[2026-12-14 08:10:00,123] [INFO] [paperless.consumer] Consuming scan_2026_12_01.pdf",
    "[2026-12-14 08:10:20,456] [INFO] [paperless.consumer] Document 1 consumption finished",
    "[2026-12-14 08:12:03,789] [WARNING] [paperless.consumer] kaputt.pdf: It is a duplicate",
    "[2026-12-14 08:12:03,790] [ERROR] [paperless.tasks] ConsumerError: duplicate",
], "mail": ["[2026-12-14 07:00:00,000] [DEBUG] [paperless_mail] Checking mail accounts"],
   "celery": ["[2026-12-14 08:10:00,000] [INFO] Task documents.tasks.consume_file received"]}
users = [{"id": 1, "username": "demo", "first_name": "Demo", "last_name": ""},
         {"id": 2, "username": "anna", "first_name": "Anna", "last_name": "Muster", "groups": [1],
          "user_permissions": ["add_document", "change_document"],
          "inherited_permissions": ["documents.view_document", "documents.view_tag", "documents.view_correspondent"]}]
groups = [{"id": 1, "name": "Familie", "permissions": ["view_document", "view_tag", "view_correspondent"]}]
share_links = []
ADMIN = {}
UI_SETTINGS = {"app_title": "Büro Muster", "app_logo": "/logo/muster.svg", "theme": {"color": "#1e6fd9"},
               "saved_views": {"dashboard_views_sort_order": [], "sidebar_views_sort_order": []}}
workflows = [{"id": 1, "name": "Rechnungen taggen", "order": 0, "enabled": True,
              "triggers": [{"id": 1, "type": 2, "sources": [1, 2, 3, 4], "filter_filename": "*rechnung*",
                            "matching_algorithm": 0, "match": "", "is_insensitive": True, "filter_has_tags": []}],
              "actions": [{"id": 1, "type": 1, "assign_tags": [2], "assign_title": None},
                          {"id": 2, "type": 4, "webhook": {"url": "https://example.com/hook"}}]}]
mail_accounts = [{"id": 1, "name": "Privat", "imap_server": "imap.example.com", "imap_port": 993,
                  "imap_security": 2, "username": "ich@example.com", "password": "**********",
                  "character_set": "UTF-8", "account_type": 1}]
mail_rules = [{"id": 1, "name": "Rechnungen per Mail", "account": 1, "enabled": True, "folder": "INBOX",
               "filter_from": "rechnung@", "maximum_age": 30, "attachment_type": 1, "consumption_scope": 1,
               "action": 3, "action_parameter": "", "assign_title_from": 1, "assign_correspondent_from": 1,
               "assign_tags": [2], "order": 0}]
ADMIN.update(users=users, groups=groups, workflows=workflows, mail_accounts=mail_accounts, mail_rules=mail_rules)
emails = []
next_id = [100]
trash = []
COLLECTIONS = {"tags": tags, "correspondents": correspondents, "document_types": doc_types,
               "storage_paths": storage_paths, "saved_views": saved_views, "custom_fields": custom_fields}
PROFILE = {"email": "demo@example.org", "first_name": "Demo", "last_name": "Muster",
           "auth_token": TOKEN, "social_accounts": [], "has_usable_password": True, "is_mfa_enabled": False}
APP_CONFIG = [{"id": 1, "output_type": None, "pages": None, "language": "deu+eng", "mode": None,
               "skip_archive_file": None, "image_dpi": None, "unpaper_clean": None, "deskew": None,
               "rotate_pages": None, "rotate_pages_threshold": None, "max_image_pixels": None,
               "color_conversion_strategy": None, "user_args": None, "app_title": None, "app_logo": None,
               "barcodes_enabled": None, "barcode_enable_tag": None, "barcode_tag_mapping": None}]
processed_mail = [
    {"id": 1, "rule": 1, "folder": "INBOX", "uid": 11, "subject": "Ihre Rechnung Dezember",
     "received": "2026-12-12T08:15:00+01:00", "processed": "2026-12-12T08:16:00+01:00", "status": "SUCCESS", "error": None},
    {"id": 2, "rule": 1, "folder": "INBOX", "uid": 12, "subject": "Vertragsunterlagen",
     "received": "2026-12-13T09:40:00+01:00", "processed": "2026-12-13T09:41:00+01:00", "status": "FAILED",
     "error": "Unsupported mime type"}]
documents[0]["versions"] = [
    {"id": 1, "added": "2026-12-06T10:01:00+01:00", "version_label": None, "checksum": "a1b2", "is_root": True}]
history = {1: [
    {"id": 2, "timestamp": "2026-12-07T09:00:00+01:00", "action": "update",
     "changes": {"title": ["Stromrechnung", "Stromrechnung Dezember 2026 (bezahlt)"],
                 "tags": {"type": "m2m", "operation": "add", "objects": ["Rechnung"]}},
     "actor": {"id": 1, "username": "demo"}},
    {"id": 1, "timestamp": "2026-12-06T10:01:00+01:00", "action": "create",
     "changes": {"title": [None, "Stromrechnung"]}, "actor": None}]}


def new_task(seconds=1.0, after=None):
    tid = str(uuid.uuid4())
    tasks[tid] = {"task_id": tid, "status": "STARTED", "result": None, "related_document": None}

    def run():
        time.sleep(seconds)
        if after:
            after()
        tasks[tid].update(status="SUCCESS", result="OK")
    threading.Thread(target=run, daemon=True).start()
    return tid


def touch(d):
    d["modified"] = time.strftime("%Y-%m-%dT%H:%M:%S+01:00")


def move_to_trash(ids):
    for d in [x for x in documents if x["id"] in ids]:
        documents.remove(d)
        trash.append({**d, "deleted_at": time.strftime("%Y-%m-%dT%H:%M:%S+01:00")})


def with_counts(items, key):
    out = []
    for it in items:
        c = sum(1 for d in documents if (it["id"] in d["tags"] if key == "tags" else d.get(key) == it["id"]))
        out.append({**it, "document_count": c})
    return out


def page(results):
    return {"count": len(results), "next": None, "previous": None, "results": results}


def public(d):
    return {k: v for k, v in d.items() if k != "file"}


LOGO_SVG = """<svg xmlns="http://www.w3.org/2000/svg" width="240" height="64" viewBox="0 0 240 64">
<rect x="2" y="6" width="52" height="52" rx="12" fill="#1e6fd9"/>
<path d="M16 42 L28 20 L40 42 Z" fill="#fff"/>
<text x="66" y="42" font-family="Helvetica, Arial" font-size="28" font-weight="700" fill="#1e6fd9">Muster</text>
</svg>"""


class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def _send(self, code, body=None, ctype="application/json", extra=None):
        data = body if isinstance(body, bytes) else json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("X-Api-Version", "9")
        self.send_header("X-Version", "3.0.0-mock")
        for k, v in (extra or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(data)

    def _auth(self):
        if self.headers.get("Authorization") != "Token " + TOKEN:
            self._send(401, {"detail": "Invalid token."})
            return False
        return True

    def _json(self):
        n = int(self.headers.get("Content-Length") or 0)
        return json.loads(self.rfile.read(n) or b"{}")

    def do_GET(self):
        u = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(u.query).items()}
        p = u.path
        LOG.append("GET " + self.path)
        if not self._auth():
            return
        if p == "/api/ui_settings/":
            return self._send(200, {"user": {"id": 1, "username": "demo", "is_superuser": True},
                                    "settings": {**UI_SETTINGS, "ai_enabled": AI_ENABLED,
                                                 "gmail_oauth_url": "https://accounts.google.com/o/oauth2/auth?mock=1"}, "permissions": []})
        if p == "/api/remote_version/":
            return self._send(200, {"version": "2.99.0", "update_available": True})
        if p == "/api/status/":
            return self._send(200, {
                "pngx_version": "2.20.0", "server_os": "Linux-6.8-x86_64", "install_type": "docker",
                "storage": {"total": 500 * 1024**3, "available": 312 * 1024**3},
                "database": {"type": "postgresql", "url": "paperless", "status": "OK", "error": None,
                             "migration_status": {"latest_migration": "documents.1070", "unapplied_migrations": []}},
                "tasks": {"redis_url": "redis://broker:6379", "redis_status": "OK", "redis_error": None,
                          "celery_status": "OK", "index_status": "OK", "index_last_modified": "2026-12-14T03:00:00Z",
                          "index_error": None, "classifier_status": "WARNING",
                          "classifier_last_trained": None, "classifier_error": "Classifier file does not exist (yet).",
                          "sanity_check_status": "OK", "sanity_check_last_run": "2026-12-13T23:30:00Z",
                          "sanity_check_error": None}})
        if p.startswith("/logo/"):
            body = LOGO_SVG.encode()
            self.send_response(200)
            self.send_header("Content-Type", "image/svg+xml")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        if p == "/api/tags/":
            return self._send(200, page(with_counts(tags, "tags")))
        if p == "/api/correspondents/":
            return self._send(200, page(with_counts(correspondents, "correspondent")))
        if p == "/api/document_types/":
            return self._send(200, page(with_counts(doc_types, "document_type")))
        if p == "/api/storage_paths/":
            return self._send(200, page(with_counts(storage_paths, "storage_path")))
        if p == "/api/custom_fields/":
            return self._send(200, page(custom_fields))
        if p == "/api/saved_views/":
            return self._send(200, page(saved_views))
        if p == "/api/statistics/":
            return self._send(200, {"documents_total": len(documents),
                                    "documents_inbox": sum(1 for d in documents if 1 in d["tags"]),
                                    "inbox_tag": 1, "inbox_tags": [1],
                                    "document_file_type_counts": [
                                        {"mime_type": "application/pdf", "mime_type_count": len(documents) - 2},
                                        {"mime_type": "image/jpeg", "mime_type_count": 1},
                                        {"mime_type": "message/rfc822", "mime_type_count": 1}],
                                    "character_count": sum(len(d["content"]) for d in documents),
                                    "tag_count": len(tags), "correspondent_count": len(correspondents),
                                    "document_type_count": len(doc_types), "storage_path_count": len(storage_paths),
                                    "current_asn": 109})
        if p in ("/api/users/", "/api/groups/", "/api/workflows/", "/api/mail_accounts/", "/api/mail_rules/"):
            return self._send(200, page(ADMIN[p.split("/")[2]]))
        if p == "/api/logs/":
            return self._send(200, list(logs))
        m = re.match(r"^/api/logs/(\w+)/$", p)
        if m:
            return self._send(200, logs.get(m.group(1), []))
        m = re.match(r"^/api/documents/(\d+)/share_links/$", p)
        if m:
            return self._send(200, [x for x in share_links if x["document"] == int(m.group(1))])
        if p == "/api/documents/":
            res = list(documents)
            if q.get("is_in_inbox") in ("true", "1"):
                res = [d for d in res if 1 in d["tags"]]
            if "tags__id__all" in q:
                ids = [int(x) for x in q["tags__id__all"].split(",")]
                res = [d for d in res if all(i in d["tags"] for i in ids)]
            if "tags__id__in" in q:
                ids = [int(x) for x in q["tags__id__in"].split(",")]
                res = [d for d in res if any(i in d["tags"] for i in ids)]
            if "tags__id__none" in q:
                ids = [int(x) for x in q["tags__id__none"].split(",")]
                res = [d for d in res if not any(i in d["tags"] for i in ids)]
            if "is_tagged" in q:
                want = q["is_tagged"] in ("1", "true")
                res = [d for d in res if bool(d["tags"]) == want]
            for key, f in (("correspondent__id__none", "correspondent"), ("document_type__id__none", "document_type"),
                           ("storage_path__id__none", "storage_path")):
                if key in q:
                    ids = [int(x) for x in q[key].split(",")]
                    res = [d for d in res if d[f] not in ids]
            for key, f, op in (("created__date__gt", "created", ">"), ("created__date__lt", "created", "<"),
                               ("added__date__gt", "added", ">"), ("added__date__lt", "added", "<")):
                if key in q:
                    res = [d for d in res if (d[f][:10] > q[key] if op == ">" else d[f][:10] < q[key])]
            if "archive_serial_number__isnull" in q:
                want = q["archive_serial_number__isnull"] in ("1", "true")
                res = [d for d in res if (d["archive_serial_number"] is None) == want]
            if "more_like_id" in q:
                res = [d for d in res if d["id"] != int(q["more_like_id"])][:3]
            for key, f in (("correspondent__id__in", "correspondent"), ("document_type__id__in", "document_type"),
                           ("storage_path__id__in", "storage_path")):
                if key in q:
                    ids = [int(x) for x in q[key].split(",")]
                    res = [d for d in res if d[f] in ids]
            term = q.get("query") or q.get("title_content")
            if term:
                t = term.lower()
                res = [dict(d, __search_hit__={"score": 1, "highlights": re.sub(
                    "(?i)(" + re.escape(term) + ")", r'<span class="match">\1</span>', d["content"].replace("\n", " ")), "rank": 0})
                       for d in res if t in (d["title"] + d["content"]).lower()]
            o = q.get("ordering", "-created")
            key = o.lstrip("-").replace("correspondent__name", "correspondent")
            res.sort(key=lambda d: (d.get(key) is None, str(d.get(key) or "")), reverse=o.startswith("-"))
            return self._send(200, page([public(d) for d in res]))
        m = re.match(r"^/api/documents/(\d+)/(thumb|preview|download|suggestions|ai_suggestions|notes)?/?$", p)
        if m:
            d = next((x for x in documents if x["id"] == int(m.group(1))), None)
            if not d:
                return self._send(404, {"detail": "Not found."})
            kind = m.group(2)
            if kind is None:
                out = public(d)
                if q.get("full_perms"):
                    out.setdefault("owner", 1)
                    out["permissions"] = d.get("permissions", {"view": {"users": [], "groups": []},
                                                                 "change": {"users": [], "groups": []}})
                    out["user_can_change"] = True
                return self._send(200, out)
            if kind == "thumb":
                return self._send(200, open(os.path.join(HERE, "files", d["file"] + ".png"), "rb").read(), "image/png")
            if kind in ("preview", "download"):
                return self._send(200, open(os.path.join(HERE, "files", d["file"] + ".pdf"), "rb").read(), "application/pdf")
            if kind == "suggestions":
                return self._send(200, {"correspondents": [d["correspondent"] or 4], "document_types": [1], "tags": [2, 4],
                                        "storage_paths": [1], "dates": ["2026-12-02"]})
            if kind == "ai_suggestions":
                if not AI_ENABLED:
                    return self._send(400, b"AI is required for this feature", "text/plain")
                time.sleep(1.2)
                return self._send(200, {"title": "Stromabrechnung Dezember 2026 – Stadtwerke",
                                        "tags": [2], "suggested_tags": ["Energie"],
                                        "correspondents": [1], "suggested_correspondents": [],
                                        "document_types": [], "suggested_document_types": ["Jahresabrechnung"],
                                        "storage_paths": [1], "suggested_storage_paths": [],
                                        "dates": ["2026-12-04"]})
            if kind == "notes":
                return self._send(200, notes.get(d["id"], []))
        if p == "/api/trash/":
            return self._send(200, page([public(d) for d in trash]))
        m = re.match(r"^/api/documents/(\d+)/(history|metadata)/$", p)
        if m:
            i = int(m.group(1))
            d = next((x for x in documents if x["id"] == i), None)
            if m.group(2) == "history":
                return self._send(200, history.get(i, [{"id": 1, "timestamp": d["added"], "action": "create",
                                                         "changes": {}, "actor": None}]))
            return self._send(200, {"original_checksum": "9a0364b9e99bb480dd25e1f0284c8555", "original_size": 18234,
                                    "original_mime_type": "application/pdf", "media_filename": "%07d.pdf" % i,
                                    "has_archive_version": True, "original_metadata": [
                                        {"namespace": "x", "prefix": "pdf", "key": "Producer", "value": "Scanner 2000"}],
                                    "archive_checksum": "c0ffee", "archive_size": 20111,
                                    "archive_media_filename": "%07d.pdf" % i, "lang": "de"})
        if p == "/api/tasks/":
            if "task_id" not in q:
                return self._send(200, task_list)
            t = tasks.get(q.get("task_id"))
            return self._send(200, [t] if t else [])
        if p == "/api/profile/":
            return self._send(200, PROFILE)
        if p == "/api/profile/totp/":
            return self._send(200, {"url": "otpauth://totp/Paperless:demo?secret=ABCDEFGHIJKLMNOP",
                                    "qr_svg": '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 21 21"><rect width="21" height="21" fill="#fff"/><rect x="1" y="1" width="7" height="7"/><rect x="13" y="1" width="7" height="7"/><rect x="1" y="13" width="7" height="7"/></svg>',
                                    "secret": "ABCDEFGHIJKLMNOP"})
        if p == "/api/config/":
            return self._send(200, APP_CONFIG)
        if p == "/api/processed_mail/":
            rule = int(q.get("rule", "0"))
            return self._send(200, page([x for x in processed_mail if x["rule"] == rule]))
        if p == "/api/search/":
            t = q.get("query", "").lower()
            return self._send(200, {
                "documents": [public(d) for d in documents if t in d["title"].lower()][:5],
                "tags": [x for x in tags if t in x["name"].lower()],
                "correspondents": [x for x in correspondents if t in x["name"].lower()],
                "document_types": [x for x in doc_types if t in x["name"].lower()],
                "storage_paths": [],
                "saved_views": [x for x in saved_views if t in x["name"].lower()],
                "custom_fields": [x for x in custom_fields if t in x["name"].lower()],
                "users": [], "groups": [], "mail_accounts": [], "mail_rules": [],
                "workflows": [x for x in ADMIN["workflows"] if t in x["name"].lower()]})
        self._send(404, {"detail": "Not found."})

    def do_POST(self):
        u = urlparse(self.path)
        p = u.path
        LOG.append("POST " + self.path)
        if p == "/api/ui_settings/":
            b = self._json().get("settings", {})
            UI_SETTINGS.clear(); UI_SETTINGS.update(b)
            LOG.append("  ui_settings " + json.dumps(b.get("saved_views")))
            return self._send(200, {"success": True})
        if p == "/api/token/":
            b = self._json()
            if b.get("username") == "demo" and b.get("password") == "geheim":
                return self._send(200, {"token": TOKEN})
            return self._send(400, {"non_field_errors": ["Unable to log in."]})
        if not self._auth():
            return
        if p == "/api/profile/generate_auth_token/":
            return self._send(200, TOKEN)
        if p == "/api/profile/totp/":
            b = self._json(); LOG.append("  totp " + json.dumps(b))
            if b.get("code") == "123456":
                PROFILE["is_mfa_enabled"] = True
                return self._send(200, {"success": True, "recovery_codes": ["aaaa-1111", "bbbb-2222"]})
            return self._send(400, {"detail": "Invalid code"})
        if p == "/api/bulk_edit_objects/":
            b = self._json(); LOG.append("  bulk_edit_objects " + json.dumps(b))
            coll = COLLECTIONS.get(b.get("object_type"))
            if coll is None:
                return self._send(400, {"object_type": ["invalid"]})
            if b.get("operation") == "delete":
                coll[:] = [x for x in coll if x["id"] not in b.get("objects", [])]
            return self._send(200, {"result": "OK"})
        if p == "/api/storage_paths/test/":
            b = self._json(); LOG.append("  storage_path_test " + json.dumps(b))
            d = next((x for x in documents if x["id"] == b.get("document")), None)
            path = b.get("path", "")
            if d is None or "{{ unknown" in path or path.count("{{") != path.count("}}"):
                return self._send(200, False)
            corr = next((c["name"] for c in correspondents if c["id"] == d.get("correspondent")), "none")
            out = (path.replace("{{ title }}", d["title"]).replace("{{ correspondent }}", corr)
                   .replace("{{ created_year }}", d["created"][:4]))
            return self._send(200, out)
        if p == "/api/documents/selection_data/":
            ids = self._json().get("documents", [])
            sel = [d for d in documents if d["id"] in ids]
            def count(key, many=False):
                c = {}
                for d in sel:
                    vals = d.get(key) or []
                    for v in (vals if many else [vals] if vals else []):
                        c[v] = c.get(v, 0) + 1
                return [{"id": k, "document_count": v} for k, v in c.items()]
            return self._send(200, {"selected_tags": count("tags", True),
                                    "selected_correspondents": count("correspondent"),
                                    "selected_document_types": count("document_type"),
                                    "selected_storage_paths": count("storage_path"),
                                    "selected_custom_fields": []})
        if p == "/api/processed_mail/bulk_delete/":
            ids = self._json().get("mail_ids", [])
            processed_mail[:] = [x for x in processed_mail if x["id"] not in ids]
            return self._send(200, {"result": "OK", "deleted_mail_ids": ids})
        if p == "/api/mail_accounts/test/":
            return self._send(200, {"success": True})
        if re.match(r"^/api/mail_accounts/\d+/process/$", p):
            return self._send(200, {"result": "OK"})
        m = re.match(r"^/api/(users|groups|workflows|mail_accounts|mail_rules)/$", p)
        if m:
            b = self._json(); next_id[0] += 1; b["id"] = next_id[0]; b.pop("password", None)
            LOG.append("  create " + json.dumps(b)); ADMIN[m.group(1)].append(b)
            return self._send(201, b)
        if p == "/api/tasks/run/":
            LOG.append("  run " + json.dumps(self._json()))
            return self._send(200, {"task_id": "run-1"})
        if p == "/api/tasks/acknowledge/":
            b = self._json()
            for t in task_list:
                if b.get("all") or t["id"] in b.get("tasks", []):
                    t["acknowledged"] = True
            return self._send(200, {"result": 1})
        if p == "/api/share_links/":
            b = self._json(); next_id[0] += 1
            link = {"id": next_id[0], "created": time.strftime("%Y-%m-%dT%H:%M:%S+01:00"),
                    "expiration": b.get("expiration"), "slug": uuid.uuid4().hex + uuid.uuid4().hex[:18],
                    "document": b["document"], "file_version": b.get("file_version", "archive")}
            share_links.append(link)
            return self._send(201, link)
        if p == "/api/documents/email/":
            b = self._json(); LOG.append("  email " + json.dumps(b)); emails.append(b)
            if "@" not in b.get("addresses", ""):
                return self._send(400, {"addresses": ["Invalid email address"]})
            return self._send(200, {"message": "Email sent"})
        if p == "/api/documents/post_document/":
            n = int(self.headers.get("Content-Length") or 0)
            raw = self.rfile.read(n)
            msg = BytesParser(policy=email_default).parsebytes(
                b"Content-Type: " + self.headers["Content-Type"].encode() + b"\r\n\r\n" + raw)
            fields = {}; tag_ids = []; data = b""; filename = "upload"
            for part in msg.iter_parts():
                name = part.get_param("name", header="content-disposition")
                if name == "document":
                    filename = part.get_filename() or "upload"; data = part.get_payload(decode=True) or b""
                elif name == "tags":
                    tag_ids.append(int(part.get_content().strip()))
                else:
                    fields[name] = part.get_content().strip()
            tid = str(uuid.uuid4())
            tasks[tid] = {"task_id": tid, "status": "STARTED", "result": None, "related_document": None}
            title = fields.get("title") or os.path.splitext(filename)[0]
            LOG.append("  upload %s (%d bytes) fields=%s tags=%s" % (filename, len(data), fields, tag_ids))

            def finish():
                time.sleep(2.5)
                if "duplicate" in filename:
                    tasks[tid].update(status="FAILURE", result="%s: Not consuming %s: It is a duplicate of Stromrechnung (#1)." % (filename, filename))
                    return
                nid = next_id[0]; next_id[0] += 1
                documents.append({**documents[0], "id": nid, "title": title, "tags": tag_ids or [1], "correspondent": None,
                                  "document_type": None, "notes": [], "custom_fields": [], "added": "2026-12-14T12:00:00+01:00",
                                  "created": "2026-12-14", "original_file_name": filename, "file": "1"})
                tasks[tid].update(status="SUCCESS", result="Success. New document id %d created" % nid, related_document=nid)
            threading.Thread(target=finish, daemon=True).start()
            return self._send(200, tid)
        if p == "/api/documents/chat/":
            if not AI_ENABLED:
                return self._send(400, b"AI is required for this feature", "text/plain")
            b = self._json()
            LOG.append("  chat " + json.dumps(b))
            doc_id = b.get("document_id")
            if doc_id:
                d = next(x for x in documents if x["id"] == doc_id)
                answer = ("Das Dokument **%s** ist eine Rechnung.\n\n- Betrag: siehe Inhalt\n- Absender: %s\n\n"
                          "Es ist *keine* Aktion nötig." % (d["title"], d["content"].split("\n")[0]))
                refs = [{"id": d["id"], "title": d["title"]}]
            else:
                answer = ("Deine letzte Stromrechnung stammt von den **Stadtwerken Musterstadt** und beträgt "
                          "**84,20 EUR** (Rechnung Nr. 2026-1204 vom 4. Dezember 2026).\n\n"
                          "Weitere passende Dokumente:\n- Kontoauszug 11/2026\n- Lohnabrechnung November")
                refs = [{"id": 1, "title": documents[0]["title"]}, {"id": 8, "title": "Kontoauszug 11/2026"}]
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream")
            self.send_header("X-Api-Version", "9")
            self.end_headers()
            words = re.findall(r"\S+\s*", answer)
            for w in words:
                self.wfile.write(w.encode()); self.wfile.flush(); time.sleep(0.04)
            self.wfile.write((CHAT_DELIMITER + json.dumps({"references": refs}, separators=(",", ":"))).encode())
            self.wfile.flush()
            return
        if p == "/api/documents/bulk_edit/":
            b = self._json()
            LOG.append("  bulk " + json.dumps(b))
            for d in documents:
                if d["id"] in b["documents"]:
                    pr = b["parameters"]
                    if b["method"] == "modify_tags":
                        d["tags"] = [t for t in d["tags"] if t not in pr["remove_tags"]] + [t for t in pr["add_tags"] if t not in d["tags"]]
                    elif b["method"] == "set_correspondent":
                        d["correspondent"] = pr["correspondent"]
                    elif b["method"] == "set_document_type":
                        d["document_type"] = pr["document_type"]
            if b["method"] == "delete":
                move_to_trash(b["documents"])
            return self._send(200, {"result": "OK"})
        m = re.match(r"^/api/documents/(\d+)/notes/$", p)
        if m:
            i = int(m.group(1))
            notes.setdefault(i, []).append({"id": int(time.time()), "note": self._json()["note"],
                                            "created": "2026-12-14T12:00:00+01:00", "user": {"id": 1, "username": "demo"}})
            return self._send(200, notes[i])
        m = re.match(r"^/api/(tags|correspondents|document_types|storage_paths|saved_views|custom_fields)/$", p)
        if m:
            coll = COLLECTIONS[m.group(1)]
            b = self._json()
            LOG.append("  create " + json.dumps(b))
            if any(x["name"] == b.get("name") for x in coll):
                return self._send(400, {"error": ["Object violates owner / name unique constraint"]})
            o = {**b, "id": max([x["id"] for x in coll] + [0]) + 1}
            if m.group(1) == "tags":
                o.setdefault("color", "#888888"); o.setdefault("is_inbox_tag", False)
            coll.append(o)
            return self._send(201, o)
        if p == "/api/documents/delete/":
            b = self._json(); move_to_trash(b["documents"])
            return self._send(200, {"result": "OK", "task_id": new_task(0.2)})
        if p in ("/api/documents/rotate/", "/api/documents/reprocess/", "/api/documents/remove_password/"):
            b = self._json(); LOG.append("  op %s %s" % (p, json.dumps(b)))
            targets = [d for d in documents if d["id"] in b["documents"]]
            return self._send(200, {"result": "OK", "task_id": new_task(1.0, lambda: [touch(d) for d in targets])})
        if p == "/api/documents/edit_pdf/":
            b = self._json(); LOG.append("  edit_pdf " + json.dumps(b))
            src = next(d for d in documents if d["id"] == b["documents"][0])
            n_docs = max(op.get("doc", 0) for op in b["operations"]) + 1

            def done():
                if b.get("update_document"):
                    touch(src); src["page_count"] = len(b["operations"])
                else:
                    for k in range(n_docs):
                        nid = next_id[0]; next_id[0] += 1
                        documents.append({**src, "id": nid, "title": "%s (Teil %d)" % (src["title"], k + 1),
                                          "added": "2026-12-14T12:00:00+01:00", "notes": [], "versions": []})
                    if b.get("delete_original"):
                        move_to_trash([src["id"]])
            return self._send(200, {"result": "OK", "task_id": new_task(1.0, done)})
        if p == "/api/documents/merge/":
            b = self._json(); LOG.append("  merge " + json.dumps(b))
            src = next(d for d in documents if d["id"] == (b.get("metadata_document_id") or b["documents"][0]))

            def done():
                nid = next_id[0]; next_id[0] += 1
                documents.append({**src, "id": nid, "title": src["title"] + " (zusammengefügt)",
                                  "added": "2026-12-14T12:00:00+01:00", "notes": [], "versions": []})
                if b.get("delete_originals"):
                    move_to_trash(b["documents"])
            return self._send(200, {"result": "OK", "task_id": new_task(1.0, done)})
        if p == "/api/documents/bulk_download/":
            b = self._json(); buf = io.BytesIO()
            with zipfile.ZipFile(buf, "w") as z:
                for d in documents:
                    if d["id"] in b["documents"]:
                        z.write(os.path.join(HERE, "files", d["file"] + ".pdf"), "%s.pdf" % d["title"])
            return self._send(200, buf.getvalue(), "application/zip")
        if p == "/api/trash/":
            b = self._json(); ids = b.get("documents")
            if b["action"] == "restore":
                for d in [x for x in trash if x["id"] in ids]:
                    trash.remove(d); d.pop("deleted_at", None); documents.append(d)
            else:
                trash[:] = [] if ids is None else [x for x in trash if x["id"] not in ids]
            return self._send(200, {"result": "OK"})
        m = re.match(r"^/api/documents/(\d+)/update_version/$", p)
        if m:
            d = next(x for x in documents if x["id"] == int(m.group(1)))
            n = int(self.headers.get("Content-Length") or 0); raw = self.rfile.read(n)
            label = None
            mm = re.search(rb'name="version_label"\r\n\r\n(.*?)\r\n', raw)
            if mm:
                label = mm.group(1).decode()

            def done():
                vs = d.setdefault("versions", [])
                vs.insert(0, {"id": next_id[0], "added": time.strftime("%Y-%m-%dT%H:%M:%S+01:00"),
                              "version_label": label, "checksum": "ff", "is_root": False})
                next_id[0] += 1; touch(d)
            return self._send(200, new_task(1.0, done))
        self._send(404, {"detail": "Not found."})

    def do_PATCH(self):
        LOG.append("PATCH " + self.path)
        if not self._auth():
            return
        p = urlparse(self.path).path
        m = re.match(r"^/api/(tags|correspondents|document_types|storage_paths|saved_views|custom_fields)/(\d+)/$", p)
        if m:
            o = next((x for x in COLLECTIONS[m.group(1)] if x["id"] == int(m.group(2))), None)
            if not o:
                return self._send(404, {"detail": "Not found."})
            b = self._json(); LOG.append("  patch " + json.dumps(b)); o.update(b)
            return self._send(200, o)
        m = re.match(r"^/api/(users|groups|workflows|mail_accounts|mail_rules)/(\d+)/$", p)
        if m:
            o = next((x for x in ADMIN[m.group(1)] if x["id"] == int(m.group(2))), None)
            if not o:
                return self._send(404, {"detail": "Not found."})
            b = self._json(); b.pop("password", None); LOG.append("  patch " + json.dumps(b)); o.update(b)
            return self._send(200, o)
        if p == "/api/profile/":
            b = self._json(); b.pop("password", None); LOG.append("  profile " + json.dumps(b)); PROFILE.update(b)
            return self._send(200, PROFILE)
        m = re.match(r"^/api/config/(\d+)/$", p)
        if m:
            if "multipart" in (self.headers.get("Content-Type") or ""):
                self.rfile.read(int(self.headers.get("Content-Length") or 0))
                APP_CONFIG[0]["app_logo"] = "/logo/muster.svg"; LOG.append("  config logo")
            else:
                b = self._json(); LOG.append("  config " + json.dumps(b)); APP_CONFIG[0].update(b)
                if "app_title" in b:
                    UI_SETTINGS["app_title"] = b["app_title"] or "Paperless-ngx"
            return self._send(200, APP_CONFIG[0])
        m = re.match(r"^/api/documents/(\d+)/versions/(\d+)/$", p)
        if m:
            d = next(x for x in documents if x["id"] == int(m.group(1)))
            v = next(x for x in d["versions"] if x["id"] == int(m.group(2)))
            v["version_label"] = self._json().get("version_label")
            return self._send(200, v)
        m = re.match(r"^/api/documents/(\d+)/$", p)
        d = next((x for x in documents if m and x["id"] == int(m.group(1))), None)
        if not d:
            return self._send(404, {"detail": "Not found."})
        b = self._json()
        LOG.append("  patch " + json.dumps(b))
        if "set_permissions" in b:
            d["permissions"] = b.pop("set_permissions")
        d.update(b)
        d["modified"] = time.strftime("%Y-%m-%dT%H:%M:%S+01:00")
        self._send(200, public(d))

    def do_DELETE(self):
        LOG.append("DELETE " + self.path)
        if not self._auth():
            return
        p = urlparse(self.path).path
        if p == "/api/profile/totp/":
            PROFILE["is_mfa_enabled"] = False
            return self._send(204, b"")
        m = re.match(r"^/api/documents/(\d+)/$", p)
        if m:
            move_to_trash([int(m.group(1))])
            return self._send(204, b"")
        m = re.match(r"^/api/(tags|correspondents|document_types|storage_paths|saved_views|custom_fields)/(\d+)/$", p)
        if m:
            coll = COLLECTIONS[m.group(1)]; i = int(m.group(2))
            coll[:] = [x for x in coll if x["id"] != i]
            key = {"tags": "tags", "correspondents": "correspondent", "document_types": "document_type",
                   "storage_paths": "storage_path"}.get(m.group(1))
            for d in documents:
                if key == "tags":
                    d["tags"] = [t for t in d["tags"] if t != i]
                elif key and d.get(key) == i:
                    d[key] = None
            return self._send(204, b"")
        m = re.match(r"^/api/(users|groups|workflows|mail_accounts|mail_rules)/(\d+)/$", p)
        if m:
            ADMIN[m.group(1)][:] = [x for x in ADMIN[m.group(1)] if x["id"] != int(m.group(2))]
            return self._send(204, b"")
        m = re.match(r"^/api/share_links/(\d+)/$", p)
        if m:
            share_links[:] = [x for x in share_links if x["id"] != int(m.group(1))]
            return self._send(204, b"")
        m = re.match(r"^/api/documents/(\d+)/versions/(\d+)/$", p)
        if m:
            d = next(x for x in documents if x["id"] == int(m.group(1)))
            d["versions"] = [v for v in d["versions"] if v["id"] != int(m.group(2))]
            return self._send(204, b"")
        self._send(404, {})


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8765
    srv = ThreadingHTTPServer(("127.0.0.1", port), H)

    def dump():
        while True:
            time.sleep(1)
            if LOG:
                with open(os.path.join(HERE, "requests.log"), "a") as f:
                    while LOG:
                        f.write(LOG.pop(0) + "\n")
    threading.Thread(target=dump, daemon=True).start()
    srv.serve_forever()
