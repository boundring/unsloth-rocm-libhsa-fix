# Documentation

The same problem, explained four times, by four writers.

This document exists for two reasons. The first is technical: there is
a specific failure mode in a specific piece of software, and the fix
needs to be explained in enough detail that a stranger can apply it
without phoning the maintainer. The second is harder to articulate.
The first version of this fix, written by a previous AI agent, worked
but was not packaged for sharing. When the bundled prebuilt clobbered
the symlink again, the fix had to be rediscovered. The maintainer
asked that this time, the explanation travel with the code.

The three writers below were chosen because they answer the question
"what just happened?" in three different ways. The first answers
without ornament. The second answers with discipline. The third
answers with wit. They are not contradictory. They are three sides
of the same problem, and the reader who reads all three will know
it better than the reader who reads one.

The technical details (file paths, command lines, log locations) are
the same in every section. The voice changes.

---

## Part I: The Facts (Elmore Leonard)

The bundled library segfaults. The system library works. Use the
system library.

The prebuilt ships `libhsa-runtime64.so.1.21.0`. On a Radeon RX 7900
XT running system ROCm 6.x, the 1.21.0 version calls `InitDma` in
`GpuAgent`. The call faults. The program dies.

The fix moves the bundled file to a folder. The folder is called
`hsa-bundled.bak`. The fix creates a symlink. The symlink points to
`/opt/rocm/lib/libhsa-runtime64.so.1`. The system library is at
that path. The system library is 1.18.0. The system library works.

Run `llama-server`. It works.

Watch the directory. The prebuilt re-extracts. The watcher fires.
The fix runs. The symlink returns. The model loads.

That's the fix.

A small daemon called `fix-unsloth-libhsa.path` watches the
directory. When anything in the directory changes, the daemon wakes
up. The daemon runs a script. The script is at
`~/.local/bin/fix-unsloth-libhsa.sh`. The script is idempotent. The
script runs in under one hundred milliseconds.

A second daemon called `fix-unsloth-libhsa-backup.timer` runs the
same script once a day. The second daemon is a backup. The first
daemon sometimes sleeps through the kind of file replacement that
unlinks a file and creates a new file at the same path. The second
daemon does not have that problem. The second daemon reads the
calendar.

The install script does five things. It copies the fix script to
`~/.local/bin/`. It copies three systemd units to
`~/.config/systemd/user/`. It reloads the systemd user manager. It
enables and starts the path unit and the timer. It runs the fix
script once.

The uninstall script does four things. It stops the units. It
removes the units. It removes the fix script. It asks whether to
restore the parked library from the backup folder.

The README is the place to start. The DOCUMENTATION you are reading
is the place to keep reading.

---

## Part II: The Reasoning (George Orwell)

When you load a model with `llama-server`, the program links against
a number of shared libraries. One of these libraries is the HSA
runtime. The HSA runtime is the piece of code that talks to your
AMD graphics card. It is small, it is necessary, and it is
unforgiving.

The Unsloth application ships a prebuilt version of `llama-server`.
A prebuilt is a compressed archive containing binaries that someone
else compiled. You download the archive, you unpack it, and you run
the program inside. The maker of the prebuilt chose a specific
version of the HSA runtime to bundle with their program. The version
they chose does not work on RDNA 3 graphics cards, which is the
family that includes the Radeon RX 7900 XT. The bundled runtime
crashes during initialization. The program cannot start.

The system, by contrast, has its own HSA runtime. It was installed
by the operating system. It is older. It is less fashionable. It
works. On RDNA 3, the system runtime initializes the GPU correctly.
`llama-server` will load a model with it.

The fix is to replace the bundled runtime with the system one. We
do not delete the bundled runtime. We move it to a folder called
`hsa-bundled.bak`. We create a small file at the path where the
bundled runtime used to be. This small file is a symlink. The
symlink points at the system runtime. The next time `llama-server`
launches, the dynamic linker follows the symlink and loads the
system runtime. The program works.

The reason this is a fix and not a workaround is that the
replacement survives across updates. Unsloth has a button in its
application that says "update the bundled prebuilt". When the user
clicks that button, the prebuilt is re-downloaded and re-extracted.
The new prebuilt contains a new bundled runtime. The new bundled
runtime is dropped at the same path. The symlink we created is
overwritten.

This is the problem the first version of the fix did not solve. The
first version installed a `systemd` user unit that watched the path
to the bundled runtime. When the path changed, the unit re-applied
the fix. But the watch was on the file. When the installer
replaced the file, the watch was detached. The watch did not fire.

The second version of the fix watches the directory. The directory
is stable. The directory's inode does not change when files inside
it are replaced. A watch on the directory fires on any change to
any file inside. The fix runs. The symlink is restored.

The second version also adds a daily timer. The timer is a backup.
The watcher's blind spot is small, but a blind spot is a blind
spot. A daily run of the fix catches anything the watcher missed.

