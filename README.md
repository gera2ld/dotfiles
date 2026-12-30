# Gerald's Dotfiles

Managed with [chezmoi](https://www.chezmoi.io/).

## Usage

```bash
$ chezmoi init --apply gera2ld
```

## Rime

`chezmoi apply` ignores `.sets`, so the Rime config is only applied by hand. Overrides live in `.sets/rime/<set>`.

The Rime folder is `~/Library/Rime` on macOS. On Linux, export `RIME_DIR` first, e.g. `~/.local/share/fcitx5/rime` or `~/.config/ibus/rime`.

```bash
$ cd "$(chezmoi source-path)/.sets/rime"
$ ./install.sh              # install or update rime-ice
$ ./chezmoi.sh flypy diff   # preview a set
$ ./chezmoi.sh flypy apply  # apply a set
```

Then redeploy Rime. On macOS:

```bash
$ "/Library/Input Methods/Squirrel.app/Contents/MacOS/Squirrel" --reload
```

Switching sets doesn't delete files that only the previous set had.

To generate a set for another schema, move the `*.custom.yaml` files out of `~/Library/Rime` first, because the recipes add to existing files instead of replacing them. Then run these in the plum folder and copy the new `*.custom.yaml` files into `.sets/rime/<set>`:

```bash
$ schema=double_pinyin_flypy
$ rime_dir=~/Library/Rime bash rime-install iDvel/rime-ice:others/recipes/config:schema=$schema
$ rime_dir=~/Library/Rime bash rime-install iDvel/rime-ice:others/recipes/grammar:schema=$schema
```
