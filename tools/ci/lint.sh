#!/usr/bin/env bash
# Checks .github/workflows with actionlint: names of jobs, steps and outputs, expressions, events. What is wrong there else shows only once the workflow runs, and in publish.yml that is after the merge.
# And every action has a fixed version: the SHA of its commit, for whoever owns it can move a tag.
set -euo pipefail; cd "$(dirname "$0")/../.."; A=$(tools/ci/tool.sh actionlint); "$A" -shellcheck= -pyflakes=
! grep -nE 'uses: ' .github/workflows/*.yml | grep -vE 'uses: (\./|[^@ ]+@[0-9a-f]{40} +# v[0-9])' || { echo "Name these actions by the SHA of a commit, with its version behind it: uses: owner/name@SHA # v1.2.3"; exit 1; }
echo "workflows ok"
