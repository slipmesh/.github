# slipmesh/.github

Shared configuration for the slipmesh repositories: the reusable workflows under
[`.github/workflows/`](.github/workflows/), and the Renovate preset described below.

## Third-party licenses

A Rust repository calling these workflows carries three files at its root:

- `deny.toml`, the [cargo-deny](https://embarkstudios.github.io/cargo-deny/) policy that `rust.yml`'s `licenses`
  job checks every pull request against: the licenses its dependencies may carry, given the repository's own, and
  the sources it takes crates from.
- `about.toml` and `about.hbs`, the [cargo-about](https://embarkstudios.github.io/cargo-about/) configuration and
  template the notices are rendered from. A repository that ships no binaries can leave them out; one that has them
  gets them rendered in every pull request too, so a license `about.toml` does not accept fails there.

Every binary ships with three notices, staged next to it at `<arch>/release/` in the `binaries-<arch>` artifact. The
artifact is one tar of that tree, since the artifact store drops file modes: binaries arrive as 0755, notices as
0644, and `image.yml` and `release.yml` unpack it.

- `THIRD-PARTY-NOTICES`, the crates it links, covering both arches' dependency graphs, so every copy is the same.
- `COPYRIGHT-rust-std.html`, the standard library and what it is built from, as the toolchain ships it.
- `COPYRIGHT-musl`, the C library the musl target links statically.

`image.yml` lays them on top of the image the caller's Dockerfile builds, at `/usr/share/licenses/<repo>/`, from a
build context of their own: the Dockerfile and its `.dockerignore` need nothing for them. `release.yml` with
`download-binaries` attaches them to the GitHub Release, set aside before `prepare` runs, and fails when another
asset has the same file name.

A repository that ships an image checks its Dockerfile in every pull request by calling `image.yml` with `push: false`
and `binaries` naming what the Dockerfile copies. That builds the image from empty files at the binaries' paths and
pushes nothing, so a `COPY` the release build would fail on fails the pull request. The job still needs
`packages: write`, which `image.yml` declares for its release build: a pull request from a fork, whose token is
read-only, cannot run it.

## CI app

`release-pr.yml` pushes and opens its pull request as the organisation's GitHub App. The organisation needs:

- a GitHub App (Settings → Developer settings → GitHub Apps), installable only on that account, without a
  webhook, with Contents and Pull requests set to Read and write, installed on the calling repositories;
- its client ID in the organisation variable `CI_APP_CLIENT_ID`;
- its private key in the organisation secret `CI_APP_PRIVATE_KEY`, visible to the calling repositories only: the
  key writes to every repository the app is installed on.

The caller passes the secret on:

```yaml
jobs:
  release-pr:
    uses: slipmesh/.github/.github/workflows/release-pr.yml@<version>
    permissions:
      contents: read
    with:
      bump: sed -i "s/^version = \".*\"/version = \"$VERSION_NUMBER\"/" Cargo.toml
    secrets:
      CI_APP_PRIVATE_KEY: ${{ secrets.CI_APP_PRIVATE_KEY }}
```

## Checking a change before pushing it

`tests/*.sh` test the workflows' steps by running them. `tests/image.sh` builds with `docker buildx` and skips the
builds where there is none; with `TEST_REGISTRY` naming a registry such as `localhost:5000`, it also pushes by digest.
`tests/renovate.sh` runs Renovate through `npx`, which needs Node 24 or later, and its lookups on github.com need a
token in `GITHUB_COM_TOKEN`, such as `GITHUB_COM_TOKEN=$(gh auth token)`.
[zizmor](https://docs.zizmor.sh/) audits the workflows for unsafe defaults:

```sh
for t in tests/*.sh; do [ "$t" = tests/lib.sh ] || "$t"; done
zizmor --offline --config .github/zizmor.yml .github/workflows
```

CI runs the tests, not zizmor.

## Renovate preset

[`default.json`](default.json) is the Renovate preset these repositories share. Renovate runs self-hosted, hourly
from 08:00 to 18:00 UTC, and only on a repository that carries its own configuration: one without is skipped, and
no onboarding pull request is ever opened. It opens pull requests and never merges them.

A repository opts in with a `renovate.json` at its root:

```json
{
  "$schema": "https://docs.renovatebot.com/renovate-schema.json",
  "extends": ["github>slipmesh/.github"]
}
```

The preset extends [SvarogLab's](https://github.com/SvarogLab/.github#renovate-preset), which sets the rest on
top of `config:recommended`: `build(deps)` and `ci(deps)` subjects, compatible updates in one pull request,
`kube` and `k8s-openapi` together, the shared workflows' tags left alone, fixes only on each `release-X.Y`
branch, requirements raised with the release. What this one adds:

- **`sliplib` crates move together.** They are tagged together from one workspace, and a crate moved alone puts
  two copies of the crates it depends on into one build, whose types no longer match. Every crate from
  `slipmesh/sliplib` arrives in one pull request.
- **This repository's workflows stay put too.** A caller's `uses: slipmesh/.github/...@vX` is left alone, like
  one of `SvarogLab/.github`: it moves by hand.

The Rust repositories commit `Cargo.lock`, and Renovate refreshes it in every pull request it opens.

Repositories whose pins move only in lockstep with checksums - `versions.env` in `talos-kernel` and
`talos-installer` - carry no `renovate.json`.

A repository changes any of this for itself by adding keys next to `extends` in its own `renovate.json`. This one
does: the actions its workflows use, and the CI tools they pin as `*_VERSION` variables with a `# renovate:`
comment, arrive in one pull request, updated on every run as new versions appear. An
action update reaches no caller until a release of this repository, and none is cut for one, so that pull request is
merged when the next release is prepared.
