#!/usr/bin/env bash
# Compile les réglages par défaut (files/etc/dconf/db/local.d) : toujours en dernier.
set -euo pipefail
dconf update
