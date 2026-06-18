#!/bin/sh
# install.sh - One-shot installer for the unsloth-rocm-libhsa-fix package.
# Idempotent. Safe to re-run.

set -eu

REPO_DIR="${REPO_DIR:-$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)}"

# 1. Sanity checks ─────────────────────────────────────────────────────
if [ "$(uname -s)" != "Linux" ]; then
    echo "ERROR: this fix is for Linux only. Detected: $(uname -s)" >&2
    exit 1
fi

if ! command -v systemctl >/dev/null 2>&1; then
    echo "ERROR: systemd is required (systemctl not found)." >&2
    exit 1
fi

if [ ! -d "$HOME/.unsloth/llama.cpp/build/bin" ]; then
    echo "ERROR: $HOME/.unsloth/llama.cpp/build/bin not found." >&2
    echo "       Run 'unsloth studio' at least once so the prebuilt is extracted." >&2
    exit 1
fi

if [ ! -e /opt/rocm/lib/libhsa-runtime64.so.1 ]; then
    echo "WARNING: /opt/rocm/lib/libhsa-runtime64.so.1 not found." >&2
    echo "         The system ROCm runtime is what we symlink to." >&2
    echo "         Install it with: sudo pacman -S hsa-rocr   (CachyOS / Arch)" >&2
    echo "         Continuing anyway; the fix script will no-op until it appears." >&2
fi

# 2. Install the fix script ────────────────────────────────────────────
mkdir -p "$HOME/.local/bin"
install -m 0755 "$REPO_DIR/scripts/fix-unsloth-libhsa.sh" "$HOME/.local/bin/fix-unsloth-libhsa.sh"
echo "installed: $HOME/.local/bin/fix-unsloth-libhsa.sh"

# 3. Install the systemd user units ────────────────────────────────────
UNIT_DIR="$HOME/.config/systemd/user"
mkdir -p "$UNIT_DIR"

for unit in fix-unsloth-libhsa.path \
            fix-unsloth-libhsa.service \
            fix-unsloth-libhsa-backup.timer; do
    install -m 0644 "$REPO_DIR/systemd/$unit" "$UNIT_DIR/$unit"
    echo "installed: $UNIT_DIR/$unit"
done

# 4. Reload + enable + start ───────────────────────────────────────────
systemctl --user daemon-reload
systemctl --user enable --now fix-unsloth-libhsa.path
systemctl --user enable --now fix-unsloth-libhsa-backup.timer

# 5. Run the fix once now to make sure we're in a good state ──────────
echo
echo "Running fix once to establish a clean baseline..."
"$HOME/.local/bin/fix-unsloth-libhsa.sh"

# 6. Report ────────────────────────────────────────────────────────────
echo
echo "Status:"
systemctl --user status fix-unsloth-libhsa.path --no-pager | head -5
echo "---"
systemctl --user status fix-unsloth-libhsa-backup.timer --no-pager | head -5
echo
echo "Verifying symlink chain:"
ls -la "$HOME/.unsloth/llama.cpp/build/bin/libhsa-runtime64"*
readlink -f "$HOME/.unsloth/llama.cpp/build/bin/libhsa-runtime64.so.1"
echo
echo "Install complete. See docs/VERIFICATION.md for a deeper check."
