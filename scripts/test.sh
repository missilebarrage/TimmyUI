#!/usr/bin/env bash
# Runs the offline tests (fake game clients), the data tools' Python tests and the lint.
# A filter runs only the matching Lua tests of both suites: scripts/test.sh "loot rolls"
set -euo pipefail
cd "$(dirname "$0")/.."
./.tools/bin/lua tests/run.lua "$@"
echo "Professions tests:"
TZ=UTC ./.tools/bin/lua tests/craft/run.lua "$@"
if [[ $# -eq 0 ]]; then
	echo "Data tool tests:"
	(cd tools && python3 -I -m unittest discover -s tests -t . -q)
fi
./.tools/bin/luacheck --no-color -q TimmyUI tests tools
