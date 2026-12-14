#!/usr/bin/env bash
# Penguin Mail n'a ni dépôt ni Flatpak : RPM de la dernière release GitHub.
# Version lue via la redirection /releases/latest (pas d'API : pas de limite de requêtes en CI).
set -euo pipefail
tag=$(curl -sfI --retry 3 https://github.com/c9dev/penguin-mail/releases/latest \
  | grep -i '^location:' | grep -oE '/tag/v[^[:space:]]+' | cut -d/ -f3)
[ -n "$tag" ] || { echo "ERREUR : dernière version de Penguin Mail introuvable" >&2; exit 1; }
ver=${tag#v}
dnf -y install --setopt=install_weak_deps=False \
  "https://github.com/c9dev/penguin-mail/releases/download/$tag/penguin-mail-$ver-1.x86_64.rpm"
