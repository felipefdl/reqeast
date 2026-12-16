#!/bin/bash
# App Store art without Pixelmator (scripts/compose-store-art.py, Pillow). Playbook: scripts/SCREENSHOTS.md
#
#   bash scripts/compose-store-art.sh              # iPhone Duo finals, all locales (default target: duo)
#   LANGS=en bash scripts/compose-store-art.sh duo
#   bash scripts/compose-store-art.sh header       # assets/app-store/header/<fastlane locale>.png (LANGS too)
#
# duo validates the raws first (exact size, no alpha, painted demos) and the finals after.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGETS=("${@:-duo}")
LANGS="${LANGS:-en,zh-Hans,zh-Hant,ja,fr,pt-BR,es,ko,de}"
export LANGS

# The first python3 with Pillow: Homebrew's after `brew install pillow`, or Xcode's /usr/bin/python3, which ships it.
PYTHON=""
for candidate in python3 /usr/bin/python3; do
    if "$candidate" -c 'import PIL' 2>/dev/null; then
        PYTHON="$candidate"
        break
    fi
done
if [ -z "$PYTHON" ]; then
    echo "No python3 with Pillow. Install it with: brew install pillow"
    exit 1
fi

for target in "${TARGETS[@]}"; do
    if [ "$target" = "duo" ]; then
        DEVICES=duo bash "$SCRIPT_DIR/validate-screenshots.sh" --raws-only
    fi
    "$PYTHON" "$SCRIPT_DIR/compose-store-art.py" "$target"
    if [ "$target" = "duo" ]; then
        DEVICES=duo bash "$SCRIPT_DIR/validate-screenshots.sh" --finals-only
    fi
done
