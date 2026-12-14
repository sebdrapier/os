#!/usr/bin/env bash
# Commande os, liste des apps et synchro Flatpak.
set -euo pipefail
install -Dm755 "$CTX/bin/os" /usr/bin/os
install -Dm644 "$CTX/flatpaks.list" /usr/share/os/flatpaks.list
systemctl enable os-flatpak-sync.service
