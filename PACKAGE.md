# Using the engine as an Aether package

The block-matching engine and the `.zsync` format, without the HTTP client:
your program moves the bytes. (For the command-line programs see README.md.)

```sh
ae add github.com/aether-lang-dev/aether-extra-cryptography@v0.1.1
ae add github.com/aether-lang-dev/zsync-port@v0.8.0
```

The first is this package's own dependency (MD4 and SHA-1). A build finds it
without your manifest naming it, but `ae add` (as of 0.986.0) does not install
dependencies of dependencies, so a clean machine needs both lines. The C shim
(`rcksum/fileio.c`) is compiled in without being named. Package versions carry a `v`. They are this
port's own and not releases of Colin Phipps' zsync, whose tags have no `v`;
control files still say `zsync: 0.7.1`, the version whose format they are.

## The shape of a transfer

```aether,fragment
import zsync.generate
import zsync.control
import zsync.download
import rcksum.fileio

// sender: describe the file (block size 0 = choose one)
z, zn, err = generate.control_from_file("app.jar", 0, "", "", "")

// receiver: what is missing, given an older copy?
c = control.parse(z, zn)                    // check control.ctl_ok(c) == 1
fd = fileio.open_rw("app.jar.part")         // creates or TRUNCATES
s = download.new_state(c, fd)
serr = download.submit_source_file(s, "app.jar")
need = download.needed_byte_ranges(s)       // br_count, br_at_start, br_at_fin (inclusive)

// for each piece the sender supplies:
download.submit_target_data(s, offset, bytes, len)

err2 = download.complete(s)                 // "" when whole
fileio.close_fd(fd)
// check your own digest, then rename app.jar.part over app.jar
```

`itest/run_consumer.sh` is this as a working project.

## Stable functions

These keep their names, arguments and meaning within a minor version. Anything
else in the repository may change without notice.

| Module | Functions |
|---|---|
| `zsync.generate` | `control_from_file`, `control_from_bytes`, `default_blocksize` |
| `zsync.control` | `parse`, and the readers `ctl_ok`, `ctl_err`, `ctl_filelen`, `ctl_blocks`, `ctl_blocksize`, `ctl_checksum`, `ctl_filename`, `ctl_mtime`, `ctl_urls` |
| `zsync.download` | `new_state`, `submit_source`, `submit_source_file`, `needed_byte_ranges`, `br_count`, `br_at_start`, `br_at_fin`, `submit_target_data`, `status`, `progress`, `complete` |
| `rcksum.fileio` | `open_rw`, `open_ro`, `close_fd`, `read_at`, `slice`, `view`, `rfc1123z` |

The package exports its root (`modules = "."`), because its modules import
each other by dotted path. So `cmd.*` and `test.*` are importable names in your
project too; a module of your own called `rcksum`, `zsync`, `cmd` or `test`
could collide.

## Limits and behaviour

- **Integrity.** MD4 (often truncated) finds blocks and SHA-1 checks the whole
  file, because the format says so. Both are broken as cryptography, and
  `complete()` skips the SHA-1 when the control file has none. **Check a digest
  of your own, such as SHA-256, after `complete()`.**
- **Size.** Files must be under 2 GiB: lengths and offsets are 32-bit.
  `generate`, `parse` and `submit_source_file` return an error above that.
- **Memory.** `control_from_file`, `submit_source_file` and `complete` read in
  pieces, so memory follows the number of blocks, not the file size. For
  100 MB in 2048-byte blocks (Linux x86_64), peak resident memory was 4 MB to
  make the control file and 18 MB to receive. `submit_source` and
  `control_from_bytes` take the whole file as one string.
- **Nothing frees a state.** There is no call to release what `parse` and
  `new_state` allocate (most of that 18 MB). A long-lived process making many
  transfers grows by that much each time; do each in a short-lived process.
- **One thread at a time.** `fileio.read_at` keeps its byte count in a C
  static, so do not run two transfers at once in one process.
- **Target data.** `offset` must be a multiple of the block size, and so must
  each piece's length, except the piece that ends the file: a partial block
  elsewhere is dropped. The return value counts bytes taken in, not bytes that
  matched. A block whose MD4 is wrong is not written and stays needed, so ask
  `needed_byte_ranges` or `status` again.
- **Seed absent or unreadable.** `submit_source_file` returns an error and the
  state is unchanged: carry on, and everything is needed.
- **Seed shorter, longer or unrelated.** Not an error. What matches is used,
  wherever it is in the seed. Several seeds may be submitted in turn.
- **Seed is the output file.** `open_rw` has already truncated it, so it
  matches nothing and the old copy is lost. Write to another name and rename.
- **Empty file.** `generate` makes a control file for one, but `parse` refuses
  it ("not a zsync file"). Send it as is.

## Licence

Artistic License 2.0. See [LICENSING.md](LICENSING.md).
