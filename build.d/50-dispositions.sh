#!/usr/bin/env bash
# App « Dispositions » (SPEC §5).
set -euo pipefail
A="$CTX/apps/dispositions"
install -Dm755 "$A/dispositions.py" /usr/bin/os-dispositions
install -Dm644 "$A/org.os.Dispositions.desktop" /usr/share/applications/org.os.Dispositions.desktop
install -Dm644 -t /usr/share/os/previews "$A"/previews/*.svg
