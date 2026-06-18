# Manual recovery (no install)

If you can't or don't want to run the systemd units, you can apply the
fix by hand in a single command:

```sh
mkdir -p ~/.unsloth/llama.cpp/build/bin/hsa-bundled.bak && \
  mv -f ~/.unsloth/llama.cpp/build/bin/libhsa-runtime64.so.1* \
        ~/.unsloth/llama.cpp/build/bin/hsa-bundled.bak/ 2>/dev/null; \
  mv -f ~/.unsloth/llama.cpp/build/bin/libhsa-runtime64.so \
        ~/.unsloth/llama.cpp/build/bin/hsa-bundled.bak/ 2>/dev/null; \
  ln -sf /opt/rocm/lib/libhsa-runtime64.so.1 \
         ~/.unsloth/llama.cpp/build/bin/libhsa-runtime64.so.1 && \
  ln -sf libhsa-runtime64.so.1 \
         ~/.unsloth/llama.cpp/build/bin/libhsa-runtime64.so && \
  echo "Re-applied libhsa symlink to system 1.18.x"
```

Verify:

```sh
ls -la ~/.unsloth/llama.cpp/build/bin/libhsa-runtime64*
readlink -f ~/.unsloth/llama.cpp/build/bin/libhsa-runtime64.so.1
```

Expected last line: `/opt/rocm/lib/libhsa-runtime64.so.1.18.0`

The next time the Unsloth installer re-extracts the bundled
prebuilt, the symlink will be replaced by a regular file and
llama-server will start segfaulting again. To keep the fix
permanent, install the systemd units as described in the README.
