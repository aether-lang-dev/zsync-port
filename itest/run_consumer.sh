#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Colin Phipps <cph@moria.org.uk>
# SPDX-License-Identifier: Artistic-2.0
#
# The engine as an Aether package: a scratch project that depends on this
# checkout (by [patch]), with the imports in a lib/ module, makes a control
# file, seeds from a damaged copy, supplies the needed ranges and gets the
# fixture back. It names neither the C shim nor the cryptography package, so
# it fails if aether.toml stops exporting the modules or rcksum/fileio.ae
# stops declaring its @source.
#
# Needs ae and a C compiler; no network once aether-extra-cryptography is
# installed (`ae add` it, at the version in aether.toml). With zig on PATH it is also cross-built for
# aarch64-linux-musl (built, not run).

set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"
AE=${AE:-ae}
DEP=github.com/aether-lang-dev/zsync-port
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
fail() { echo "FAIL: $1"; [ -f "$WORK/log" ] && tail -20 "$WORK/log"; exit 1; }
unset AETHER_LIB_DIR   # the Makefile exports it; a consumer has none

mkdir "$WORK/lib"
cat > "$WORK/aether.toml" <<TOML
[package]
name = "zsync-consumer"

[dependencies]
"$DEP" = "v0.0.0"

[patch]
"$DEP" = "$HERE"
TOML

cat > "$WORK/lib/deliver.ae" <<'AE'
import std.fs
import zsync.control
import zsync.download
import zsync.generate
import rcksum.fileio

exports ( deliver )

// Rebuild `src` at `out` from `seed` plus the ranges asked for. Returns the
// number of bytes supplied, or -1.
deliver(src: string, seed: string, out: string) -> int {
    z, zn, zerr = generate.control_from_file(src, 1024, "", "", "")
    if zerr != "" { println("generate: ${zerr}"); return 0 - 1 }
    c = control.parse(z, zn)
    if control.ctl_ok(c) != 1 { println("parse: ${control.ctl_err(c)}"); return 0 - 1 }
    fd = fileio.open_rw(out)
    s = download.new_state(c, fd)
    serr = download.submit_source_file(s, seed)
    if serr != "" { println("seed: ${serr}"); return 0 - 1 }
    data, n, rerr = fs.read_binary(src)
    if rerr != "" { println("read: ${rerr}"); return 0 - 1 }
    sent = 0
    need = download.needed_byte_ranges(s)
    i = 0
    while i < download.br_count(need) {
        a = download.br_at_start(need, i)
        len = download.br_at_fin(need, i) - a + 1
        download.submit_target_data(s, a, fileio.slice(data, n, a, len), len)
        sent = sent + len
        i = i + 1
    }
    err = download.complete(s)
    fileio.close_fd(fd)
    if err != "" { println("complete: ${err}"); return 0 - 1 }
    return sent
}
AE

cat > "$WORK/run.ae" <<'AE'
import std.os (*)
import deliver
main() {
    sent = deliver.deliver(aether_args_get(1), aether_args_get(2), aether_args_get(3))
    println("sent ${sent}")
}
AE

SRC="$HERE/test/fixtures/ctltest.dat"
cp "$SRC" "$WORK/seed"
printf 'damaged' | dd of="$WORK/seed" bs=1 seek=1500 conv=notrunc 2>/dev/null

cd "$WORK" || exit 1
"$AE" build run.ae --lib lib -o consumer >log 2>&1 || fail "the consumer does not build"
[ "$(./consumer "$SRC" seed out)" = "sent 1024" ] || fail "a seed with one damaged block should need exactly that block"
cmp "$SRC" out || fail "output differs from the source"
[ "$(./consumer "$SRC" "$SRC" out2)" = "sent 0" ] || fail "an identical seed should need nothing"
cmp "$SRC" out2 || fail "output differs from the source"
echo "consumer build and round trip: ok"

if command -v zig >/dev/null 2>&1; then
    "$AE" build run.ae --lib lib --target aarch64-linux-musl -o consumer-arm64 >log 2>&1 \
        || fail "the aarch64-linux-musl cross-build"
    # e_machine, bytes 18-19 of the ELF header: 183 = AArch64
    [ "$(od -An -tu1 -j18 -N1 consumer-arm64 | tr -d ' ')" = 183 ] || fail "not an AArch64 executable"
    echo "aarch64-linux-musl cross-build: ok (not run)"
else
    echo "SKIP: zig is not on PATH, the aarch64-linux-musl cross-build was not tried"
fi
echo PASS
