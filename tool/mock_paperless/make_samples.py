"""Erzeugt Beispiel-PDFs (+ Vorschaubilder per qlmanage, nur macOS) für den
Paperless-Simulator in ./data. Ohne Fremdbibliotheken."""
import json, os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "data", "files")
os.makedirs(DATA, exist_ok=True)

docs = [
 ("Stromrechnung Dezember 2026", "Stadtwerke Musterstadt\nRechnung Nr. 2026-1204\nBetrag: 84,20 EUR"),
 ("Kfz-Versicherung Beitrag 2027", "HUK Versicherung\nBeitragsrechnung 2027\nBetrag: 412,00 EUR"),
 ("Arztrechnung Dr. Weber", "Praxis Dr. Weber\nLiquidation vom 03.12.2026\nBetrag: 96,50 EUR"),
 ("Lohnabrechnung November", "Muster GmbH\nEntgeltabrechnung November 2026"),
 ("Mietvertrag Wohnung", "Mietvertrag zwischen Vermieter und Mieter\nObjekt: Hauptstrasse 5"),
 ("Steuerbescheid 2025", "Finanzamt Musterstadt\nBescheid fuer 2025 ueber Einkommensteuer"),
 ("Garantie Waschmaschine", "Elektro Markt\nGarantiekarte Waschmaschine WM-500"),
 ("Kontoauszug 11/2026", "Sparkasse\nKontoauszug Nr. 11 / 2026"),
]


def pdf(title, body):
    lines = [title] + body.split("\n")
    content = "BT /F1 20 Tf 60 760 Td (%s) Tj ET\n" % lines[0]
    y = 720
    for l in lines[1:]:
        content += "BT /F1 12 Tf 60 %d Td (%s) Tj ET\n" % (y, l)
        y -= 20
    for i in range(18):
        content += "0.85 g 60 %d 470 6 re f\n" % (600 - i * 24)
    objs = ["<< /Type /Catalog /Pages 2 0 R >>", "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
            "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>",
            "<< /Length %d >>\nstream\n%sendstream" % (len(content), content),
            "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>"]
    out = b"%PDF-1.4\n"
    offs = []
    for i, o in enumerate(objs):
        offs.append(len(out))
        out += ("%d 0 obj\n%s\nendobj\n" % (i + 1, o)).encode("latin-1")
    x = len(out)
    out += ("xref\n0 %d\n0000000000 65535 f \n" % (len(objs) + 1)).encode()
    for o in offs:
        out += ("%010d 00000 n \n" % o).encode()
    out += ("trailer << /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n" % (len(objs) + 1, x)).encode()
    return out


for i, (t, b) in enumerate(docs, start=1):
    p = os.path.join(DATA, "%d.pdf" % i)
    open(p, "wb").write(pdf(t, b))
    if sys.platform == "darwin":
        subprocess.run(["qlmanage", "-t", "-s", "400", "-o", DATA, p], capture_output=True)
        if os.path.exists(p + ".png"):
            os.replace(p + ".png", os.path.join(DATA, "%d.png" % i))
json.dump([{"title": t, "content": b} for t, b in docs],
          open(os.path.join(HERE, "data", "docs.json"), "w"))
print("Beispieldaten in", os.path.join(HERE, "data"))
