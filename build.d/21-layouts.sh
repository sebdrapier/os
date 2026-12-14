#!/usr/bin/env bash
# Livre les dispositions et fait de « sobre » la disposition par défaut (base dconf système).
set -euo pipefail
mkdir -p /usr/share/os/layouts
cp "$CTX"/layouts/*.dconf /usr/share/os/layouts/
cp /usr/share/os/layouts/sobre.dconf /etc/dconf/db/local.d/10-layout
