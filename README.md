# mach-git

A read-only git client for [Mach](https://github.com/briar-systems/mach): list
a remote's refs, resolve its default branch, read named files at a commit, write one commit's tree into a
directory, and make an empty repository, with no git binary. It speaks smart HTTP protocol v2 over
[mach-fetch](https://github.com/briar-systems/mach-fetch) and reads local
repositories through `file://`. There is no push, merge, index or history walk.

```mach
var opened: res[remote.Remote, error.Error] = remote.open(?a, "https://github.com/briar-systems/mach-std",
    remote.options(?anchors.bundle.store));
if (sel opened.err) { ret 1; }
var r: remote.Remote = opened.ok;
fin { remote.close(?r); }

# HEAD: the default branch's full name, such as refs/heads/main, and its commit
var head: res[remote.Ref, error.Error] = remote.head(?r, ?a);
if (sel head.err) { ret 2; }
fin { remote.ref_dnit(?a, ?head.ok); }

var tags: res[Vector[remote.Ref], error.Error] = remote.tags(?r, ?a);
if (sel tags.err) { ret 3; }
fin { remote.refs_dnit(?a, ?tags.ok); }
# each ref is a name and the commit it peels to, ordered by name. remote.refs
# lists any prefix, such as refs/heads/

# two fetches whatever the count: trees without blobs, then the named blobs
var read: remote.FileRead = remote.FileRead{commit: commit, path: "mach.toml"};
val got: err[error.Error] = remote.files(?r, ?a, ?read, 1);
fin { remote.files_dnit(?a, ?read, 1); }

val wrote: err[error.Error] = remote.fetch(?r, ?commit, "dep/std");
```

Import modules by source path: `use git.remote;`, `use git.error;`.

## Design

- **Transports** are rows of a scheme table, each a member of
  `git.transport.Transport`: open from a url, list refs under a prefix,
  resolve HEAD to the branch it names and its commit, and fetch into an object store one commit with its tree, commits with their trees
  and no blobs, or objects by id. `https://` is smart HTTP v2 (`ls-refs` with
  `peel` and `ref-prefix`, and `symrefs` for HEAD, then `fetch` at depth 1, with `filter blob:none`
  for trees alone when the server offers it). `file://` reads a repository
  in place. `ssh://`, `git://` and `host:path` are refused with an error naming
  the transport they would need.
- **Object stores** (`git.store.Store`) return an object only once its content
  hashes to the id asked for. A fetched pack is checked against its trailer,
  every entry hashed and its OFS and REF deltas resolved, all in memory. A
  local repository is read from loose objects and version 2 pack indexes.
- **Object formats** are data (`git.format`): ids, tree entries, delta bases
  and pack trailers take their width from the repository's format, so SHA-256
  repositories are a new row. SHA-1 comes from `std.compat.sha1`.
- **Trees** are written with their modes: the executable bit, symlinks, and a
  submodule as an empty directory. A name that is empty, `.`, `..`, `.git`, or
  holds a separator is refused, and so is an entry whose path already exists.
  The destination is created, or must be empty.
- **Repositories** made by `git.repository.init` are a `.git` with no objects
  and HEAD naming an unborn branch, which the git cli reads as a fresh
  `git init`.
- **HEAD** is reported as the full name of the branch it points to. A
  detached HEAD is named `HEAD`, and an unborn one is `Error.unborn`.
- **Errors** are values (`git.error.Error`), carrying the server's own message
  from an `ERR` line or the error sideband.

HTTPS is verified against the trust anchors passed in `Options`, typically a
system bundle loaded with mach-tls's `tls.cert.bundle`. Credentials for
private repositories are not supported yet.

## Build

```sh
mach dep pull .
mach build .
mach test . --timeout 5m
```

The tests build all fixture repositories purely in Mach inside temporary scratch
directories and need no external `git` CLI. One test reads github.com over
HTTPS and skips when the host is unreachable.

## Workflow

`main` is the default and only long-lived branch. Work branches from it as
`feat/<issue>` or `fix/<issue>` and returns through a pull request.

`main` requires a pull request and a passing `gate` check. It cannot be deleted
or force-pushed, and pull requests squash merge, so the pull request title is the
commit. Repository admins can bypass these rules to cut a release. Once a `v*` tag
is pushed, only an admin can move or delete it.

A dependency pin names a release version, or a commit on the dependency's `main`
when no release carries the change yet. Never a branch, and never a commit that
lives only on a feature branch, since squash merges leave those unreachable.

Commits follow [Conventional Commits](https://www.conventionalcommits.org), with
the issue number as the scope: `fix(#12): reject a negative length`.

Issues are labeled on independent axes:

| axis | labels |
| --- | --- |
| semver magnitude | `patch`, `minor`, `major` |
| kind of work | `feature`, `fix`, `removal`, `chore`, `performance` |
| where, omitted for core code | `testing`, `tooling`, `doc` |
| severity and state | `critical`, `blocked`, `parked`, `security` |
| discussion | `discussion` |

## CI

`.github/workflows/ci.yml` runs on pull requests, on Linux. It checks formatting,
builds every artifact for every target in `mach.toml`, and runs the unit tests of
the targets the runner can execute. Targets no runner executes, such as riscv, are
built, never tested. Nothing runs under emulation.

To test on other hosts before merging, such as a darwin-specific change, dispatch
it on the branch: `gh workflow run CI --ref <branch> -f runners='["macos-15"]'`.
A project whose primary host is not Linux changes the default runner list in the
`test` job's matrix.

CI checks that the project builds and its unit tests pass. Integration, load or
demo suites are not CI jobs. Run them locally.

`gate` is the check the branch rules require. It fails if any job it needs
failed or was cancelled.

CI and CD install the newest mach release that satisfies the `mach` range in
`mach.toml`, so the manifest is the only place the compiler version lives.
`mach --version` in each run records which release built it.

## Releases

1. Set `version` in `mach.toml` and merge that into `main` as `chore(release): X.Y.Z`.
2. Tag the merge commit and push the tag: `git tag vX.Y.Z && git push origin vX.Y.Z`.

`.github/workflows/cd.yml` checks that the tag is on `main` and matches the manifest version,
runs CI in the release profile on every host the project ships to (the
`runners` list in `cd.yml`, trimmed to the targets it declares), cross-builds
every artifact for every target in release, and publishes a GitHub release. Each artifact is packaged per target
(`.zip` for Windows, `.tar.gz` elsewhere) with `SHA256SUMS`. Names and paths come
from `mach build --plan`, so a new target or artifact needs no workflow change.
The notes are the version's `CHANGELOG.md` section, or generated from merged pull
requests when there is none. A tag with a prerelease part, such as `v1.0.0-rc.1`,
is published as a prerelease.

## License

MIT. See [LICENSE](LICENSE).
