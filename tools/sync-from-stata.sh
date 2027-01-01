#!/bin/sh
# Copies what the R package shares with the Stata package: the C++ readers of answers and the saved answers of the tests.
#   sh tools/sync-from-stata.sh          copy
#   sh tools/sync-from-stata.sh --check  fail if a copy differs
set -eu
cd "$(dirname "$0")/.."
src=stata/native/posts
tmp=$(mktemp -d)
mkdir -p "$tmp/src/include/tx" "$tmp/data"
cp $src/convert.cpp $src/mapped.cpp $src/records.cpp $src/social.cpp $src/utf8.cpp "$tmp/src/"
cp $src/posts.hpp "$tmp/src/include/"
cp $src/include/tx/*.hpp "$tmp/src/include/tx/"
# CRAN does not accept pragmas that switch the float-equal warning off: those lines are left out of the R copy
grep -vE '^[[:space:]]*#[[:space:]]*pragma[[:space:]]+(GCC|clang)[[:space:]]+diagnostic[[:space:]]+ignored[[:space:]]+"-Wfloat-equal"' \
  stata/native/third_party/nlohmann/json.hpp > "$tmp/src/include/json.hpp"
cp -R stata/tests/data "$tmp/data/further"
cp -R stata/tests/fixtures "$tmp/data/social"
if [ "${1:-}" = "--check" ]; then
  bad=0
  (cd "$tmp/src" && find . -type f) | while read -r f; do cmp -s "$tmp/src/$f" "r/src/$f" || echo "differs: r/src/$f"; done > "$tmp/diff"
  diff -r "$tmp/data" r/tests/testthat/data >> "$tmp/diff" || bad=1
  cat "$tmp/diff"
  [ -s "$tmp/diff" ] && bad=1
  rm -rf "$tmp"
  [ $bad = 0 ] || { echo "run: sh tools/sync-from-stata.sh"; exit 1; }
else
  mkdir -p r/src/include/tx r/tests/testthat
  cp -R "$tmp/src/." r/src/
  rm -rf r/tests/testthat/data
  cp -R "$tmp/data" r/tests/testthat/data
  rm -rf "$tmp"
fi
