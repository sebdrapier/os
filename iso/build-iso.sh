#!/usr/bin/env bash
# Construit l'ISO d'installation : netinstall Fedora officielle (signature vérifiée) + kickstart iso/os.ks.
# Usage : iso/build-iso.sh <sortie.iso>   — outils : curl gnupg2 fedora-gpg-keys lorax (mkksiso) pykickstart
# Pas de bootc-image-builder : son rpm (CentOS) ne lit pas les paquets Fedora 45 de l'installateur.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=$(realpath -m "${1:?usage : iso/build-iso.sh <sortie.iso>}")
V=$(grep -oP '^FROM quay\.io/fedora/fedora-bootc:\K[0-9]+' Containerfile)   # même Fedora que l'image
BASE=https://dl.fedoraproject.org/pub/fedora/linux/releases/$V/Everything/x86_64/iso
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

ksvalidator iso/os.ks

sums=$(curl -sfL --retry 3 "$BASE/" | grep -oE "Fedora-Everything-$V-[0-9.]+-x86_64-CHECKSUM" | head -1)
[ -n "$sums" ] || { echo "ERREUR : CHECKSUM de Fedora $V introuvable" >&2; exit 1; }
curl -sfL --retry 3 -o "$WORK/CHECKSUM" "$BASE/$sums"
gpg --dearmor < "/usr/share/pki/rpm-gpg/RPM-GPG-KEY-fedora-$V-primary" > "$WORK/fedora.gpg"
gpgv --keyring "$WORK/fedora.gpg" "$WORK/CHECKSUM"

iso=$(grep -oE "Fedora-Everything-netinst-x86_64-$V-[0-9.]+\.iso" "$WORK/CHECKSUM" | head -1)
curl -fL --retry 3 -o "$WORK/$iso" "$BASE/$iso"
(cd "$WORK" && sha256sum -c --ignore-missing CHECKSUM)

mkdir -p "$(dirname "$OUT")"
mkksiso --ks iso/os.ks "$WORK/$iso" "$OUT"
echo "ISO prête : $OUT"
