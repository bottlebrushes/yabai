#!/usr/bin/env bash
# Release the bottlebrushes fork of yabai:
#   1. merge the latest upstream master into master (stops on conflicts),
#   2. build yabai.app and sign it with the local code-signing identity,
#   3. publish v<upstream version>-bb.<n> on github.com/bottlebrushes/yabai,
#   4. point the Homebrew formula in bottlebrushes/formulae at it.
#
# macOS files the Accessibility approval of an app under its bundle identifier
# and signing identity, so it stays valid across upgrades. A bare binary's is
# filed under its path, which changes with every Homebrew version.
#
# Usage: scripts/release-fork.sh [--no-sync]
#   SIGN_IDENTITY overrides the identity (default "Daniel Local Code Signing").
set -euo pipefail

FORK_REPO="bottlebrushes/yabai"
TAP="bottlebrushes/formulae"
SIGN_IDENTITY="${SIGN_IDENTITY:-Daniel Local Code Signing}"

cd "$(dirname "$0")/.."
git diff --quiet && git diff --cached --quiet || { echo "working tree is not clean" >&2; exit 1; }
git checkout -q master

if [[ "${1:-}" != "--no-sync" ]]; then
    git fetch -q upstream
    git merge --no-edit upstream/master
fi
git push -q origin master
git fetch -q --tags origin

head_sha=$(git rev-parse HEAD)
last_tag=$(gh release list -R "$FORK_REPO" --limit 1 --json tagName --jq '.[0].tagName // ""')
if [[ -n "$last_tag" ]] && [[ "$(git rev-parse "$last_tag^{commit}" 2>/dev/null || true)" == "$head_sha" ]]; then
    echo "master is already released as $last_tag"
    exit 0
fi

make app SIGN_IDENTITY="$SIGN_IDENTITY"
codesign --verify --strict bin/yabai.app

version=$(bin/yabai.app/Contents/MacOS/yabai --version | sed 's/^yabai-v//')
n=$(gh release list -R "$FORK_REPO" --limit 100 --json tagName \
    --jq "[.[] | select(.tagName | startswith(\"v$version-bb.\"))] | length")
tag="v$version-bb.$((n + 1))"
tarball="bin/yabai-$tag.tar.gz"

rm -rf archive && mkdir archive
cp -r bin doc examples archive/
rm -f archive/bin/*.tar.gz
# Without COPYFILE_DISABLE, tar adds ._ files, which break the app's signature
# when anything but macOS's own tar unpacks them.
COPYFILE_DISABLE=1 tar -czf "$tarball" archive
rm -rf archive
sha=$(shasum -a 256 "$tarball" | cut -d ' ' -f 1)

git tag -a "$tag" -m "$tag" "$head_sha"
git push -q origin "$tag"
gh release create "$tag" "$tarball" -R "$FORK_REPO" --title "$tag" --verify-tag \
    --notes "yabai $version from upstream ($(git rev-parse --short upstream/master)) with the bottlebrushes patches listed in FORK.md. Signed with \"$SIGN_IDENTITY\"."

formula="$(brew --repo "$TAP")/Formula/yabai.rb"
sed -i '' -E \
    -e "s|^  url \".*\"|  url \"https://github.com/$FORK_REPO/releases/download/$tag/yabai-$tag.tar.gz\"|" \
    -e "s|^  version \".*\"|  version \"${tag#v}\"|" \
    -e "s|^  sha256 \".*\"|  sha256 \"$sha\"|" \
    "$formula"
git -C "$(brew --repo "$TAP")" commit -q -m "yabai ${tag#v}" -- Formula/yabai.rb
git -C "$(brew --repo "$TAP")" push -q
# Stop and start rather than --restart-service: a loaded service only accepts the
# signature it was loaded with, so macOS kills the new binary's first launch.
echo "released $tag; run: brew upgrade $TAP/yabai && yabai --stop-service && yabai --start-service"
