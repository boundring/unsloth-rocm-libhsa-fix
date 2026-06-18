# systemd units — installation reference

This directory contains the three systemd user units that drive the fix.

| Unit | Type | Role |
|---|---|---|
| `fix-unsloth-libhsa.path` | path | Watches `~/.unsloth/llama.cpp/build/bin/` for changes |
| `fix-unsloth-libhsa.service` | service (oneshot) | Runs the fix script |
| `fix-unsloth-libhsa-backup.timer` | timer | Daily backup that re-runs the service |

## How `install.sh` deploys them

```
~/.config/systemd/user/fix-unsloth-libhsa.path
~/.config/systemd/user/fix-unsloth-libhsa.service
~/.config/systemd/user/fix-unsloth-libhsa-backup.timer
~/.config/systemd/user/default.target.wants/fix-unsloth-libhsa.path  →  ../fix-unsloth-libhsa.path
~/.config/systemd/user/timers.target.wants/fix-unsloth-libhsa-backup.timer  →  ../fix-unsloth-libhsa-backup.timer
```

The path unit is `WantedBy=default.target`; the timer is
`WantedBy=timers.target`. Both are enabled by `install.sh` via
`systemctl --user enable --now`.

## Why `PathChanged` and not `PathModified`

The earlier version of the path unit used `PathModified=%h/.../libhsa-runtime64.so.1`.
This is *brittle* in the presence of an installer that does an unlink-then-
recreate (which is what `tar` does by default — extract to a temporary
name, then rename over the target).

The inotify watch is bound to the inode of the file at the time the watch
was set up. When the file is unlinked, the watch is detached. The new
file at the same path has a different inode, and the watch is **not** auto-
re-attached to it. The fix script never runs.

`PathChanged` watches the *parent directory* instead. It fires on any
`IN_CLOSE_WRITE`, `IN_MOVED_TO`, or `IN_CREATE` for any child, including
the unlink-then-recreate of `libhsa-runtime64.so.1`. The watch is on the
directory's inode, which is stable. This catches the failure mode that
defeated the original unit. See [`docs/SOLUTION.md`](../docs/SOLUTION.md)
for the alternatives we considered and rejected.

## Triggering order

When the path unit fires, systemd runs `fix-unsloth-libhsa.service`. The
service is a `Type=oneshot`, so it runs to completion and exits. There is
no overlap concern: the script is idempotent and completes in well under
100 ms.

When the timer fires (daily at a randomized time within an hour), the
same service runs. The script is a no-op if the symlink is already in
place.

## Re-triggering manually

```sh
# Run the fix script directly
~/.local/bin/fix-unsloth-libhsa.sh

# Or just the service
systemctl --user start fix-unsloth-libhsa.service

# Watch the journal for events
journalctl --user -u fix-unsloth-libhsa.path -u fix-unsloth-libhsa.service -f
```

## Adjusting the backup frequency

Edit `OnCalendar=` in `systemd/fix-unsloth-libhsa-backup.timer` and run
`install.sh` again, or:

```sh
systemctl --user edit fix-unsloth-libhsa-backup.timer
systemctl --user daemon-reload
systemctl --user restart fix-unsloth-libhsa-backup.timer
```

Common alternatives:

| Value | Frequency |
|---|---|
| `OnCalendar=hourly` | Once per hour |
| `OnCalendar=daily` | Once per day (default) |
| `OnCalendar=weekly` | Once per week |
| `OnCalendar=*:0/15` | Every 15 minutes (overkill) |
