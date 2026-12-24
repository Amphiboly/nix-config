#!/usr/bin/env nix-shell
#!nix-shell -i bash -p nix-prefetch-github jq curl
# shellcheck shell=bash

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

prefetch=$(nix-prefetch-github contextgarden context ${1:+--rev "$1"})
rev=$(jq -r .rev <<<"$prefetch")
hash=$(jq -r .hash <<<"$prefetch")

raw="https://raw.githubusercontent.com/contextgarden/context/$rev"

version=$(curl -fsSL "$raw/tex/context/base/mkxl/context.mkxl" \
  | sed -nE 's/.*\\edef\\contextversion\{([0-9.]+) ([0-9]+):([0-9]+)\}.*/\1-\2.\3/p')
luametatexVersion=$(curl -fsSL "$raw/source/luametatex/source/luametatex.h" \
  | sed -nE 's/^# *define luametatex_version_string +"([^"]+)".*/\1/p')

[[ -n $version && -n $luametatexVersion ]] || { echo "could not read the versions at $rev" >&2; exit 1; }

old=$(jq -r .version context.json)

jq -n --arg version "$version" --arg luametatexVersion "$luametatexVersion" \
  --arg rev "$rev" --arg hash "$hash" \
  '{ $version, $luametatexVersion, $rev, $hash }' > context.json

echo "context: $old -> $version (luametatex $luametatexVersion)"
