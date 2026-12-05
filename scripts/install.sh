#!/usr/bin/env bash
# Copies the addon into every AddOns folder listed in .tools/addons-path (git-ignored, one
# path per line) with the version from CHANGELOG.md plus "-dev", and checks every file
# arrived intact. A new addon folder needs a full game restart; later changes need /reload.
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/check-dist.sh
version="$(grep -m1 -oE '^## \[[0-9]+\.[0-9]+\.[0-9]+[^]]*\]' CHANGELOG.md | tr -d '#[] ')-dev"
stage=".tools/stage/TimmyUI"
rm -rf .tools/stage
mkdir -p "$stage"
cp -r TimmyUI/. "$stage/"
sed -i "s/@project-version@/$version/" "$stage/TimmyUI.toc"
( cd "$stage" && find . -type f -print0 | sort -z | xargs -0 sha256sum ) > .tools/stage/sums
while IFS= read -r dest || [ -n "$dest" ]; do
	[ -z "$dest" ] && continue
	target="$dest/TimmyUI"
	mkdir -p "$target"
	cp -r "$stage/." "$target/"
	if diff -q .tools/stage/sums <( cd "$target" && find . -type f -print0 | sort -z | xargs -0 sha256sum ) > /dev/null; then
		echo "installed $(wc -l < .tools/stage/sums) files ($version) to $target"
	else
		echo "files differ in $target (left-over files or a failed copy):" >&2
		diff .tools/stage/sums <( cd "$target" && find . -type f -print0 | sort -z | xargs -0 sha256sum ) >&2 || true
		exit 1
	fi
done < .tools/addons-path
rm -rf .tools/stage
