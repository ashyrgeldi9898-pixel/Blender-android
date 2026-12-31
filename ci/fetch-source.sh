#!/usr/bin/env bash
# Get the source of the port at the pinned commit, without history, and apply the patches.
# Usage: fetch-source.sh <directory>
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
source "$root/ci/versions.env"
dir="$1"

export GIT_LFS_SKIP_SMUDGE=1
git init -q "$dir"
cd "$dir"
git remote add origin "$BASE_REPOSITORY"
git fetch -q --depth 1 origin "$BASE_COMMIT"
git -c advice.detachedHead=false checkout -q FETCH_HEAD
git config user.name "Blender Android build"
git config user.email "noreply@anthropic.com"
git am -q "$root"/patches/*.patch
git log --oneline -n 10
