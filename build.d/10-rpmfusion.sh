#!/usr/bin/env bash
# Accélération vidéo matérielle complète (H.264/H.265) via les pilotes Mesa « freeworld » de RPM Fusion.
set -euo pipefail
V=$(rpm -E %fedora)
dnf -y install --setopt=install_weak_deps=False \
  "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$V.noarch.rpm"
dnf -y install --setopt=install_weak_deps=False mesa-va-drivers-freeworld
