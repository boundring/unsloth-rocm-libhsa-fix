# Problem: post-mortem of the `libhsa-runtime64.so.1` SIGSEGV

This document is the technical record of the failure we are working around.
It includes the reproduction, the diagnosis, the timing, and the
constraints that shaped the fix.

## Symptoms

- Unsloth Studio shows a 500 error on `POST /api/inference/load` with the
  message:

  > Failed to load model: llama-server failed to start. Check that the GGUF
  > file is valid and you have enough memory.

- The user-visible error is misleading. The GGUF file is valid and there
  is plenty of memory. `llama-server` is *crashing* on startup, not
  failing to start cleanly.

- `coredumpctl list --since today` shows many `llama-server` entries with
  `SIGSEGV`, all within 500 ms of process start.

- `coredumpctl info <PID>` shows the same stack trace every time:

  ```
  #0  0x0000000100000001 in ?? ()
  #1  rocr::AMD::GpuAgent::InitDma()   in libhsa-runtime64.so.1
  #2  rocr::AMD::GpuAgent::PostToolsInit()   in libhsa-runtime64.so.1
  #3  rocr::core::Runtime::Load()   in libhsa-runtime64.so.1
  #4  rocr::core::Runtime::Acquire()   in libhsa-runtime64.so.1
  #5  rocr::HSA::hsa_init()   in libhsa-runtime64.so.1
  #6  ?? () in libamdhip64.so.7
  ...
  #13 hipGetDeviceCount () in libamdhip64.so.7
  #14 ggml_cuda_init() in libggml-hip.so.0
  #15 ggml_backend_cuda_reg () in libggml-hip.so.0
  #16 ggml_backend_registry::ggml_backend_registry() in libggml.so.0
  #17 ggml_backend_reg_count () in libggml.so.0
  #18 llama_supports_rpc () in libllama.so.0
  #19 common_params_parser_init() in libllama-common.so.0
  #20 common_params_parse() in libllama-common.so.0
  #21 llama_server() in libllama-server-impl.so
  ```

- The crash happens *before* any model is loaded. It is in HSA/ROCm
  initialization, called by HIP's `hipGetDeviceCount`, which is called
  transitively by `ggml_backend_cuda_reg` during argument parsing.

## Trigger

The crash is triggered by accepting an Unsloth Studio prompt to update
the bundled `llama.cpp` prebuilt. The prebuilt installer:

1. Downloads `app-b9692-mix-2d6bd50-linux-x64-rocm-gfx110X.tar.gz` (or
   later).
2. Extracts it on top of the existing `~/.unsloth/llama.cpp/build/bin/`.
3. The extraction **replaces** the symlink to the system libhsa with a
   regular file: the bundled 1.21.x.
4. On the next `llama-server` launch, the bundled 1.21.x is loaded and
   segfaults.

## Why it crashes

We don't have a root-cause analysis from AMD, but the empirical evidence
is:

- The bundled library version is `1.21.0` (inferred from the file
  `libhsa-runtime64.so.1.21.0` in the prebuilt).
- The system library version is `1.18.0` (from `pacman` `hsa-rocr`).
- On `gfx110X` (RDNA 3: RX 7800 XT, RX 7900 GRE, RX 7900 XT, RX 7900 XTX),
  the bundled 1.21.x segfaults in `InitDma()`.
- On the same hardware, the system 1.18.0 initializes cleanly and
  `llama-server` loads models.
- The same bundled 1.21.x may work on `gfx103X` (RX 6000 series,
  RDNA 2) and on `gfx120X` (RX 9000 series, RDNA 4) — we have not
  tested, but the failure mode is specific to the gfx110X + 1.21.x
  combination.

## Why the previous fix was insufficient

An earlier AI agent authored a fix that:

1. Parked the bundled library to `hsa-bundled.bak/`.
2. Replaced it with a symlink to `/opt/rocm/lib/libhsa-runtime64.so.1`.
3. Re-added `ROCR_VISIBLE_DEVICES=0` to `~/.local/share/unsloth/studio.conf`.
4. Installed a systemd user unit that watched for changes to the
   library file (`PathModified=`) and re-ran the fix.

The first three steps worked. The fourth did not. The path unit's
`PathModified` was on the *file* at the bundled path. The Unsloth
installer replaced this file by unlinking it and creating a new regular
file at the same path. The inotify watch was bound to the inode of the
old (symlink) file. When the installer unlinked it, the watch was
detached. The new file at the same path has a different inode; the
watch was not re-attached to it. The fix script never ran on subsequent
updates.

This is documented in `~/.unsloth/libhsa-fix.log`, which records five
re-applications between June 12 and June 15, 2026, and none on or after
June 18, when the prebuilt was reinstalled.

## What this package changes

- `PathChanged=%h/.unsloth/llama.cpp/build/bin` — watches the *parent
  directory*. The directory's inode is stable, so the watch is not
  detached by unlink-then-recreate.
- `fix-unsloth-libhsa-backup.timer` — a daily timer that re-runs the
  fix as belt-and-suspenders against any future inotify blind spots.
- Optional `UNSLOTH_FIX_VERIFY=1` environment variable in the fix
  script, which runs `llama-server --version` as a smoke test after
  the symlink is in place.

## What this package does *not* change

- The bundled library itself is moved to `hsa-bundled.bak/`, not
  deleted. The original 1.21.x is preserved for upstream debugging.
- The system ROCm package is not modified. We depend on `hsa-rocr`
  from the distro.
- The Unsloth Studio installation is not modified. We touch only the
  `~/.unsloth/llama.cpp/build/bin/` directory and the studio.conf
  ROCR export.
