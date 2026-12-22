# Licence notes for programs that use this package

zsync is copyright Colin Phipps and licensed under the Artistic License 2.0;
[LICENSE](LICENSE) is the text that governs. This port is a Modified Version of
it, distributed under the same licence.

**What follows is the port maintainers' reading, not legal advice. It was not
written or reviewed by the copyright holder, and it grants nothing that LICENSE
does not.** For certainty, ask Colin Phipps <cph@moria.org.uk> or a lawyer.

## Compiling the engine into a program under another licence

We read this as section 8: you may "embed the Package in a larger work of your
own, or [...] build stand-alone binary or bytecode versions of applications
that include the Package, and Distribute the result without restriction,
provided the result does not expose a direct interface to the Package".
Section 9 adds that works which "merely extend or make use of the Package" are
not themselves subject to its terms. So an Apache-2.0 or MIT program may import
these modules and keep its own licence.

## "A direct interface to the Package"

The licence does not define this. Our reading:

- A feature that uses the engine internally, such as a deliver command that
  sends only changed blocks, does not expose one.
- A pass-through does: a `yourtool zsync ...` command that hands its arguments
  to the engine, or a library that re-exports these functions.

If yours does, section 8 does not cover it. Sections 4 to 6 then apply to the
zsync part, which chiefly means making its source available.

## Copying the source

Depend on it as a package instead (`ae add` installs it under
`~/.aether/packages/`, outside your tree). Copying files into your repository
makes you a distributor of the source: sections 2 and 4 apply, the notices stay
in place, and changes must be documented.

## Suggested attribution

Section 8 does not ask for this. We do, as a courtesy, in your NOTICE:

```
This product includes the zsync engine, from the Aether port of zsync
(https://github.com/aether-lang-dev/zsync-port).
zsync is copyright 2004,2005,2007,2009,2025,2026 Colin Phipps
<cph@moria.org.uk>, licensed under the Artistic License 2.0.
```

The package also compiles in `aether-extra-cryptography` (MIT, mostly ported
from Bouncy Castle), whose licence asks for its own notice to be kept.
