#!/usr/bin/env bash
# What this preset adds to SvarogLab's: Renovate runs in dry-run on fixture repositories whose renovate.json is
# default.json from this tree, the SvarogLab preset it extends fetched from GitHub, and the branches it would
# create are compared. The preset sits in the fixture, as in a real repository: given as Renovate's own config
# file, the rules of the presets it extends would apply after its own.
set -uo pipefail
. "$(dirname "$0")/lib.sh"
preset=$(realpath "$(dirname "$0")/../default.json")
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# branches <fixture dir>: the branch names Renovate would create there, sorted, one per line. Every fixture has
# an update to offer, so a Renovate that does not run or finds nothing - its github.com lookups go unanswered
# without a token - fails here with its log rather than reading as a fixture with no branches.
branches() {
  local log="$tmp/renovate.log"
  if ! (cd "$1" && LOG_LEVEL=debug LOG_FORMAT=json RENOVATE_CONFIG_FILE="$tmp/config.json" \
    RENOVATE_GITHUB_COM_TOKEN="${GITHUB_COM_TOKEN:-${GITHUB_TOKEN:-}}" \
    npx --yes renovate@44 --platform=local --dry-run=lookup >"$log" 2>&1); then
    echo "renovate did not run:" >&2
    tail -n 20 "$log" >&2
    return 1
  fi
  local found
  found=$(jq -rR 'fromjson? | select(.branch?) | .branch' "$log" | sort -u)
  if [ -z "$found" ]; then
    echo "renovate found no update; is GITHUB_COM_TOKEN set?" >&2
    jq -rR 'fromjson? | select(.level >= 40) | .msg' "$log" | tail -n 20 >&2
    return 1
  fi
  echo "$found"
}

echo '{"onboarding": false, "requireConfig": "required"}' >"$tmp/config.json"

# sliplib's crates come from one workspace at one tag; moved one at a time, two copies of a crate meet in one
# build and their types no longer match.
scratch_repo "$tmp/sliplib"
cat >"$tmp/sliplib/Cargo.toml" <<'EOF'
[package]
name = "fixture"
version = "0.1.0"
edition = "2024"

[dependencies]
sliplib-net = { git = "https://github.com/slipmesh/sliplib", tag = "v0.11.0" }
sliplib-yaml = { git = "https://github.com/slipmesh/sliplib", tag = "v0.11.0" }
EOF
cp "$preset" "$tmp/sliplib/renovate.json"
git -C "$tmp/sliplib" add Cargo.toml renovate.json && git -C "$tmp/sliplib" commit -qm fixture
got=$(branches "$tmp/sliplib") || { echo "FAIL sliplib crates share one branch: no result"; exit 1; }
check "sliplib crates share one branch" "renovate/sliplib" "$(paste -sd' ' <<<"$got")"

# The shared workflows, this repository's and SvarogLab's alike, are called by tags that move by hand;
# Renovate offers no update to them, and still offers the rest.
scratch_repo "$tmp/workflows"
mkdir -p "$tmp/workflows/.github/workflows"
cat >"$tmp/workflows/.github/workflows/ci.yml" <<'EOF2'
on: push
jobs:
  slipmesh:
    uses: slipmesh/.github/.github/workflows/rust.yml@v4.0.0
  svaroglab:
    uses: SvarogLab/.github/.github/workflows/rust.yml@v3.1
  checkout:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v5.0.0
EOF2
cp "$preset" "$tmp/workflows/renovate.json"
git -C "$tmp/workflows" add .github renovate.json && git -C "$tmp/workflows" commit -qm fixture
branches "$tmp/workflows" >/dev/null || { echo "FAIL the shared workflows keep their tags: no result"; exit 1; }
updated=$(jq -rR 'fromjson? | select(.msg == "packageFiles with updates") | .config["github-actions"][]?.deps[]
  | select((.updates // []) | length > 0) | .depName' "$tmp/renovate.log" | sort -u | paste -sd' ')
check "the shared workflows keep their tags" "actions/checkout" "$updated"

exit $fail
