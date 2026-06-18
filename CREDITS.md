# CREDITS

This package is a workaround for a vendor-side bug. It is intentionally tiny.
Almost all of the real work was done by the people who built the software it
defends against.

## Human authorship

- **bricker** — maintainer, original fix author, package preparation, and
  ongoing maintenance.

## AI coding agents

The fix was developed with substantial assistance from AI coding agents, both
for the original detection and recovery (June 2026) and for the packaging as an
open-source repository (also June 2026). Specifically:

- An earlier AI coding agent authored the first revision of
  `fix-unsloth-libhsa.sh` (June 12-15, 2026), as recorded in
  `~/.unsloth/libhsa-fix.log`.
- The current package structure, the hardened `PathChanged`-on-directory path
  unit, the daily backup timer, and the four-author documentation set were
  produced with the help of an AI coding agent (Sonnet 4.5 via OpenRouter).

Both agents operated under the direction of, and with verification by, the
human maintainer. Neither agent claimed authorship of the underlying problem
analysis; both were tools. The maintainer is responsible for the choices made
and the code shipped.

## Upstream open source projects

This package does not redistribute any third-party code. It calls out to, and
modifies the runtime behavior of, software produced by the following projects,
each of which is governed by its own license. We are grateful to their
authors and contributors.

| Project | Role | License |
|---|---|---|
| [ggml-org/llama.cpp](https://github.com/ggml-org/llama.cpp) | The inference engine whose bundled prebuilt causes the failure this package works around | MIT |
| [unslothai/unsloth](https://github.com/unslothai/unsloth) | Unsloth Studio, the application that ships the bundled prebuilt | Apache 2.0 (verify with upstream) |
| [ROCm / HSA runtime](https://github.com/RadeonOpenCompute/ROCm) | The system graphics and compute stack we route back to | MIT (per-component, see upstream) |
| [systemd](https://github.com/systemd/systemd) | The init system that hosts our path and timer units | LGPL 2.1+ |
| [Hugging Face](https://huggingface.co/) | Hosts the model files (e.g. `unsloth/gemma-4-12b-it-qat-GGUF`) | Apache 2.0 (platform) |
| [CachyOS](https://cachyos.org/) | The Linux distribution on which the original failure was observed and this fix was developed | Various (per-component) |
| GNU coreutils (`sh`, `mv`, `ln`, `ls`, `find`, `readlink`, `stat`, `grep`) | The small UNIX tools our shell script composes | GPLv3+ |
| [Ollama](https://github.com/ollama/ollama) | Runs alongside Unsloth on the same host; investigated and found not to be the cause of the original failure | MIT |

## What this package does not do

- It does not include any code from `llama.cpp`, `unsloth`, or AMD's ROCm
  stack. We patch at the filesystem layer; we do not fork.
- It does not phone home, log telemetry, or contact any network service.
- It does not modify any system package or file outside of
  `~/.unsloth/`, `~/.local/bin/`, `~/.local/share/unsloth/`, and
  `~/.config/systemd/user/`.

## License of the present package

This package itself is released under the **MIT License**. See `LICENSE`.
