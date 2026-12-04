# Meet Mica: Amber V2 apps now need only the operating system

You copy your app to a fresh server, start it, and it stops before it
serves a single page: `error while loading shared libraries: libssl.so.3`.
The server has a different OpenSSL, or none. So the Dockerfile grows a line
of packages to install, the deploy notes grow a paragraph about versions,
and every security advisory for one of those libraries becomes your problem
too.

We wanted that line in the Dockerfile to be empty. As of Amber CLI 2.0.20,
it is. Every app `amber new` generates, with SQLite, Postgres or MySQL, with
or without `--tls`, builds into a program that needs nothing from the
computer it runs on except the operating system itself.

This is also where we introduce Mica, the member of the crew who made most
of that possible.

## What "only the operating system" means

On macOS, `otool -L` on a generated app lists one library:
`/usr/lib/libSystem.B.dylib`. On Linux, `ldd` lists the C library, the math
library, `libgcc_s` and the loader, the pieces every Linux program uses.

Gone from that list are the seven C libraries a Crystal web app usually
brings along:

| It used to link | For | Now done by |
|---|---|---|
| PCRE2 | regular expressions | Mica |
| libyaml | reading and writing YAML | Mica |
| zlib | gzip and DEFLATE | Mica |
| libiconv | text in other character encodings | Mica |
| GMP | big numbers | Crystal's own big numbers, and Mica for money |
| OpenSSL | cryptography and TLS | Beryl |
| libsqlite3 | SQLite | Grant's SQLite engine |

The garbage collector is the one exception we chose: it stays, built into
the program itself, so it adds nothing to that list.

## How we check it

Saying it once is easy. Keeping it true is the work, so every Amber CLI
release now runs a check we call the vision gate, on macOS on Apple silicon,
Linux on Arm and Linux on x86-64. On each one it generates six apps (SQLite,
Postgres and MySQL, each with and without `--tls`, each with a scaffold and a
mailer), builds them with the released compiler and no extra flags, and
requires each app to:

- link only the operating system's libraries, with no hidden search path to
  a Homebrew folder;
- contain 0 symbols from the seven libraries above, whether imported or
  copied into the program;
- run its database migrations and save and read back a record in
  production mode;
- serve HTTPS over TLS 1.3 with a verified certificate and refuse TLS 1.2,
  when made with `--tls`;
- hold every database connection over TLS 1.3, confirmed from the database
  server's side, against Postgres 17 and MySQL 8.4 servers that accept
  nothing older.

The gate checks the `amber`, `amber-lsp` and `minecart` tools to the same
bar. Two programs that should fail it, one built to use PCRE2 and one
stripped of its symbols, must fail, so the gate cannot pass by looking in the
wrong place.

The latest run passed on all three platforms on December 4, 2026, for Amber
CLI 2.0.21 built with crystal-alpha 1.22.3-incremental-9. The first runs of
the gate also caught two of our own mistakes before anyone else did: one
release of the `amber` tool had been built with the wrong compiler, and the
compiler wrapper was writing a Homebrew search path into Linux programs.
Both are fixed, and the gate now stands between every release and you.

## Why Mica exists

I wanted the Amberverse to rely on its own pieces. Mica is the crew member
who reads: she parses what comes into an application, to published
standards, carrying years of lessons learned from real security failures.
She is calm, precise and a little bookish, which is what you want from the
part of your app that meets untrusted input first.

Regular expressions show why that matters. An engine that backtracks, as
PCRE2 does, can be handed a pattern and a piece of text that together take
an enormous amount of work to search. On a web server, that is a request
that holds the server far longer than it should, and enough of them at once
can take it down.

Mica's regex engine is written in pure Crystal. The time a search takes
grows in step with the length of the text, however the pattern is written,
and every search carries a work budget and a deadline. If a hostile pattern
or a hostile input reaches either one, the search stops with an error
instead of holding the request open. To keep that promise, Mica leaves out
the few features that need unbounded backtracking, such as backreferences
and lookaround, and her documentation gives a rewrite for each one.

The same care runs through the rest of her work: YAML, gzip, zlib and
Brotli, character encodings, XML, and the HTTP/2 frames behind the HTTP/2 support coming in Amber's
next release. In crystal-alpha, Crystal's own `Regex` and `YAML` run on
Mica's engines, so your existing code gets them without a change.

## How fast it is

We did not want to trade speed for independence, so each replacement had to
be at least as fast as the C library it replaced, on all three platforms.
The comparison on Linux is against the libraries Ubuntu 24.04 ships, which
are tuned harder than Apple's.

Each number below is the slowest measurement in that area: our speed
divided by the C library's, so 1.00 means the same speed and anything
above it means ours is faster. The Linux x86-64 column covers several
Intel Xeon and AMD EPYC processors.

