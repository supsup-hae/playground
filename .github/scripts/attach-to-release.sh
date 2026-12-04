#!/usr/bin/env bash
# Attach files to the GitHub Release of $GITHUB_REF_NAME, creating it if needed.
# The Android and macOS jobs run at the same time, so either may create it.
set -euo pipefail

repo="$GITHUB_REPOSITORY"
tag="$GITHUB_REF_NAME"

if gh release upload "$tag" "$@" --clobber --repo "$repo" 2>/dev/null; then
  exit 0
fi
if gh release create "$tag" "$@" --repo "$repo" --title "$tag" --generate-notes --verify-tag; then
  exit 0
fi
# The other job created the release in the meantime.
gh release upload "$tag" "$@" --clobber --repo "$repo"
