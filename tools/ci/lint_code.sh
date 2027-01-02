#!/usr/bin/env bash
# Finds mistakes in all Python (ruff, rules in ruff.toml) and shell scripts (ShellCheck, from warnings on). Clippy for Rust runs with its tests, GDScript warnings are errors in project.godot.
set -euo pipefail; cd "$(dirname "$0")/../.."; RUFF=$(tools/ci/tool.sh ruff); SC=$(tools/ci/tool.sh shellcheck); R=0
"$RUFF" check --no-cache --quiet || R=1
git ls-files -z '*.sh' | xargs -0 "$SC" -S warning || R=1
[ $R = 0 ] && echo "python and shell ok"; exit $R
