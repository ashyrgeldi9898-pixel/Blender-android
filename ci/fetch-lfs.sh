#!/usr/bin/env bash
# Get data files and precompiled libraries, which Blender hosts on its own server.
# Usage: fetch-lfs.sh <source directory> data|data:<path>|<library directory name>
set -euo pipefail
cd "$1"
what="$2"

# The content is public, but the server asks for credentials: empty ones are accepted.
empty_credentials='!f() { echo username=; echo password=; }; f'

retry() {
  for delay in 10 30 60 0; do
    "$@" && return 0
    [ "$delay" = 0 ] && return 1
    sleep "$delay"
  done
}

if [[ "$what" = data* ]]; then
  git config --local credential.https://projects.blender.org.helper "$empty_credentials"
  git config --local lfs.url https://projects.blender.org/blender/blender.git/info/lfs
  git lfs install --local
  if [[ "$what" = data:* ]]; then
    retry git lfs pull --include "${what#data:}"
  else
    retry git lfs pull
    # A second copy of every file.
    rm -rf .git/lfs/objects
  fi
else
  commit="$(git rev-parse "HEAD:lib/$what")"
  url="https://projects.blender.org/blender/lib-$what.git"
  rm -rf "lib/$what"
  git init -q "lib/$what"
  cd "lib/$what"
  git remote add origin "$url"
  git config --local credential.https://projects.blender.org.helper "$empty_credentials"
  git lfs install --local
  GIT_LFS_SKIP_SMUDGE=1 retry git fetch -q --depth 1 origin "$commit"
  GIT_LFS_SKIP_SMUDGE=1 git -c advice.detachedHead=false checkout -q FETCH_HEAD
  retry git lfs pull
  rm -rf .git
fi
