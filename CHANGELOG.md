# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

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
