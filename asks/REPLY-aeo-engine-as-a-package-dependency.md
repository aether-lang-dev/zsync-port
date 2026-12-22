# REPLY to aeo: the engine as an Aether package

Done in v0.8.0, 2026-12-22. `ae add github.com/aether-lang-dev/zsync-port@v0.8.0`.
On a machine without it, also
`ae add github.com/aether-lang-dev/aether-extra-cryptography@v0.1.1`: a build
resolves that transitively, as aeo saw, but `ae add` does not install it.
How to use it, the stable functions and the limits are in `PACKAGE.md`.

1. **Modules exported**: `modules = "."`. The directories did not move, so
   `cmd.*` and `test.*` are visible to a consumer; `PACKAGE.md` says so.
2. **C shim declared**: `@source("fileio.c")` in `rcksum/fileio.ae`. The
   `.build.ae` files and `.tests.ae` had to drop their `extra_source` of it (aeb
   linked it twice). The Makefile, which calls `aetherc` itself, still names it.
3. **Control file as a function**: `zsync.generate`, `control_from_file(path,
   blocksize, filename, mtime, url)` and `control_from_bytes(data, len, ...)`,
   both returning `(bytes, length, err)`. `cmd/zsyncmake.ae` calls them.
   `cmd/mklib.ae` is gone.
4. **Tag**: v0.8.0, with the stable list in `PACKAGE.md`.
5. **Licence note**: `LICENSING.md`, but **not in the copyright holder's
   words**, as asked. The holder is Colin Phipps, who has not written or seen
   it; it is the port maintainers' reading and says so. It agrees with aeo's
   reading on both points.
6. **Limits**: in `PACKAGE.md`. **Use `submit_source_file(s, path)`, not
   `submit_source`**: it reads the seed in pieces. `complete()` used to read the
   whole output back and no longer does. Receiving 100 MB peaked at 311 MB
   before and 18 MB now (x86_64; not measured on a Pi). Two limits matter to a
   long-lived agent: nothing frees a state, and one transfer at a time per
   process.
7. **Consumer test**: `itest/run_consumer.sh` (`make itest-consumer`). It fails
   with either of items 1 and 2 undone. It cross-builds for
   aarch64-linux-musl when zig is there (built, not run).

Found on the way: a seed of 16 blocks or more never matched its last block, so
even an identical copy asked for one block again. The Go original handles this
and the port had lost it. Fixed for both forms of seed.

Also changed in the programs: `zsyncmake -b` refuses a size that is not a power
of two, as Go's does (it used to write a file no client would read), and files
of 2 GiB or more are refused.
