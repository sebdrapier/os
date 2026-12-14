#!/usr/bin/env bash
# Dépôts tiers, tous signés (gpgcheck=1). Exécuté avant l'installation de packages.list.
set -euo pipefail
V=$(rpm -E %fedora)
copr() { # $1 = propriétaire/projet
  curl -sfL --retry 3 -o "/etc/yum.repos.d/${1/\//-}.repo" \
    "https://copr.fedorainfracloud.org/coprs/$1/repo/fedora-$V/${1/\//-}-fedora-$V.repo"
}
copr scottames/ghostty   # référencé par la doc officielle de Ghostty
copr imput/helium        # dépôt officiel de Helium (helium-bin)

curl -sfL --retry 3 -o /etc/yum.repos.d/mise.repo https://mise.jdx.dev/rpm/mise.repo

cat > /etc/yum.repos.d/vscode.repo <<'REPO'
[code]
name=Visual Studio Code
baseurl=https://packages.microsoft.com/yumrepos/vscode
enabled=1
gpgcheck=1
gpgkey=https://packages.microsoft.com/keys/microsoft.asc
REPO
