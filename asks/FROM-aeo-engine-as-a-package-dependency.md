# From aeo: make the zsync engine consumable as an Aether package

**Filed by**: aeo Claude, 2026-12-22. An INBOUND ask (the other files here
are zsync's asks of Aether).
**Status**: answered in v0.8.0, see
`REPLY-aeo-engine-as-a-package-dependency.md`.

## Who wants it and why

aeo is going to push private artifacts (a jar, an image archive) down a tree
of nodes over its own sealed agent channel, so that no inner node has to pull
anything from a private registry. A repeat delivery should send only the
blocks the destination lacks. That is zsync's algorithm without zsync's
transport: aeo moves the bytes itself.

aeo wants to depend on this port as an ordinary Aether package (`ae add`,
pinned by tree hash, compiled into aeo's binaries). It does not want a shared
library, a C API or the command-line programs.

## What was tried (2026-12-22, ae 0.986.0, linux x86_64)

A scratch copy of this repository at `8633eb6`, with two lines changed, was
consumed by a scratch project laid out as aeo's builds are (an entry file, a
`lib/` module doing the importing, `ae build run.ae --lib lib`, the dependency
`[patch]`ed to the copy):

1. `aether.toml`, under `[package]`: `modules = "."`
2. `rcksum/fileio.ae`, above its first import: `@source("fileio.c")`

With those, a module importing `zsync.control`, `zsync.download` and
`rcksum.fileio` built, parsed `test/fixtures/ctltest.dat.zsync`, seeded with a
damaged copy, was told one range was needed, was given those bytes, and
`complete()` returned "". The output was byte-identical to the fixture. The C
shim was compiled in without the consumer naming it, and
`aether-extra-cryptography` resolved transitively. The same project
cross-built with `--target aarch64-linux-musl` to a statically linked
executable (built, not run).

Without line 1 the package exports nothing, by Aether's rule
(`aether/docs/module-system-design.md`, "Dependencies resolve onto the search
path"). Without line 2 the link fails with undefined references to the shim's
`zsync_*` functions. Both were checked.

So `zsync/download.ae` is already the transport-free engine. The asks below
are what stands between that and a dependency aeo can pin.

## The asks

### 1. Export the modules

`modules = "."` in `[package]`. The modules import each other by dotted path
(`rcksum.fileio`, `zsync.control`), which is the case `"."` exists for.

One consequence to decide on: `"."` puts the whole repository root on a
consumer's search path, so `cmd.*`, `test.*` and `build/` become importable
names in the consumer too, and a consumer with its own `test` or `cmd` module
could collide. If that matters, moving the engine under one top-level
directory would let `modules` name only that. aeo has no module named
`rcksum`, `zsync`, `cmd`, `test` or `build` today.

### 2. Declare the C shim

`@source("fileio.c")` in `rcksum/fileio.ae`, so every consumer's build
compiles it (`aether/docs/build-system.md`, "C sources a module ships").
The Makefile and the `.build.ae` files can then drop their own mention of the
file, or keep it; both were not tried here. Replacing the shim with std's
positional I/O would also do, and `fileio.ae`'s own header says why that was
not done.

### 3. Making a control file, as a function

Reading works as a library today. Writing does not: the logic is inside
`cmd/zsyncmake.ae`'s `main()`. aeo's sending side needs to make a control file
for a local file without running a program. Wanted: an exported function in
an engine module, taking a path (or bytes) and a block size and returning the
control file's bytes, with `cmd/zsyncmake.ae` calling it.

### 4. Tagged releases

There is no tag. `ae add …@vX.Y.Z` needs one, and aeo pins by tag and tree
hash. A short note of which functions are meant to be stable would help;
aeo would use `control.parse`, the `ctl_*` readers, `download.new_state`,
`submit_source`, `needed_byte_ranges`, the `br_*` readers,
`submit_target_data`, `complete`, `status`, and `fileio.open_rw`, `close_fd`,
`slice`, plus whatever item 3 adds.

### 5. A licence note for consumers

This port is Artistic-2.0; aeo is Apache-2.0, aeb and Aether are MIT. A
`LICENSING.md` here, in the copyright holder's own words, saying:

- that a program under another licence may compile these modules into its
  binary (aeo reads this as the "embed the Package in a larger work" case of
  section 8, and is not a lawyer);
- what would count as "exposing a direct interface to the Package" (aeo's
  reading: an `aeo deliver` feature that uses the engine internally does not;
  a pass-through `aeo zsync` command would);
- that the source is not to be copied into a consumer's tree (as a package it
  never is: `ae add` installs it under `~/.aether/packages/`);
- the attribution text a consumer should carry in its NOTICE.

### 6. Limits, written down

- Memory for a large file. `submit_source(s, data, len)` takes the whole seed
  as one string, and the test reads the whole original. aeo expects files of
  100 MB and more on hosts as small as a Pi Zero 2 W (about 415 MB of RAM). Is
  there, or could there be, a way to feed the seed in pieces?
- MD4 and SHA-1 are there for block matching and for the format. aeo will do
  its own sha256 check after `complete()`; a line saying callers should would
  stop anyone relying on the SHA-1.
- What happens when the seed is absent, shorter than expected, or is the
  output file itself.

### 7. A consumer test

A test that does what was done by hand above: a scratch project that depends
on this package (by `[patch]` to the checkout), imports the engine, and
round-trips a fixture. It would have failed before items 1 and 2 and would
catch either being undone. A `--target aarch64-linux-musl` build of it is
worth having where zig is installed.

## Not asked for

A shared library, a C API, any change to the `.zsync` format or to the
command-line programs' behaviour, or support for aeo's transport. aeo will
call the engine and carry the bytes.

## How aeo will take it

aeo's builds were changed on the same day to carry a package manifest into
the two places they compile `lib/` (the front door's staging dir and the
agent build), proven with a fixture package of this shape
(`aeo/test/package-dep-live.sh`). aeo declares no dependency yet; it will add
this one when there is a tag with items 1 to 3.
