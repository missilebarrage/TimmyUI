#!/usr/bin/env bash
# Fails if anything that gets published (the addon folder, docs, scripts, tests and the
# repository's top-level files) holds text from the private denylist (names, account names,
# machine paths) or an absolute local path.
set -euo pipefail
cd "$(dirname "$0")/.."
targets=(TimmyUI docs scripts tests tools .github README.md CHANGELOG.md LICENSE THIRD_PARTY_NOTICES .pkgmeta .luacheckrc)
status=0
if [ -s .tools/privacy-denylist.txt ]; then
	if grep -rniI -F -f .tools/privacy-denylist.txt "${targets[@]}"; then
		echo "private text found" >&2
		status=1
	fi
fi
if grep -rnI -E '(/home/|/mnt/c/|C:\\Users|\\Users\\)' "${targets[@]}" --exclude=check-dist.sh --exclude-dir=__pycache__; then
	echo "local path found" >&2
	status=1
fi
[ "$status" -eq 0 ] && echo "privacy check: clean"
exit "$status"
