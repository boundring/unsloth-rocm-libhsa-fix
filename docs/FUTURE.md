# Future work

This document tracks the limitations of the current fix and the
improvements that were considered and either deferred or rejected.

## Limitations of the current fix

### 1. Reactive, not preventive

The path unit fires *after* the Unsloth installer has re-extracted
the broken library. The fix then runs and restores the symlink. The
window between extraction and fix is short (sub-second) and harmless
(no `llama-server` is running during an update), but a future
`unsloth` API change could close the loop on extraction without
giving us a chance to run.

**Mitigation:** wrap the `unsloth` CLI. See below.

### 2. Single-library coverage

The fix targets only `libhsa-runtime64.so.1`. The same pattern
(segfault in vendor-bundled ROCm library) could in principle affect
any of the bundled `.so` files: `libamdhip64.so.7`,
`librocblas.so.5`, `libhipblas.so.3`, `libhipblaslt.so.1`,
`librocsolver.so.0`, etc. The hardened `PathChanged` on the
directory catches *all* of them, but the fix script only repairs
`libhsa`.

**Mitigation:** if a future failure is reported on a different
library, add another `park` block to `scripts/fix-unsloth-libhsa.sh`
following the same pattern. The `PathChanged` watcher is already
in place to trigger it.

### 3. No `chattr +i` opt-in

The parked library is not immutable. A future Unsloth installer that
runs as a privileged user, or a future bug in the install logic,
could clobber the parked file. This is unlikely (the Unsloth
installer runs as the user, and the parked file is in the user's
own `~/.unsloth/` tree), but possible.

**Mitigation:** an opt-in `chattr +i` in the fix script, behind a
flag, would make the parked file truly un-overwritable. This would
also block a *legitimate* future bundle that contains a working
`libhsa-runtime64.so.1` — the user would have to undo the immutable
flag manually before the bundle would land.

**Decision:** not implemented. Document only. If a user wants
maximum protection and is willing to manage the flag themselves,
they can add it to the script.

### 4. No system ROCm version pinning

If the system ROCm package is updated to a version that is *also*
broken on gfx110X, the symlink will point to a broken library. The
fix will not notice.

**Mitigation:** pin the `hsa-rocr` package to the working version
in your distro's package manager. On Arch:

```sh
# Add to /etc/pacman.conf under [options]:
#   IgnorePkg = hsa-rocr
# Then check for new versions manually before upgrading.
```

Or rely on the smoke test (`UNSLOTH_FIX_VERIFY=1`) to catch it.

## Considered alternatives, deferred

### 1. Pre-update wrapper for the `unsloth` CLI

Move `~/.local/bin/unsloth` aside, install a wrapper script that
runs the fix and then `exec`s the real binary. This would catch
updates at the source, before any file is replaced.

**Why deferred:** The wrapper would not catch the case where Unsloth
Studio triggers the update internally (e.g. via a Python call to
`install_llama_prebuilt.py`). To catch that, we would have to
monkey-patch the Python module, which is invasive and brittle.

**When to reconsider:** if the reactive fix ever proves too slow in
practice. Currently the window is sub-second, so the user does not
notice.

### 2. File-system-level fix: `mount --bind`

Mount a real directory over `build/bin/` that contains the symlink
we want, with the rest of the prebuilt's files in a read-only
overlay. This would be the most bulletproof solution.

**Why deferred:** requires root, requires `mount` permissions, and
is per-mount. The systemd user unit model is much simpler.

### 3. Vendoring the fix into Unsloth Studio itself

Submit a PR to Unsloth that detects gfx110X at install time and
either skips the bundled libhsa or symlinks it preemptively.

**Why deferred:** this is the right answer, but it is on Unsloth's
roadmap, not ours. Until then, the user-side fix is what we have.

**Status:** unslothai/llama.cpp issue tracker should have the
upstream report. If you have an account there, please file the
issue if it isn't already.

### 4. A pyproject.toml for the fix

Package the fix as a Python `console_script` and a setuptools
entry point, so it can be installed with `pip install --user
unsloth-rocm-libhsa-fix`. This would be a more discoverable
distribution channel than a shell script.

**Why deferred:** a Python package for two shell scripts and three
systemd units is over-engineering. A git clone + `./install.sh` is
two commands; the user already has `git`; the system already has
`sh`. We can revisit if the user count grows.

## How to contribute

Open an issue or pull request on the repository. The bar is low:
the fix is small, the surface area is small, and the
documentation is extensive. We especially welcome:

- Confirmation that the fix works (or does not) on hardware we
  have not tested. See [`docs/COMPATIBILITY.md`](COMPATIBILITY.md)
  for the matrix.
- Reports of the same failure pattern in other bundled ROCm
  libraries.
- Improvements to the verification recipe.
- Translations of the documentation. The four-author
  `DOCUMENTATION.md` is currently in English; a translation would
  be welcome.
