#!/usr/bin/env bash
set -euo pipefail

# Standard cloud entrypoint for this repo.
# 1) Ensure dependencies exist
# 2) Start Expo in web mode by default

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

./setup.sh

exec npm run web
