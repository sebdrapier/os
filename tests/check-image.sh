#!/usr/bin/env bash
# Vérifie une image construite, sans la démarrer : tests/check-image.sh [image]
# Lance chaque contrôle dans un conteneur de l'image et affiche OK / ÉCHEC.
set -uo pipefail
IMG=${1:-localhost/os:dev}
ENGINE=$(command -v podman || command -v docker)
fail=0
check() { # $1 = description, $2 = commande shell exécutée dans l'image
  if "$ENGINE" run --rm "$IMG" bash -c "$2" >/dev/null 2>&1; then echo "OK     $1"; else echo "ÉCHEC  $1"; fail=1; fi
}

# Tâche 1
check "aucune app GNOME par défaut" '! rpm -q gnome-maps gnome-weather gnome-contacts gnome-calculator gnome-software firefox'
check "cible graphique + GDM" '[ "$(systemctl get-default)" = graphical.target ] && systemctl is-enabled gdm'

# Tâche 2
check "aucun greffon VPN" '! rpm -qa | grep -qi vpn'
check "socle installé" 'rpm -q NetworkManager-wifi pipewire wireplumber bluez power-profiles-daemon fprintd cups sane-airscan fwupd nautilus flatpak'
check "module ntsync chargé au démarrage" 'grep -qx ntsync /etc/modules-load.d/ntsync.conf'
check "accélération vidéo RPM Fusion" 'rpm -q mesa-va-drivers-freeworld'
check "langue fr_FR" 'grep -qx "LANG=fr_FR.UTF-8" /etc/locale.conf && rpm -q glibc-langpack-fr'
check "claviers us+intl puis fr" 'dconf dump /org/gnome/desktop/input-sources/ 2>/dev/null | grep -q "us+intl" || grep -rq "us+intl" /etc/dconf/db/local.d/'
check "base dconf compilée après les réglages" '[ /etc/dconf/db/local -nt /etc/dconf/db/local.d/00-locale ]'
check "remote Flathub" 'grep -q "dl.flathub.org" /etc/flatpak/remotes.d/flathub.flatpakrepo'

exit $fail
