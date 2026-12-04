#!/usr/bin/env bash
# Install the Recipe Slot Manager macOS app from a GitHub Release into
# /Applications. Without an argument it takes the newest recipe-v* release.
#
#   Project/recipe-slot-manager/tool/install-macos.sh            # newest
#   Project/recipe-slot-manager/tool/install-macos.sh recipe-v1.0.1
#
# The app is ad-hoc signed and not notarized, so macOS blocks it when a
# browser downloads it ("Apple could not verify..."). Files that gh writes
# carry no quarantine flag, so Gatekeeper does not stop the app installed here.
set -euo pipefail

repo="supsup-hae/playground"
app_name="recipe_slot_manager.app"
dest="/Applications/$app_name"

if ! command -v gh > /dev/null; then
  echo "gh 가 없습니다. 먼저 설치하고 로그인하세요: brew install gh && gh auth login" >&2
  exit 1
fi

tag="${1:-}"
if [ -z "$tag" ]; then
  tag="$(gh api "repos/$repo/releases?per_page=100" --jq '
    [.[] | select(.draft | not) | .tag_name
     | select(test("^recipe-v[0-9]+\\.[0-9]+\\.[0-9]+$"))]
    | sort_by(ltrimstr("recipe-v") | split(".") | map(tonumber))
    | last // empty')"
fi
if [ -z "$tag" ]; then
  echo "recipe-v 로 시작하는 릴리스를 찾지 못했습니다." >&2
  exit 1
fi
echo "릴리스: $tag"

work="$(mktemp -d)"
mnt="$work/mnt"
cleanup() {
  hdiutil detach "$mnt" -quiet 2> /dev/null || true
  rm -rf "$work"
}
trap cleanup EXIT

gh release download "$tag" --repo "$repo" --dir "$work" \
  --pattern '*-macos.dmg' --pattern '*-macos.dmg.sha256'
(cd "$work" && shasum -a 256 -c ./*-macos.dmg.sha256)

dmg="$(ls "$work"/*-macos.dmg)"
mkdir -p "$mnt"
hdiutil attach "$dmg" -nobrowse -readonly -quiet -mountpoint "$mnt"

if pgrep -xq "${app_name%.app}"; then
  echo "앱이 켜져 있습니다. 끄고 다시 실행하세요." >&2
  exit 1
fi

rm -rf "$dest"
ditto "$mnt/$app_name" "$dest"
# Belt and braces: drop the flag if anything added it.
xattr -dr com.apple.quarantine "$dest" 2> /dev/null || true

echo "설치했습니다: $dest"
open "$dest"
