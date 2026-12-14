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

check "bibliothèques du bureau complètes (gnome-shell, GTK4)" '! ldd /usr/bin/gnome-shell /usr/lib64/libgtk-4.so.1 /usr/lib64/libadwaita-1.so.0 | grep -q "not found"'

# Tâche 2
check "aucun greffon VPN" '! rpm -qa | grep -qi vpn'
check "socle installé" 'rpm -q NetworkManager-wifi pipewire wireplumber bluez power-profiles-daemon fprintd cups sane-airscan fwupd nautilus flatpak'
check "module ntsync chargé au démarrage" 'grep -qx ntsync /etc/modules-load.d/ntsync.conf'
check "accélération vidéo RPM Fusion" 'rpm -q mesa-va-drivers-freeworld'
check "langue fr_FR" 'grep -qx "LANG=fr_FR.UTF-8" /etc/locale.conf && rpm -q glibc-langpack-fr'
check "claviers us+intl puis fr" 'dconf dump /org/gnome/desktop/input-sources/ 2>/dev/null | grep -q "us+intl" || grep -rq "us+intl" /etc/dconf/db/local.d/'
check "base dconf compilée après les réglages" '[ /etc/dconf/db/local -nt /etc/dconf/db/local.d/00-locale ]'
check "remote Flathub" 'grep -q "dl.flathub.org" /etc/flatpak/remotes.d/flathub.flatpakrepo'

# Tâche 3
EXTS="dash-to-panel@jderose9.github.com dash-to-dock@micxgx.gmail.com arcmenu@arcmenu.com tilingshell@ferrarodomenico.com appindicatorsupport@rgcjonas.gmail.com gsconnect@andyholmes.github.io clipboard-indicator@tudmotu.com"
check "7 extensions installées pour le GNOME de l'image" "for e in $EXTS; do [ -f /usr/share/gnome-shell/extensions/\$e/metadata.json ] || exit 1; grep -q \"\\\"\$(gnome-shell --version | grep -oE '[0-9]+' | head -1)\\\"\" /usr/share/gnome-shell/extensions/\$e/metadata.json || exit 1; done"
check "liste des extensions livrée" "[ \$(wc -l < /usr/share/os/extensions.txt) -eq 7 ]"
check "schémas des extensions compilés" 'gsettings list-schemas | grep -q org.gnome.shell.extensions.arcmenu && gsettings list-schemas | grep -q org.gnome.shell.extensions.tilingshell'
check "les 12 dispositions de Zorin Pro livrées" 'for l in sobre windows windows11 windows-classique macos chromeos compacte ubuntu elementary cinnamon gnome tactile; do grep -q enabled-extensions /usr/share/os/layouts/$l.dconf || { echo $l; exit 1; }; done'
check "chaque disposition : extensions installées, menu ArcMenu valide, aperçu, nom dans l app" 'for f in /usr/share/os/layouts/*.dconf; do l=$(basename $f .dconf); for e in $(grep ^enabled-extensions $f | grep -o "[a-z0-9.@-]*@[a-z0-9.-]*"); do [ -d /usr/share/gnome-shell/extensions/$e ] || { echo "$l: $e"; exit 1; }; done; m=$(grep -o "^menu-layout=.*" $f | cut -d"'"'"'" -f2); [ -z "$m" ] || grep -q "value=.$m." /usr/share/gnome-shell/extensions/arcmenu@arcmenu.com/schemas/*.xml || { echo "$l: menu $m"; exit 1; }; [ -s /usr/share/os/previews/$l.png ] || { echo "$l: aperçu"; exit 1; }; grep -q "(\"$l\"," /usr/bin/os-dispositions || { echo "$l: app"; exit 1; }; done'
check "sobre = disposition par défaut" 'cmp -s /usr/share/os/layouts/sobre.dconf /etc/dconf/db/local.d/10-layout'

check "ArcMenu : bibliothèque GMenu présente" 'ls /usr/lib64/girepository-1.0/GMenu-3.0.typelib'
check "réglages compilés dans chaque extension qui en a" 'for d in /usr/share/gnome-shell/extensions/*/schemas; do [ -f "$d/gschemas.compiled" ] || { echo "$d"; exit 1; }; done'

