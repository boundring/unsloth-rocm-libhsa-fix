# Solution: why a symlink, and not something cleverer

Several alternatives were considered. We chose the simple one.

## Alternatives we rejected

### 1. Wrap the `unsloth` CLI in a pre-update hook

Move `~/.local/bin/unsloth` aside, install a wrapper that runs the fix
first, then exec the real binary. This catches updates at the source.

**Why not:** The Unsloth installer can also be triggered by the
application itself (e.g. an internal "update available" notification).
A wrapper around the CLI would not catch that. To catch it, we would
have to wrap the `install_llama_prebuilt.py` function in the Python
package, which is invasive and brittle across Unsloth versions.

### 2. `chattr +i` on the parked files

Make the parked `libhsa-runtime64.so.1.21.0` immutable so the
installer cannot recreate it. The installer would then have to either
overwrite the symlink (which we catch) or fail outright (which is
arguably better behavior).

**Why not:** A future Unsloth release may bundle a working version of
`libhsa-runtime64.so.1` for gfx110X. We don't want to make that
update impossible. We want the symlink to *re*place the working
bundle when the working bundle arrives. The `PathChanged` watcher
already does this for free; `chattr +i` would defeat it.

We could add an opt-in `chattr +i` flag (e.g. via an environment
variable or a flag to `install.sh`). Tracked in
[`docs/FUTURE.md`](FUTURE.md).

### 3. Use `LD_LIBRARY_PATH` to override

Set `LD_LIBRARY_PATH=/opt/rocm/lib` in the launcher environment. The
dynamic linker would prefer the system library over the bundled one.

**Why not:** The prebuilt is built with `RUNPATH=$ORIGIN` set in the
binaries. `RUNPATH` takes precedence over `LD_LIBRARY_PATH` for direct
dependencies. We would have to use `LD_PRELOAD` instead, but
`LD_PRELOAD` of a full `.so` from a different ABI than the bundled
one (1.18 vs 1.21) can cause secondary symbol-version mismatches.
The symlink approach is the least invasive way to put the system
library at the path the binary is hard-coded to look for.

### 4. Build llama.cpp from source

Install `llama.cpp` from the AUR and point Unsloth at it.

**Why not:** This is the "right" answer for someone starting fresh,
but it abandons Unsloth's prebuilt distribution model. Unsloth's
prebuilt is itself a delta: it contains custom ROCm patches and the
Gemma multimodal wiring. Replacing the prebuilt with a stock llama.cpp
build means losing those. This package preserves the prebuilt and
patches only one file.

### 5. Patch the bundled library at the source

Open the bundled `libhsa-runtime64.so.1.21.0` in a hex editor and
change the symbol that crashes. Ship a binary diff.

**Why not:** It would be different for every future bundle. It
violates the principle of least surprise. It is also a non-trivial
amount of work, and we don't have a test that proves the patched
library is correct.

## Why we chose a symlink

A symlink is the smallest change that produces the right behavior:

- The bundled library, which segfaults, is moved aside and preserved
  (not deleted, so the user can restore it for upstream debugging).
- The system library, which works, is exposed at the path the binary
  expects.
- The change is reversible: remove the symlink, move the parked file
  back, and the system is exactly as Unsloth left it.
- The change is idempotent: re-running the fix script is safe.
- The change is detectable: the system journal logs every invocation
  through the systemd path unit, so a future failure leaves a trail.

The rest of the package is plumbing: a systemd path unit to make the
fix re-apply on update, a daily backup timer for the case the path
unit misses, a small shell script to do the actual work, and a
verification recipe.
