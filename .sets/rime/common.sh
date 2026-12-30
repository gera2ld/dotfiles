# Sets rime_dir to the Rime user folder. Sourced by install.sh and chezmoi.sh.

rime_dir="${RIME_DIR:-}"
if [ -z "$rime_dir" ]; then
  if [ "$(uname)" != Darwin ]; then
    echo "Set RIME_DIR to your Rime user folder, e.g. ~/.local/share/fcitx5/rime or ~/.config/ibus/rime" >&2
    exit 1
  fi
  rime_dir="$HOME/Library/Rime"
fi
