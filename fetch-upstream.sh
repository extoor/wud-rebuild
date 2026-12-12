#!/bin/sh
# Fetches the upstream sources of upstream.env into ./src (git-ignored) and checks the pinned commit.
# Usage: ./fetch-upstream.sh
set -eu
cd "$(dirname "$0")"
# shellcheck source=upstream.env
. ./upstream.env
case "$WUD_VERSION" in *[!0-9.]* | '') echo "bad WUD_VERSION '$WUD_VERSION'" >&2; exit 1 ;; esac
case "$WUD_COMMIT" in *[!0-9a-f]* | '') echo "bad WUD_COMMIT '$WUD_COMMIT'" >&2; exit 1 ;; esac
rm -rf src
git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$WUD_VERSION" https://github.com/getwud/wud.git src
got=$(git -C src rev-parse HEAD)
if [ "$got" != "$WUD_COMMIT" ]; then
  echo "tag $WUD_VERSION is commit $got, expected $WUD_COMMIT (upstream.env)" >&2
  exit 1
fi
if ! cmp -s src/Dockerfile upstream/Dockerfile; then
  echo "upstream Dockerfile of $WUD_VERSION differs from upstream/Dockerfile: compare, port the change into" >&2
  echo "Dockerfile, then copy it: cp src/Dockerfile upstream/Dockerfile" >&2
  diff -u upstream/Dockerfile src/Dockerfile >&2 || true
  exit 1
fi
echo "upstream wud $WUD_VERSION ($WUD_COMMIT) in ./src"