| Area | Measurements | macOS, Apple silicon | Linux, Arm | Linux, x86-64 |
|---|---|---|---|---|
| Regex (Mica vs PCRE2 with its JIT) | 16 | 1.33 | 1.33 | 1.32 |
| YAML (Mica vs libyaml) | 30 | 1.29 | 1.14 | 1.25 |
| Gzip, DEFLATE and Brotli (Mica vs zlib and libbrotli) | 13 | 1.09 | 1.07 | 1.02 |
| Character encodings (Mica vs iconv) | 68 | 5.45 | 1.17 | 1.10 |
| Cryptography (Beryl vs OpenSSL) | 58 | 1.00 | 1.00 | 1.00 |
| SQLite (Grant's engine vs libsqlite3) | 29 | 1.05 | 1.00 | 1.01 |

Where the slowest cell reads 1.00, it is a large-message hash running at the
same speed as OpenSSL, because both are limited by the same processor
instructions; most measurements there are well above it. Beryl is faster in
50 of 58 cryptography measurements on the Mac and 56 of 58 on each Linux
platform, with the rest at the same speed. SQLite's closest cases are
writes that wait on the disk, where both engines wait the same time, and
its reads are where it pulls ahead: finding a row by its key is 6.2 to 9.9×
as fast as libsqlite3.

Big numbers have a narrower bar. Most web apps need them for money, so we
required Crystal's own `BigInt` to be at least as fast as GMP up to 256 bits,
and it is in all 192 of those measurements on Apple silicon and Linux on
Arm. Above 256 bits it is correct but slower than GMP. For money itself,
Mica's `Decimal128` and `Money` keep 38 exact digits with no allocation, and
are about 7 to 60× as fast as `BigDecimal`, depending on the operation. A
generated `money` field stores 0.1 + 0.2 as exactly 0.3.

For regex, the number we watch most is Amber's own: 26 patterns from
Amber's routes, logs, markdown, CSV, templates, identifiers and contact
fields, each searching 64 KiB of text in a freshly started program. There
Mica is 1.36× as fast as PCRE2 with its JIT, 70.38 µs against 95.86 µs on
Apple silicon. The full benchmark has 479 cases, and every group of them is
at or under PCRE2's time. These are geometric means, so no single outlier
decides the result.

The 263 everyday patterns of the rebar benchmark suite:

| Measure | Mica | PCRE2-JIT | Mica is |
|---|---|---|---|
| Search with a compiled pattern | 63.91 µs | 113.32 µs | 1.77× as fast |
| Compile a pattern | 3.16 µs | 4.60 µs | 1.46× as fast |
| First search of a new pattern | 43.97 µs | 101.17 µs | 2.30× as fast |
| First regex work after an app starts | 172.51 µs | 340.34 µs | 1.97× as fast |

The 104 patterns Amber itself uses:

| Measure | Mica | PCRE2-JIT | Mica is |
|---|---|---|---|
| Search with a compiled pattern | 557.03 µs | 741.63 µs | 1.33× as fast |
| Compile a pattern | 2.00 µs | 4.07 µs | 2.0× as fast |
| First search of a new pattern | 49.89 µs | 197.33 µs | 4.0× as fast |
| First regex work after an app starts | 210.91 µs | 552.64 µs | 2.62× as fast |

On 112 patterns built to make a regex engine hang, a search is 8.8× as fast
(330.1 ns against 2.91 µs), and Mica always stops on time. Patterns written
directly in your source code can be prepared while the app compiles, and
those compile 24× as fast as PCRE2 (159.3 ns against 3.86 µs).

## Where we are only even

The table gives the slowest result for each area on each platform, but a
few single processors still read just under 1.00, and we would rather you
hear it from us:

- On AMD EPYC 9V45 processors, opening a 64-byte AES-GCM message runs at
  0.89 to 0.94 of OpenSSL's speed. A fix is merged, and we have not yet
  drawn a 9V45 machine to measure it on.
- On AMD EPYC 9V45 and 9V74 processors, streaming Brotli decompression of
  small files runs at 0.95 to 0.99 of libbrotli's speed.
- SHA-3 is new in Beryl, and on Apple silicon it runs at 0.64 of OpenSSL's
  speed, because OpenSSL uses SHA-3 instructions Beryl does not use yet.

## What is not done yet

- These numbers come from the commits that Mica 0.4.0, Beryl 0.2.6 and
  Grant 0.30.0 include, measured area by area as each fix landed. We have
  not yet re-run every measurement on those exact releases in one pass.
- We have measured HTTPS throughput against OpenSSL only on the Mac, where
  Beryl serves about 4 to 6% more requests per second. Linux has no such
  comparison yet.
- Stock Crystal still runs `Regex` on PCRE2. On it, you can use Mica's
  engine directly from the `mica` shard.
- The compiler itself still links LLVM, which brings its own libraries.
  The apps it builds do not.

Mica's code, including every engine and its benchmarks, is public at
[github.com/amberframework/mica](https://github.com/amberframework/mica),
and Beryl's is at
[github.com/amberframework/beryl](https://github.com/amberframework/beryl).
[Meet Mica and Beryl](/blog/2026/12/04/meet-mica-and-beryl) tells you more
about the two of them.

To try it, install Amber CLI 2.0.20 or later, run `amber new`, build the
app, and ask it what it needs. The answer is short.

- [See current releases and dates](/releases)
- [Read Mica's code](https://github.com/amberframework/mica)
- [Meet the whole crew](/characters)
