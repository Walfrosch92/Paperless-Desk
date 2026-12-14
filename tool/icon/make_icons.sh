#!/bin/bash
# Erzeugt macos/Runner/Assets.xcassets/AppIcon und windows/runner/resources/app_icon.ico
# aus den gerenderten PNGs (nur macOS: braucht sips).
set -e
cd "$(dirname "$0")/../.."
mkdir -p macos/Runner/AppIcon.icon/Assets
flutter test tool/icon/render_icon_test.dart
SET=macos/Runner/Assets.xcassets/AppIcon.appiconset
for s in 16 32 64 128 256 512 1024; do
  sips -z $s $s tool/icon/icon_macos.png --out "$SET/app_icon_$s.png" >/dev/null
done
TMP=$(mktemp -d)
for s in 16 24 32 48 64 128 256; do
  sips -z $s $s tool/icon/icon_windows.png --out "$TMP/$s.png" >/dev/null
done
python3 - "$TMP" windows/runner/resources/app_icon.ico <<'PY'
import struct, sys, os
d, out = sys.argv[1], sys.argv[2]
sizes = [16, 24, 32, 48, 64, 128, 256]
data = [open(os.path.join(d, "%d.png" % s), "rb").read() for s in sizes]
head = struct.pack("<HHH", 0, 1, len(sizes))
off = 6 + 16 * len(sizes)
entries = b""
for s, b in zip(sizes, data):
    entries += struct.pack("<BBBBHHII", s % 256, s % 256, 0, 0, 1, 32, len(b), off)
    off += len(b)
open(out, "wb").write(head + entries + b"".join(data))
PY
cp tool/icon/icon_windows.png windows/installer/icon_256.png 2>/dev/null || true
echo "Symbole aktualisiert."
