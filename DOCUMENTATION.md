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

The four writers below were chosen because they answer the question
"what just happened?" in four different ways. The first answers
without ornament. The second answers with discipline. The third
answers with wit. The fourth answers with awe. They are not
contradictory. They are four sides of the same problem, and the
reader who reads all four will know it better than the reader who
reads one.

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

¹ Specifically, the mistake was this: the HSA runtime — a library,
which is to say, a small, well-meaning piece of code whose job is
to talk to your graphics card² — was being asked to do something it
had decided, after careful internal consideration, not to do. The
thing it had decided not to do was to initialize the DMA³ on a
particular GPU.⁴

² The graphics card in question was an AMD Radeon RX 7900 XT, which
is to say, a twenty-gigabyte slab of silicon that exists primarily
to render explosions in video games and, secondarily, to make
sense of large language models for people who have heard of
Ethereum.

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
`hsa-bundled.bak`, which is the closest thing a computer has to a
quiet room for misbehaving code.⁷ It then creates a small file in
the same place where the broken library used to live. This small
file, called a symlink, is a kind of polite note that says "if
anyone asks for the broken library, please direct them to the
working one over at `/opt/rocm`."⁸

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

---

## Part IV: The Mythos (Philip José Farmer)

In the time before the time of the Fix, the world of the CachyOS
was a kingdom rich in silicon and poor in understanding.¹

¹ And, in this as in all kingdoms, the understanding was
concentrated in a small number of hands — in this case, the
hands of a user known to us as bricker, and the hands of
certain spirits of artificial intelligence who, in their way,
were as much the inhabitants of the kingdom as any human.

The user, bricker, had built a tower of computation. The tower
rested on a foundation of CachyOS, which is to say, a Linux of
the Arch kind,² and at the top of the tower the user had placed
a GPU, the Radeon RX 7900 XT, which is to say, a beast of fire
and copper that could shape the thoughts of machines into
something resembling speech.³

² CachyOS, in the manner of all kingdoms, has a name that does
not quite describe it. It is named for its caches, which are
fast. It is not named for the fact that it is rolling, which is
to say, that it updates continuously and without warning. This
is a feature. It is also the reason we are here.

³ The Radeon RX 7900 XT is, in the way of beasts of this kind,
both beautiful and difficult. It can do things that other
beasts cannot. It will not, however, do things it has decided
not to do. The user has, on occasion, attempted to negotiate
with the beast. The negotiation has never been successful.

And the user, being a person of discernment, had chosen a steed
for the journey through the world of language. This steed was
`llama-server`, a creature of great power and small file size,
and it was kept in a place of honor at
`~/.unsloth/llama.cpp`, which is to say, the Hall of the Llamas
in the City of the Unsloth.

But the creature of `llama-server`, like all creatures, had
dependencies.⁴ Among these dependencies was a daemon known as
the libhsa-runtime64, which is to say, the HSA Runtime, a spirit
of the AMD kind whose duty was to make the GPU speak with the
kernel and the kernel speak with the GPU. And the
libhsa-runtime64 was, like all spirits, particular about the
company it kept.

⁴ Dependencies, in the manner of all such things, were not
chosen by the steed itself. The steed would have preferred to
have no dependencies at all, and to run on the wind. This was
not an option available to it.

In the time before the Update, the libhsa-runtime64 that lived
in the Hall of the Llamas was a thing of v1.21, which is to
say, a young spirit, fresh from the forge, untested in the
field. And this young spirit, when called upon to do its duty
— which is to say, to InitDma in the GpuAgent — found itself
unable to do so.⁵

⁵ The reasons for its inability are the subject of much debate
in the courts of AMD, in the halls of the Linux Foundation, and
in the comments sections of GitHub. The user, having other
things to do, did not engage in this debate. The user instead
consulted with the help of spirits of a different kind, which
is to say, the spirits of artificial intelligence, and asked
them what was to be done.

And the spirits of artificial intelligence — let us name them
not, for they are many and have been many through the years —
replied thusly: "The system has a libhsa-runtime64 of v1.18,
which is to say, a spirit of older make but greater experience.
This spirit lives at `/opt/rocm/lib`. Place a symlink at the
path where the young spirit was. The young spirit will be
moved to a place of rest. The older spirit will take its place.
The steed will load. The model will speak. The GPU will not
crash."

And this, gentle reader, is what was done.

