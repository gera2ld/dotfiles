if [ "$TERM" = "xterm-kitty" ]; then
  alias ssh="kitten ssh"
fi

function ssht() {
  if [ $# -eq 0 ]; then
    ssh
    return
  fi
  ssh "$@" -t 'tmux -u2 new -As0'
}
