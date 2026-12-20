#!/usr/bin/env bash
# Exercise the workflow's decision against real pull request histories.
set -eu
workflow="$(git rev-parse --show-toplevel)/.github/workflows/pr-changes.yml"
export RUNNER_TEMP="$(mktemp -d)"
trap 'rm -rf "$RUNNER_TEMP"' EXIT
cd "$RUNNER_TEMP"
export GITHUB_OUTPUT="$PWD/output" GITHUB_EVENT_NAME=pull_request
ruby -ryaml -e 'puts YAML.load_file(ARGV.first).fetch("jobs").fetch("changes").fetch("steps").last.fetch("run")' "$workflow" > decision
git init -q
mkdir src docs
echo original > src/example.ts
git add src
git -c user.name=test -c user.email=test@example.org commit -qm base
export BASE="$(git rev-parse HEAD)"
check() {
  git -c user.name=test -c user.email=test@example.org commit -qm change
  export HEAD="$(git rev-parse HEAD)"
  : > "$GITHUB_OUTPUT"
  bash -eo pipefail decision
  grep -Fx "needs-tests=$1" "$GITHUB_OUTPUT"
  git reset --hard -q "$BASE"
}

touch README.md .all-contributorsrc
git add README.md .all-contributorsrc
check false
touch README.md
echo changed >> src/example.ts
git add README.md src
check true
mkdir -p .github/workflows
touch .github/workflows/example.yml
git add .github
check true
git mv src/example.ts docs/example.md
check true
export HEAD=invalid
if bash -eo pipefail decision 2>/dev/null; then exit 1; fi
for GITHUB_EVENT_NAME in push workflow_dispatch; do
  : > "$GITHUB_OUTPUT"
  bash -eo pipefail decision
  grep -Fx 'needs-tests=true' "$GITHUB_OUTPUT"
done
