#!/usr/bin/env bash
# First run on a fresh Mac:
#   curl -fsSL https://raw.githubusercontent.com/bjufre/ansible-setup/main/bootstrap.sh | bash
# Installs Command Line Tools + Homebrew, clones this repo, links `setup` into
# ~/.local/bin and hands over to it. Safe to re-run.
set -euo pipefail

REPO_URL="https://github.com/bjufre/ansible-setup.git"
DEST="$HOME/code/ansible-setup"

say() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

# Homebrew's installer needs cached sudo credentials. sudo reads from /dev/tty,
# so this works even though stdin is the curl pipe.
say "sudo password (for Homebrew)"
sudo -v

if ! xcode-select -p >/dev/null 2>&1; then
  say "Installing Command Line Tools — finish the dialog that just opened"
  xcode-select --install
  until xcode-select -p >/dev/null 2>&1; do sleep 5; done
fi

if [[ ! -x /opt/homebrew/bin/brew ]]; then
  say "Installing Homebrew"
  NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
eval "$(/opt/homebrew/bin/brew shellenv)"

if [[ -d "$DEST/.git" ]]; then
  say "Updating $DEST"
  git -C "$DEST" pull --ff-only
else
  say "Cloning $REPO_URL → $DEST"
  mkdir -p "$(dirname "$DEST")"
  git clone "$REPO_URL" "$DEST"
fi

mkdir -p "$HOME/.local/bin"
ln -sf "$DEST/bin/setup" "$HOME/.local/bin/setup"

say "Handing over to setup"
exec "$DEST/bin/setup" "$@" </dev/tty
