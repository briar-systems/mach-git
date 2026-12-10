# mach-template

<!-- template -->
A bone stock [Mach](https://github.com/briar-systems/mach) 7 Hello, World,
exactly the project `mach init` makes, with its entry at `src/bin/main.mach`, with a GitHub repository set up around it: pull request CI
on Linux, Windows and macOS, tag-driven releases with prebuilt binaries,
protected branches, and a label set.

## Using this template

```sh
gh repo create <owner>/<repo> --template briar-systems/mach-template --public --clone
cd <repo>
./setup.sh
```

`setup.sh` is run-and-delete. It runs once, removes itself in the commit it
makes, and is never needed again. If it fails partway, fix the cause and run
it again. It:

- sets the project id to the repository name, minus any leading `mach-` and
  with dashes turned into underscores.
  Pass an id to choose another: `./setup.sh <id>`
- removes this section from the README
- commits and pushes those changes
- creates the `main` branch and makes it the default
- allows squash merges only, with the pull request title as the commit
- replaces GitHub's stock labels with the set below
- adds rulesets that protect `main` and `v*` tags

It needs `git` and `gh`, logged in with admin rights on the repository.
Update the copyright holder in `LICENSE` yourself.
<!-- /template -->

## Build

```sh
mach dep pull .
mach build .
mach run .
mach test . --timeout 5m
```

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
