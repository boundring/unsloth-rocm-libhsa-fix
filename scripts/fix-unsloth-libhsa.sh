#!/bin/sh
# fix-unsloth-libhsa.sh - Re-apply the Unsloth Studio ROCm fixes after
# `unsloth studio update` or a reinstall clobbers them. Idempotent; safe to
# run any time.
#
# Fix 1: the Unsloth/lemonade-sdk prebuilt llama.cpp bundles
# libhsa-runtime64.so.1 (1.21.x) that segfaults in
# rocr::AMD::GpuAgent::InitDma() while initializing the HSA agent on
# gfx110X (RDNA 3). The system runtime (/opt/rocm/lib, pacman hsa-rocr)
# initializes both agents fine, so we park the bundled copies and
# symlink to the system one.
#
# Fix 2: install.sh rewrites ~/.local/share/unsloth/studio.conf, dropping
# the ROCR_VISIBLE_DEVICES=0 export that hides the iGPU from Studio.
#
# Housekeeping: prune unsloth_studio.rollback.* dirs (left only by failed or
# cancelled updates; a successful update removes its own), keeping the newest
# as the recovery copy. Each is a full ~15GB venv, so they add up fast.
#
# Optional smoke test: set UNSLOTH_FIX_VERIFY=1 in the environment to
# invoke `llama-server --version` after the symlink is in place, so a
# failed hsa_init() would surface here instead of at next model load.
#
# Triggered by fix-unsloth-libhsa.path and fix-unsloth-libhsa-backup.timer
# (systemd user units).

set -u

# ── Config ──
# These can be overridden by environment variables for testing or
# non-standard installs. The systemd units do not set them, so the
# defaults apply in production.
BIN_DIR="${UNSLOTH_BIN_DIR:-$HOME/.unsloth/llama.cpp/build/bin}"
LIB="${UNSLOTH_LIB:-$BIN_DIR/libhsa-runtime64.so.1}"
SYSTEM_LIB="${UNSLOTH_SYSTEM_LIB:-/opt/rocm/lib/libhsa-runtime64.so.1}"
BAK_DIR="${UNSLOTH_BAK_DIR:-$BIN_DIR/hsa-bundled.bak}"
CONF="${UNSLOTH_CONF:-$HOME/.local/share/unsloth/studio.conf}"
LOG="${UNSLOTH_FIX_LOG:-$HOME/.unsloth/libhsa-fix.log}"

log() {
    printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" >> "$LOG"
}

notify() {
    command -v notify-send >/dev/null 2>&1 && \
        notify-send -a "Unsloth ROCm fix" "$1" 2>/dev/null
}

fixed_something=false

# ── Fix 1: libhsa symlink ──
if [ -e "$SYSTEM_LIB" ] && [ -d "$BIN_DIR" ]; then
    if [ -e "$LIB" ] && [ ! -L "$LIB" ]; then
        mkdir -p "$BAK_DIR"
        for f in "$BIN_DIR"/libhsa-runtime64.so.1*; do
            [ -L "$f" ] && continue
            mv -f "$f" "$BAK_DIR/" && log "parked bundled $(basename "$f")"
        done
        ln -sf "$SYSTEM_LIB" "$LIB"
        log "re-created symlink $LIB -> $SYSTEM_LIB"
        fixed_something=true
    elif [ ! -e "$LIB" ]; then
        ln -sf "$SYSTEM_LIB" "$LIB"
        log "created missing symlink $LIB -> $SYSTEM_LIB"
        fixed_something=true
    fi
    # Belt-and-suspenders: keep the unversioned soname pointing at the
    # versioned one. Some prebuilt extraction steps place a regular
    # file at libhsa-runtime64.so without the .1 suffix.
    if [ -e "$BIN_DIR/libhsa-runtime64.so" ] && [ ! -L "$BIN_DIR/libhsa-runtime64.so" ]; then
        mv -f "$BIN_DIR/libhsa-runtime64.so" "$BAK_DIR/"
        log "parked bundled libhsa-runtime64.so (unversioned)"
        fixed_something=true
    fi
    if [ ! -L "$BIN_DIR/libhsa-runtime64.so" ]; then
        ln -sf libhsa-runtime64.so.1 "$BIN_DIR/libhsa-runtime64.so"
        log "linked unversioned libhsa-runtime64.so -> libhsa-runtime64.so.1"
    fi
fi

# ── Fix 2: studio.conf ROCR export ──
if [ -f "$CONF" ] && ! grep -q 'ROCR_VISIBLE_DEVICES' "$CONF"; then
    cat >> "$CONF" <<'EOF'

# Hide the Raphael iGPU (gfx1036) from ROCm: only the RX 7900 XT
# (device 0) should run models. Re-added by fix-unsloth-libhsa.sh.
export ROCR_VISIBLE_DEVICES=0
EOF
    log "re-added ROCR_VISIBLE_DEVICES=0 to studio.conf"
    fixed_something=true
fi

if [ "$fixed_something" = true ]; then
    notify "Re-applied ROCm fixes after an Unsloth update (llama.cpp HSA runtime symlink / studio.conf)."
fi

# ── Housekeeping: keep only the newest rollback venv ──
STUDIO_DIR="${UNSLOTH_STUDIO_DIR:-$HOME/.unsloth/studio}"
if [ -d "$STUDIO_DIR" ]; then
    # Newest first; skip the first match, delete the rest. Only exact
    # rollback-stamp dirs are touched, never the live unsloth_studio venv.
    ls -dt "$STUDIO_DIR"/unsloth_studio.rollback.* 2>/dev/null | tail -n +2 | \
    while IFS= read -r old; do
        [ -d "$old" ] || continue
        rm -rf "$old" && log "pruned old rollback $(basename "$old")"
    done
fi

# ── Optional verification ──
if [ "${UNSLOTH_FIX_VERIFY:-0}" = "1" ] && [ -x "$BIN_DIR/llama-server" ]; then
    if "$BIN_DIR/llama-server" --version >/dev/null 2>&1; then
        log "smoke test ok: llama-server --version succeeded"
    else
        rc=$?
        log "smoke test FAILED: llama-server --version exited $rc"
        notify "Unsloth ROCm fix: smoke test FAILED (llama-server exit $rc). Check $LOG."
    fi
fi

exit 0
