#!/usr/bin/env bash
# Mises à jour : préparées chaque jour, appliquées au redémarrage choisi par l'utilisateur (jamais forcé).
set -euo pipefail
systemctl mask bootc-fetch-apply-updates.timer
systemctl enable os-update.timer
systemctl --global enable os-update-notify.path