We could have made the fix more clever. We could have wrapped the
launcher. We could have intercepted the update. We could have
disabled the bundled runtime at the source. We chose the simple
path. The fix does one thing. It does the thing well. The
documentation explains the thing clearly. The reader can apply it
without asking us questions, and if a question arises, the
documentation has anticipated it.

---

## Part III: The Experience (Terry Pratchett)

The system was segfaulting, which is a technical term meaning that
the computer was politely and irrevocably indicating that the
universe had made a small but important mistake.¹

¹ Specifically, the mistake was this: the HSA runtime — a small,
well-meaning piece of code whose job is to talk to your graphics
card² — was being asked to do something it had decided, after
careful internal consideration, not to do. The thing it had decided
not to do was to initialize the DMA³ on a particular GPU.⁴

² The graphics card in question was an AMD Radeon RX 7900 XT: a
twenty-gigabyte slab of silicon that exists primarily to render
explosions in video games and, secondarily, to make sense of large
language models for people who have heard of Ethereum.

³ DMA stands for Direct Memory Access, which is the polite way of
saying "the GPU gets to read your computer's memory without asking
first." This is fine when it works. When it doesn't, the computer
gets a SIGSEGV. The computer then writes a core dump. Nobody reads
the core dump. The cycle continues.

⁴ The GPU, for its part, considered this entirely reasonable. The
library, also, considered this entirely reasonable. The kernel,
however, considered this a violation of the social contract, and
terminated the offending process with extreme prejudice.⁵

⁵ The kernel is, in its way, the most bureaucratic of the
operating system's citizens. It does not *want* to terminate
processes. It has, on its books, every imaginable way of asking a
process to please reconsider its behavior. When the process does
not reconsider, the kernel does what any bureaucrat would do: it
writes a form, files the form, and goes home for the day.

The fix is, of course, simple.⁶

⁶ In the sense that the user-visible part of the fix is one shell
script. The non-user-visible part of the fix is several meetings
the computer would have liked to have had with management. These
meetings did not occur.

The script moves the broken library to a folder called
`hsa-bundled.bak` — the closest thing a computer has to a quiet
room for misbehaving code.⁷ It then creates a small file in the
same place where the broken library used to live. This small file,
called a symlink, is a kind of polite note that says "if anyone
asks for the broken library, please direct them to the working one
over at `/opt/rocm`."⁸

⁷ Some have called this folder the Library of Unfit Libraries, or
the Annex of Discontinued Code, or, by a small and cynical
minority, the Bit Bucket. The author prefers the original
terminology, which is at least honest about the fact that the
folder exists.

⁸ The system library, `/opt/rocm/lib/libhsa-runtime64.so.1`, has
been in this position for some time. It has seen things. It has,
on multiple occasions, been called upon to mediate disputes between
kernel modules and PCIe devices. It has never once segfaulted. It
considers this a point of professional pride.⁹

⁹ The system library is also, in the manner of all civil servants,
somewhat out of fashion. It is version 1.18. The bundled library
was 1.21. Newer is not, in this case, better. The system library
does not dwell on this. It has work to do.

A small daemon¹⁰ watches the directory. The daemon is called
`systemd-path`. It is, like all daemons, mostly patient and
entirely unsubtle. When the directory changes, the daemon wakes
up. It runs a script. The script asks the library to come back.
The library does not want to come back, but it has been told to,
and so it does. The model loads. The user types a question. The
model produces an answer. The user is happy. The library is
unappreciated. The daemons continue to watch.¹¹

¹⁰ The daemon in question is a systemd user unit called
`fix-unsloth-libhsa.path`. It is the most interesting thing the
user has on their machine. They have been told this. They do not
believe it.

¹¹ The system was, in this way, made whole.¹²

¹² This is not how it usually goes. Usually, the system is made
less whole by the actions of well-meaning software, and the
user is left holding the pieces. In this case, the pieces are
known, the replacement is known, and the joining is automated. The
computer, in its own way, is pleased.

A second daemon, called `fix-unsloth-libhsa-backup.timer`,
performs the same function once a day.¹³ It is, in the manner of
all backup systems, paranoid. It assumes that the first daemon
missed something. It assumes correctly, on occasion. The user
will never notice, because the second daemon's work is
invisible when it succeeds. The user will notice if the second
daemon is removed, because the first daemon will, on the
inevitable future update, sleep through the file replacement,
and the system will return to its previous state of polite and
irrevocable incorrectness.

¹³ Daemons, like cats, are most useful when they are not
present. Daemons, unlike cats, do not also require you to clean
a litter box. The comparison ends there.

There is a moral to this story, although it is the kind of moral
that only a computer scientist would find satisfying. The moral
is this: when a piece of software refuses to do its job, the
correct response is not to argue with it. The correct response is
to find a piece of software that will do the job, and to point
the first piece of software at the second. The argument has
already been had, in a room you do not have access to, between
parties you do not know, and the verdict is in. The verdict is
that the new library is broken on your hardware. The verdict
will not be revisited. Move on.
