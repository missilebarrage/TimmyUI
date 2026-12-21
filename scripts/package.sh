#!/usr/bin/env bash
# Builds GreyTools-<version>.zip (the folder in it is TimmyUI) for a manual install. Releases are packaged by the
# BigWigs packager (see .pkgmeta and .github/workflows/release.yml).
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
version="${1:-$(git describe --tags --always 2>/dev/null || echo dev)}"
staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
cp -r TimmyUI "$staging/TimmyUI"
sed -i "s/@project-version@/$version/" "$staging/TimmyUI/TimmyUI.toc"
output="$ROOT/GreyTools-$version.zip"
rm -f "$output"
(cd "$staging" && python3 -m zipfile -c "$output" TimmyUI)
echo "Built $output"
