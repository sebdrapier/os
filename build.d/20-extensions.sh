#!/usr/bin/env bash
# Extensions absentes des dépôts Fedora : téléchargées sur extensions.gnome.org pour la version de GNOME de l'image.
# Échoue si une extension n'existe pas pour cette version (SPEC §3 : on ne monte pas Fedora sans elles).
set -euo pipefail
SHELL_MAJOR=$(gnome-shell --version | grep -oE '[0-9]+' | head -1)
EXT_DIR=/usr/share/gnome-shell/extensions
FROM_EGO=(arcmenu@arcmenu.com tilingshell@ferrarodomenico.com clipboard-indicator@tudmotu.com)
ALL=(dash-to-panel@jderose9.github.com dash-to-dock@micxgx.gmail.com appindicatorsupport@rgcjonas.gmail.com
     gsconnect@andyholmes.github.io "${FROM_EGO[@]}")

for uuid in "${FROM_EGO[@]}"; do
  zip=/tmp/$uuid.zip
  curl -sfL --retry 3 -o "$zip" \
    "https://extensions.gnome.org/download-extension/$uuid.shell-extension.zip?shell_version=$SHELL_MAJOR"
  rm -rf "${EXT_DIR:?}/$uuid" && mkdir -p "$EXT_DIR/$uuid"
  python3 -m zipfile -e "$zip" "$EXT_DIR/$uuid"
  rm -f "$zip"
done

# Chaque extension doit déclarer la version de GNOME de l'image ; ses schémas vont dans le répertoire système.
for uuid in "${ALL[@]}"; do
  grep -q "\"$SHELL_MAJOR\"" "$EXT_DIR/$uuid/metadata.json" \
    || { echo "ERREUR : $uuid ne supporte pas GNOME $SHELL_MAJOR" >&2; exit 1; }
  if [ -d "$EXT_DIR/$uuid/schemas" ]; then
    cp "$EXT_DIR/$uuid"/schemas/*.gschema.xml /usr/share/glib-2.0/schemas/
    glib-compile-schemas "$EXT_DIR/$uuid/schemas"   # certaines extensions lisent leurs propres réglages compilés
  fi
  chmod -R a+rX "$EXT_DIR/$uuid"
done
glib-compile-schemas /usr/share/glib-2.0/schemas

mkdir -p /usr/share/os
printf '%s\n' "${ALL[@]}" > /usr/share/os/extensions.txt
