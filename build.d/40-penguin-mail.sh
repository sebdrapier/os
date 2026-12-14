#!/usr/bin/env bash
# Penguin Mail n'a ni dépôt ni Flatpak : RPM de la dernière release GitHub.
set -euo pipefail
url=$(curl -sfL --retry 3 https://api.github.com/repos/c9dev/penguin-mail/releases/latest \
  | grep -oE '"browser_download_url": *"[^"]+x86_64\.rpm"' | cut -d'"' -f4)
[ -n "$url" ] || { echo "ERREUR : RPM Penguin Mail introuvable" >&2; exit 1; }
dnf -y install --setopt=install_weak_deps=False "$url"
