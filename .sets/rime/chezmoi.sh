#!/bin/bash
# Run chezmoi with a set of Rime overrides and the Rime user folder.
# Usage: chezmoi.sh <set> <chezmoi command>, e.g. chezmoi.sh flypy apply

set -euo pipefail

root="$(cd "$(dirname "$0")" && pwd)"

if [ $# -lt 2 ] || [ ! -d "$root/$1" ]; then
  echo "Usage: chezmoi.sh <set> <apply|diff|status|...>" >&2
  echo "Available sets:" >&2
  (cd "$root" && printf '  %s\n' */ | tr -d /) >&2
  exit 1
fi

. "$root/common.sh"

source_dir="$root/$1"
shift

# Separate state, or chezmoi warns that the main config template has changed
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/rime-sets"
mkdir -p "$state_dir"

chezmoi -S "$source_dir" -D "$rime_dir" --persistent-state "$state_dir/state.boltdb" "$@"