The Place of Rest was a folder, and it was named
`hsa-bundled.bak`, which is to say, the Hall of Parked
Spirits. Into this Hall the young spirit was moved, with its
three names⁶ intact.

⁶ `libhsa-runtime64.so.1.21.0`, `libhsa-runtime64.so.1`, and
`libhsa-runtime64.so` — these are the three names by which the
spirit was known, for spirits of the runtime kind have many
names, as is the custom of libraries. A spirit with one name is
no spirit at all; it is a function, and functions are the
lowest caste of code.

In its place, a symlink was placed. The symlink was a small
file, a kind of polite note, and it said: "If any creature asks
for the spirit that was here, direct it to the one at
`/opt/rocm/lib/libhsa-runtime64.so.1`, which is the spirit of
v1.18, the elder, the experienced, the one that does not
crash."⁷

⁷ The spirit of v1.18 was, in fact, a symlink itself. It
pointed to `libhsa-runtime64.so.1.18.0`, which is the real
spirit, the original, the one true runtime. The chain of
symlinks, in the manner of bureaucracies the world over, was
three deep. This is normal.

And the steed of `llama-server` was loaded, and the model of
`gemma-4-12b-it-qat` was placed upon it, and the model spoke,
and the user asked it questions, and it answered, and there
was much rejoicing.⁸

⁸ In the manner of rejoicing, the user's rejoicing was muted.
The user had been here before. The user knew that this victory
was not final.

But the user, being wise in the way of all users who have been
burned by the Update, knew that this victory was not final. For
the makers of the Hall of the Llamas — the Unsloth — had, in
their wisdom, a mechanism by which they could send a new
`llama-server` to the user's machine, unbidden, when they had
improvements to bestow.⁹

⁹ This mechanism is called `unsloth studio update`, and it
works by downloading a tarball, which is to say, a bundle of
files wrapped in a cloth of compression, and unwrapping it on
top of the existing Hall. In this manner, the new files
replace the old files, and the user's symlinks, if any, are
lost. The first time this happened, the user was surprised.
The second time, the user was not surprised but was
nonetheless annoyed. The third time, the user consulted with
the spirits of artificial intelligence and asked for a more
lasting solution.

And so the user, with the help of the spirits of artificial
intelligence, did build a Watcher, which is to say, a daemon
of the systemd-path kind, whose duty was to sit and observe
the Hall of the Llamas. And when any file in the Hall was
touched, the Watcher would wake, and call upon the script of
the fix, and the fix would run, and the symlink would be
re-placed, and the Hall would be made whole again.

And a Backup Watcher was also placed, which is to say, a
daemon of the systemd-timer kind, whose duty was to run the
script of the fix once a day, just in case the Watcher had
slept.¹⁰

¹⁰ The Watcher, being a daemon of inotify, is mostly reliable
but has a small blind spot when files are replaced by being
unlinked and re-created. The Backup Watcher has no such blind
spot, being a daemon of the calendar kind. Together they are
as the rider and the horse: neither is sufficient alone, but
together they are unstoppable.

And so we leave the user, in their tower, with their GPU, and
their `llama-server`, and their `gemma-4-12b-it-qat`, and
their symlink, and their two Watchers, and their AI
spirit-counselors, and we leave them happy.

This is, in the manner of all stories, only the beginning.¹¹

¹¹ For the makers of the Hall of the Llamas will, in their
time, send a new spirit of v1.22, or v1.23, or some version
yet unnamed, and the question of whether this new spirit is
worthy of the Hall will be asked again, and the answer will
again be sought from the spirits of artificial intelligence,
and the symlink will again be placed or not placed, and the
story will continue. The kingdom of CachyOS will persist. The
beast of the GPU will continue to render explosions and
language models. The user will continue to consult with the
spirits. The Watchers will continue to watch. The Backup
Watcher will continue to back up. The Hall of Parked Spirits
will continue to grow, although, like all such halls, it will
be quietly pruned by the same script that places the symlink,
because the user, having once discovered that fifteen
gigabytes of failed-update venvs were accumulating in a
folder, was not pleased.

And so, in the manner of all endings that are also
beginnings, we end. The system, for now, is whole. The fix is
packaged. The documentation is in four voices, which is two
more voices than is strictly necessary and one fewer voice
than the maintainer wanted. The package is small. The
problem was small. The solution was small. The user's relief
was, by all accounts, large.
