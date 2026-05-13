#!/bin/bash
# Usage:
#   ./scripts/gem5_patch.sh generate   - save current gem5 changes to patches/gem5.patch
#   ./scripts/gem5_patch.sh apply      - apply patches/gem5.patch to gem5 submodule

set -e

PATCH_DIR="$FSMESI_ROOT/patches"
PATCH_FILE="$PATCH_DIR/gem5.patch"
GEM5_DIR="$FSMESI_ROOT/gem5"

case "${1:-}" in
  generate)
    mkdir -p "$PATCH_DIR"
    cd "$GEM5_DIR"

    # Stage all changes (new files + modifications) without committing
    git add -A

    if git diff --cached --quiet; then
      echo "No staged changes in gem5 to generate a patch from."
      git reset HEAD -- . 2>/dev/null || true
      exit 1
    fi

    git diff --cached --binary > "$PATCH_FILE"
    git reset HEAD -- . 2>/dev/null || true

    echo "Patch saved to $PATCH_FILE"
    echo "Files included:"
    git apply --stat "$PATCH_FILE"
    ;;

  apply)
    if [ ! -f "$PATCH_FILE" ]; then
      echo "No patch file found at $PATCH_FILE"
      exit 1
    fi

    cd "$GEM5_DIR"

    echo "Applying $PATCH_FILE ..."
    git apply --check "$PATCH_FILE" && git apply --binary "$PATCH_FILE"
    echo "Patch applied successfully."
    ;;

  *)
    echo "Usage: $0 {generate|apply}"
    exit 1
    ;;
esac