check "fond d'écran par défaut livré" 'f=$(grep -h "^picture-uri=" /etc/dconf/db/local.d/05-fond | head -1 | cut -d"'"'"'" -f2 | sed "s|file://||"); [ -s "$f" ] && grep -q "picture-uri-dark" /etc/dconf/db/local.d/05-fond'

check "favoris : chaque app épinglée existe (image ou flatpaks.list)" '[ -f /etc/dconf/db/local.d/06-favoris ] && for id in $(grep -ho "[A-Za-z0-9.-]*\.desktop" /etc/dconf/db/local.d/06-favoris | sort -u); do [ -f /usr/share/applications/$id ] || grep -qx "${id%.desktop}" /usr/share/os/flatpaks.list || { echo $id; exit 1; }; done'
check "manettes reconnues par Steam (règles udev)" 'rpm -q steam-devices'

# Tâche 4
check "apps intégrées installées" 'rpm -q ghostty code penguin-mail helium-bin moby-engine distrobox mise'
check "dépôts tiers signés (gpgcheck=1)" 'for r in /etc/yum.repos.d/{scottames-ghostty,imput-helium,vscode,mise}.repo; do grep -q "^gpgcheck=1" "$r" || exit 1; done'
check "Bitwarden imposé dans Helium" 'grep -rqs nngceckbapebfimnlniiiahkandclblb /etc/helium/policies/managed/ /etc/chromium/policies/managed/'
check "double-clic .exe → Faugus" 'grep -q "^application/x-ms-dos-executable=io.github.Faugus.faugus-launcher.desktop" /etc/xdg/mimeapps.list'
check "Docker actif au démarrage + utilisateurs ajoutés au groupe" 'systemctl is-enabled docker.socket && systemctl is-enabled os-docker-group.service'

# Tâche 5
check "commande os installée" '/usr/bin/os --help | grep -q layout'
check "liste des apps livrée (16 apps)" '[ $(grep -cvE "^\s*(#|$)" /usr/share/os/flatpaks.list) -eq 16 ]'
check "synchro Flatpak au démarrage, après le réseau" 'systemctl is-enabled os-flatpak-sync.service && grep -q network-online.target /usr/lib/systemd/system/os-flatpak-sync.service'
check "synchro Flatpak ne bloque pas le démarrage" 'grep -qx "Type=exec" /usr/lib/systemd/system/os-flatpak-sync.service'

# Tâche 6
check "mise à jour quotidienne préparée (timer actif)" 'systemctl is-enabled os-update.timer && grep -q "os update" /usr/lib/systemd/system/os-update.service'
check "jamais de redémarrage automatique" '[ "$(systemctl is-enabled bootc-fetch-apply-updates.timer 2>&1)" = masked ]'
check "notification « redémarrer » pour chaque utilisateur" 'systemctl --global is-enabled os-update-notify.path && grep -q update-staged /usr/lib/systemd/user/os-update-notify.path'

# Tâche 7
check "app Dispositions installée" '[ -x /usr/bin/os-dispositions ] && grep -q "^Exec=os-dispositions" /usr/share/applications/org.os.Dispositions.desktop && ls /usr/share/os/previews/sobre.png'
check "bibliothèques GTK4 + libadwaita de l'app présentes" 'python3 -c "import gi; gi.require_version(\"Gtk\",\"4.0\"); gi.require_version(\"Adw\",\"1\")"'

# Tâche 8
check "image signée exigée (policy.json)" 'python3 -c "import json;p=json.load(open(\"/etc/containers/policy.json\"));r=p[\"transports\"][\"docker\"][\"ghcr.io/sebdrapier/os\"][0];assert r[\"type\"]==\"sigstoreSigned\" and r[\"keyPath\"]==\"/etc/pki/containers/os.pub\""'
check "clé publique de signature livrée" 'grep -q "BEGIN PUBLIC KEY" /etc/pki/containers/os.pub && grep -q "use-sigstore-attachments: true" /etc/containers/registries.d/ghcr.io-sebdrapier.yaml'

exit $fail
