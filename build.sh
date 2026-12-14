#!/usr/bin/env bash
# Construit l'image : dépôts (build.d/0*), paquets (packages.list), fichiers (files/), puis le reste de build.d/.
set -euo pipefail
CTX=/ctx
export CTX

run_scripts() { # $1 = motif de nom
  for s in "$CTX"/build.d/$1; do
    [ -e "$s" ] || continue
    echo ">> $(basename "$s")"
    bash "$s"
  done
}

run_scripts '0*.sh'

mapfile -t pkgs < <(sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e 's/^[[:space:]]*//' "$CTX/packages.list" | grep -v '^$')
dnf -y install --setopt=install_weak_deps=False "${pkgs[@]}"

cp -a "$CTX/files/." /
rm -f /.gitkeep

run_scripts '[1-9]*.sh'

systemctl set-default graphical.target
systemctl enable gdm.service
dnf clean all
# Ménage pour bootc container lint : rien dans /run, /tmp ni les journaux.
rm -rf /run/dnf /run/cups /run/selinux-policy /var/log/dnf5.log* /tmp/* /var/tmp/*
