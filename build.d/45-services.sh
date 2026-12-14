#!/usr/bin/env bash
set -euo pipefail
systemctl enable docker.socket os-docker-group.service
