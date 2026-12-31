# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.10.5] - 2026-12-31

### Fixed

- Tests build all fixture repositories and verify working trees purely in Mach inside scratch directories, removing all shelling out to `git` and `sh` and all working-directory-relative paths so `mach test --include-deps` passes from consumer projects (#43).

## [0.10.4] - 2026-12-29

### Fixed

- A host with more than eight addresses is reached. It was reported as not found (briar-systems/mach-fetch#62).

### Dependencies

- mach-fetch `^0.9.5`.

## [0.10.3] - 2026-12-29

### Fixed

- A request over HTTPS whose server is silent for 20 s, or whose connection is lost, is sent again on a new connection, three times in all and within `timeout_ns`. One silent connection used to hold a pull for the whole 300 s and then fail it. A 429 or a 503 is sent again too (#38).
- A network error says what went wrong in words, such as "the server went silent or the time ran out", in place of a number (#38).

### Dependencies

- mach-fetch `^0.9.4` is required.

## [0.10.2] - 2026-12-28

### Dependencies

- mach-tls `^0.21.5` (briar-systems/mach-tls#216). The check of a server's Finished message now keeps the expected value secret until it is compared. No leak was observed. Applications that pin mach-tls must refresh their pin too.

## [0.10.1] - 2026-12-28

### Fixed

- Opening an HTTPS loop with an empty trust store still fails, but now releases the resolver and its runtime. Projects that also pin fetch should update to 0.9.2 (#35).

## [0.10.0] - 2026-12-28

### Changed

- **Breaking:** projects that also use fetch must move to `^0.9.1`. The minimum versions of std, deflate and tls are now 11.12.1, 0.2.1 and 0.21.3.

### Fixed

- Closing an HTTPS remote now releases the I/O runtime of its own loop. Remotes that share a loop release its runtime when the caller closes it. Each loop used to leave two file descriptors open on Linux (#33).

## [0.9.0] - 2026-12-25

### Changed

- **Breaking:** fetch `^0.4.0` is required, so a project that also depends on fetch moves with it.
- std `^11.10.0` and tls `^0.21.0` are required.

### Fixed

- `remote.loop_open` opens a loop in memory that was used before (briar-systems/mach-fetch#23). It refused by chance, on what the memory held.

## [0.8.0] - 2026-12-23

### Changed

- **Breaking:** fetch `^0.3.0` is required, so a project that also depends on fetch moves with it.

### Fixed

- A fetch over https no longer slows to about 300 KB/s where the server sends the framing of its chunks as TLS records of their own. The connection then waited 50 ms at each chunk with the data already received (briar-systems/mach#5517).

## [0.7.0] - 2026-12-22

### Changed

- **Breaking:** the std dependency moves to `^11.0.0`, so a project that also depends on std moves with it. Building needs mach 8.23.0 or later.
- deflate `^0.2.0`, fetch `^0.2.0`, pki `^0.6.0`, tls `^0.20.0` are required.

## [0.6.0] - 2026-12-16

### Added

- `remote.head` resolves a remote's HEAD: the full name of the branch it points to, such as `refs/heads/main`, and the commit it peels to, so a caller reads the default branch without guessing it. A detached HEAD is named `HEAD`. An unborn HEAD is the new `Error.unborn`, naming its branch when the remote says it. `transport.Transport` gains the `head` member, filled by smart http (`ls-refs` with `symrefs`, `peel`, `ref-prefix HEAD`, and `unborn` when offered) and by `file://` (HEAD through loose refs and packed-refs), and `remote.ref_dnit` releases the name (#26).

## [0.5.2] - 2026-12-11

### Added

- `remote.files` sets `time` on every read, its commit's committer time in seconds since the Unix epoch, from the commit object it already reads. `tree.commit_time` parses it (#22).

## [0.5.1] - 2026-12-11

### Added

- The `windows-aarch64` target, and a `windows-11-arm` runner in CD, so mach-git is tested natively on the aarch64 Windows host mach ships to.

### Changed

- Dependencies move to the releases that admit only mach 8: std 10.9.0, tls 0.19.2, whose trust store holds the whole Windows ROOT store, http 0.26.2, pki 0.5.2, fetch 0.1.4, crypto 0.30.3, deflate 0.1.4 and encoding 0.1.2.
- The compiler range is `mach = "^8"`, and the dependencies are pinned in `mach.toml` with `pin`, which mach 8 reads, in place of gitlinks and `.gitmodules`, which it does not. `dep/` is no longer committed. mach 7 skips a release whose range excludes it, so 7.x users keep 0.5.0 (briar-systems/mach#5311).

## [0.5.0] - 2026-12-11

### Added

- `transport.Options.loop` names a fetch loop that every https remote given it runs on, so remotes to one host share one kept connection and one TLS session. fetch draws a process's TLS sessions from a table of 16, and a remote with its own loop holds one for as long as it is open, so a consumer holding more than 16 remotes open had the 17th refused. `remote.loop_open` and `remote.loop_close` open and close a loop to share, and `remote.Loop` is its type. nil, the default, opens a loop for the remote alone, as before (#16).

### Changed

- A request finishes its exchange once its response is read, so its connection goes back to the loop's client for the next request of any remote. The body stays in the remote's own response buffer until its next request (#16).

## [0.4.1] - 2026-12-11

### Changed

- The compiler range admits mach 8: `mach = ">=7.17.0, <9"`, and dependencies move to releases that admit it.

## [0.4.0] - 2026-12-10

### Changed

- **Breaking:** `transport.Options.authorization` is a `View` instead of a `crypto.contracts.SecretBytes`. A `SecretBytes` welded `Options`, and through `Transport.open` every `Transport` and `Remote`, so a consumer could not keep a remote behind an untyped `ptr`. The value is still copied at open and sent as a field marked sensitive, only to the remote's own host. mach-git no longer depends on mach-crypto directly (#13).

## [0.3.0] - 2026-12-10

### Added

- `transport.Options` carries an optional `authorization`, the whole `Authorization` value as a `crypto.contracts.SecretBytes`, so an https remote can be a private repository. The smart transport sends it as a sensitive header on the `info/refs` request and the `git-upload-pack` POST. It is read once while the remote opens and declassified only into the header, never kept in the transport's state, and since mach-fetch follows no redirect only the remote's own host receives it. A value longer than 4096 bytes is refused before any request (#11).

### Changed

- Requires mach-crypto `^0.30.1` directly, for `SecretBytes`.

## [0.2.2] - 2026-12-10

### Changed

- Requires mach-tls `^0.19.0` and mach-fetch `^0.1.1`, so a consumer can load the host's trust anchors with mach-tls's `cert.system.anchors` beside mach-git.

## [0.2.1] - 2026-12-10

### Fixed

- A library importing `git.repository` builds for a host with no processes, such as wasi. The test fixture's shell is its own member behind the process capability, and where it is absent the fixture tests skip (#7).

### Fixed

- A consumer builds for a host that cannot start a process, such as wasi-wasm32. The test fixture's shell sits behind a capability gate, so its `std.process.exec` import no longer reaches every build through `#[testing] use git.fixture` (#7).

## [0.2.0] - 2026-12-10

### Added

- `remote.refs` lists a remote's refs under a prefix, such as `refs/heads/` or `refs/tags/`, each with the commit it peels to (#4).
- `remote.files` reads named files at a commit without fetching the rest of its tree: over https two fetches whatever the count, a `filter blob:none` fetch of the trees and then one of the wanted blobs, and over `file://` a read in place (#4).
- `repository.init` writes an empty repository with a named initial branch (#4).

### Changed

- Breaking: a listed ref is a `Ref` where it was a `Tag`, and `tags` is the listing under `refs/tags/`. The transport contract gains the calls that fetch trees and objects (#4).

### Added

- `remote.refs(r, a, prefix)` lists the refs under any prefix, such as `refs/heads/`, each with the object it peels to. `remote.tags` is `refs` under `refs/tags/` (#4).
- `remote.files(r, a, reads, count)` reads named files at commits in two fetches whatever the count: the commits and their trees without blobs (`filter blob:none` over https when the server offers it), then the blobs the paths name. `file://` reads them in place. A path that names no regular file is reported as not found (#4).
- `repository.init(a, dir, branch)` writes an empty repository whose HEAD names an unborn `branch`, and refuses a directory that already holds a `.git` (#4).

### Changed

- **Breaking:** `transport.Tag` is `transport.Ref`, and `tags_dnit` is `refs_dnit`. The transport contract's `tags` is `refs`, which takes the prefix, and it gains `trees` and `objects` (#4).

## [0.1.0] - 2026-12-10

### Added

- `git.remote`: open a repository by URL, list its tags with the commit each peels to, and fetch one commit's tree into a directory (#1).
- `https://` speaks git protocol v2 over mach-fetch: `ls-refs` with peel, then a depth-1 fetch of one commit. `file://` reads a local repository in place, from loose objects, packs, loose refs and packed-refs.
- `ssh://`, `git+ssh://`, `git://`, `host:path` and plain `http://` are refused with an error naming the missing transport. Plain HTTP is refused because a tag's commit read without TLS is unauthenticated.
- Packs are checked against their trailer, every object is hashed against its id, and OFS and REF deltas are resolved. The object format is a parameter, so SHA-256 is one more row beside SHA-1.
- Trees are written with the executable bit and symlinks. A submodule becomes an empty directory. Unsafe names and duplicate entries are refused, and a fetch into a directory that is not empty is refused.
