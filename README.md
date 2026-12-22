# slipmesh/.github

Shared configuration for the slipmesh repositories: the Renovate preset described below, and the organisation's
profile under [`profile/`](profile/).

The reusable workflows the repositories call live in
[SvarogLab/.github](https://github.com/SvarogLab/.github#shared-workflows), which also lists what a calling
repository and the organisation need. This repository's tags up to `v4.0.3` keep the workflows it held before;
a caller still pinned to one of them keeps working.

## Checking a change before pushing it

`tests/renovate.sh` runs Renovate in dry-run on fixture repositories through `npx`, which needs Node 24 or later,
and its lookups on github.com need a token in `GITHUB_COM_TOKEN`:

```sh
GITHUB_COM_TOKEN=$(gh auth token) tests/renovate.sh
```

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
- **This repository's old workflow tags stay put too.** A caller's `uses: slipmesh/.github/...@vX` is left
  alone, like one of `SvarogLab/.github`: it moves by hand, to `SvarogLab/.github`.

The Rust repositories commit `Cargo.lock`, and Renovate refreshes it in every pull request it opens.

Repositories whose pins move only in lockstep with checksums - `versions.env` in `talos-kernel` and
`talos-installer` - carry no `renovate.json`.

A repository changes any of this for itself by adding keys next to `extends` in its own `renovate.json`.
