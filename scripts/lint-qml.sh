#!/usr/bin/env bash
# qmllint exits 0 even when it prints import warnings, so treat any output as
# a failure. Install the QML modules listed in README.md to keep it quiet.
set -euo pipefail

status=0
output=$(find qml -name '*.qml' -print0 | xargs -0 qmllint 2>&1) || status=$?

if [[ -n "$output" ]]; then
    printf '%s\n' "$output"
fi
if (( status != 0 )); then
    exit "$status"
fi
if [[ -n "$output" ]]; then
    echo "qmllint reported warnings; see README.md for the QML modules to install." >&2
    exit 1
fi
