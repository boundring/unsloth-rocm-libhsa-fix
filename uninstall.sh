#!/bin/sh
# uninstall.sh - Reverse the install. Restores the bundled library if
# it was parked, removes the systemd units, and disables the timer.

set -eu

# 1. Stop and disable the systemd units ────────────────────────────────
for unit in fix-unsloth-libhsa.path \
            fix-unsloth-libhsa.service \
            fix-unsloth-libhsa-backup.timer; do
    systemctl --user disable --now "$unit" 2>/dev/null || true
done
systemctl --user daemon-reload

# 2. Remove the unit files ─────────────────────────────────────────────
UNIT_DIR="$HOME/.config/systemd/user"
for unit in fix-unsloth-libhsa.path \
            fix-unsloth-libhsa.service \
            fix-unsloth-libhsa-backup.timer; do
    rm -f "$UNIT_DIR/$unit"
    rm -f "$UNIT_DIR/default.target.wants/$unit"
    rm -f "$UNIT_DIR/timers.target.wants/$unit"
    echo "removed: $UNIT_DIR/$unit"
done

# 3. Remove the fix script ─────────────────────────────────────────────
rm -f "$HOME/.local/bin/fix-unsloth-libhsa.sh"
echo "removed: $HOME/.local/bin/fix-unsloth-libhsa.sh"

# 4. Optionally restore the parked library ─────────────────────────────
# This is the *opposite* of the fix: it puts the bundled 1.21.x back in
# place. Most users will not want this; the file is parked precisely
# because it segfaults. We ask before doing it.
BAK_DIR="$HOME/.unsloth/llama.cpp/build/bin/hsa-bundled.bak"
LIB="$HOME/.unsloth/llama.cpp/build/bin/libhsa-runtime64.so.1"
LIB_UNVERSIONED="$HOME/.unsloth/llama.cpp/build/bin/libhsa-runtime64.so"

if [ -d "$BAK_DIR" ] && [ -L "$LIB" ]; then
    printf "Restore bundled libhsa from %s? [y/N] " "$BAK_DIR"
    read -r ans
    case "$ans" in
        y|Y|yes|YES)
            rm -f "$LIB" "$LIB_UNVERSIONED"
            for f in "$BAK_DIR"/libhsa-runtime64.so*; do
                [ -e "$f" ] && mv -f "$f" "$(dirname "$LIB")/"
            done
            rmdir "$BAK_DIR" 2>/dev/null || true
            echo "restored: bundled library is back in place (will likely segfault again)"
            ;;
        *)
            echo "skipped: leaving parked files at $BAK_DIR"
            ;;
    esac
fi

echo
echo "Uninstall complete. Restart any running unsloth-studio session for changes to take effect."
