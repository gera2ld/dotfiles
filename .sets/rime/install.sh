#!/bin/bash
# Install or update rime-ice and the wanxiang grammar in the Rime user folder:
# ~/Library/Rime on macOS. Elsewhere it depends on the frontend, so set RIME_DIR.
# Run by hand, then apply a set with `chezmoi.sh <set> apply`: a set's overrides win.
#
# The rime-ice `config` and `grammar` recipes are left out on purpose: they are
# tied to one schema and edit the *.custom.yaml files that the sets own. Use them
# to generate a new set, see README.md.

set -euo pipefail

. "$(dirname "$0")/common.sh"
plum_dir="${PLUM_DIR:-$HOME/Projects/plum}"
grammar="wanxiang-lts-zh-hans.gram"

if [ ! -d "$plum_dir" ]; then
  git clone --depth 1 https://github.com/rime/plum.git "$plum_dir"
fi

mkdir -p "$rime_dir"
(
  cd "$plum_dir"
  rime_dir="$rime_dir" bash rime-install iDvel/rime-ice
)

# About 400 MB, so only downloaded when missing. Delete it to get a newer one.
if [ ! -f "$rime_dir/$grammar" ]; then
  curl -fL -o "$rime_dir/$grammar.part" \
    "https://github.com/amzxyz/RIME-LMDG/releases/download/LTS/$grammar"
  mv "$rime_dir/$grammar.part" "$rime_dir/$grammar"
fi

echo "Done. Next: $(dirname "$0")/chezmoi.sh <set> apply"
