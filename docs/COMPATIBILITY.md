# Compatibility

What this fix is and is not expected to work on.

## Hardware

| GPU generation | gfx target | Bundled libhsa | System libhsa | Status |
|---|---|---|---|---|
| RDNA 3 (RX 7000) | `gfx110X` | 1.21.x segfaults | 1.18.x works | **Covered by this fix** |
| RDNA 2 (RX 6000) | `gfx103X` | 1.21.x | 1.18.x | Untested; expected to work |
| RDNA 4 (RX 9000) | `gfx120X` | 1.21.x | 1.18.x | Untested; expected to work |
| RDNA 1 (RX 5000) | `gfx101X` | 1.21.x | 1.18.x | Untested; likely works |
| Vega / Navi (pre-RDNA) | `gfx900`-`gfx1030` | 1.21.x | 1.18.x | Untested; likely works |
| Integrated (Raphael etc.) | `gfx1036` | 1.21.x | 1.18.x | Should work, but `ROCR_VISIBLE_DEVICES=0` hides it anyway |

The fix is *neutral* on generations other than RDNA 3. It does not
make the system library worse on those GPUs; it only changes which
copy of the library the prebuilt `llama-server` loads. If the bundled
copy works on your hardware, the system copy will also work, because
both are the same library API and ABI. If the bundled copy segfaults
on your hardware, the system copy is the one to use.

## Distro

| Distro | Status |
|---|---|
| CachyOS | Tested |
| Arch Linux | Expected to work; the path to `/opt/rocm/lib/libhsa-runtime64.so.1` is the same. Install `hsa-rocr` from the AUR or `pacman -S rocm-hip-sdk` from `[extra]`. |
| Ubuntu | Possible but the path to the system libhsa is `/opt/rocm/lib/...` only with the AMD upstream installer; the distro package puts it elsewhere. Override `UNSLOTH_SYSTEM_LIB` in the fix script. |
| Fedora | Same caveat as Ubuntu. The path may differ. |
| Other | Probably needs path overrides. |

Override the path by setting `UNSLOTH_SYSTEM_LIB` in your shell
environment before running `install.sh`, or by editing
`scripts/fix-unsloth-libhsa.sh` directly.

## ROCm version

| `hsa-rocr` version | `libhsa-runtime64.so.1` | Works as system lib? |
|---|---|---|
| 1.18.0 | `libhsa-runtime64.so.1.18.0` | Yes (tested) |
| 1.17.0 and older | earlier | Untested; should work, but verify |
| 1.19.0+ | later | Untested; the symlink will point to whatever is current |

If a system update moves the system library, the daily backup timer
will run the fix script, which will re-create the symlink to the
*new* system library. If the new library is also broken on gfx110X,
the smoke test (with `UNSLOTH_FIX_VERIFY=1`) will catch it.

## Unsloth prebuilt version

| Asset | Status |
|---|---|
| `b9692-mix-2d6bd50-linux-x64-rocm-gfx110X.tar.gz` | The version on which the fix was developed. Bundled libhsa 1.21.x. |
| Future builds with bundled libhsa 1.22+ | Fix will continue to work as long as the system libhsa is the one being symlinked. The path unit re-applies the symlink on every change to `build/bin/`. |
| Future builds with bundled libhsa 1.18.x (matching system) | Fix is a no-op (the file is already a regular file, not a symlink, but it is the same version as the system). Re-running install does no harm. |
| Pre-builts for non-ROCM targets | Fix is irrelevant; the path unit will not fire. |

## Unsloth Studio version

The fix is independent of Unsloth Studio's version. We touch only
the bundled `llama.cpp` directory and one line in `studio.conf`. If
Unsloth renames or relocates either, edit
`scripts/fix-unsloth-libhsa.sh` to update the paths.

## Models

The fix is independent of the model. The crash is in HSA/ROCm
initialization, which happens before any model is loaded. The
verification recipe in [`docs/VERIFICATION.md`](VERIFICATION.md)
uses `unsloth/gemma-4-12b-it-qat-GGUF` as a worked example
because it was the model the original reporter was using. Any
other GGUF model that fits in the available VRAM will work
identically after the fix.

## `ROCR_VISIBLE_DEVICES`

Unsloth Studio's bundled launch sets `ROCR_VISIBLE_DEVICES=0` in
`~/.local/share/unsloth/studio.conf` to hide the Raphael iGPU
(`gfx1036`) from the ROCm runtime. The fix re-adds this line if
the Unsloth installer strips it. If you do not have an iGPU, or
if you do not want to hide it, remove the `Fix 2` block in
`scripts/fix-unsloth-libhsa.sh` before running `install.sh`.
