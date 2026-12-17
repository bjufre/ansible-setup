# Installed by `brew bundle` from bin/setup. Fully-qualified names auto-tap.
# Runtimes (node, pnpm, go, ruby, elixir) live in mise, not here.

# ── Shell / CLI essentials ────────────────────────────
brew "bat"
brew "coreutils"
brew "eza"
brew "fd"
brew "fzf"
brew "gnu-sed"
brew "ripgrep"
brew "starship"
brew "wget"
brew "yq"
brew "jq"                   # dotsync
brew "zoxide"
brew "just"
brew "terminal-notifier"
brew "dockutil"             # roles/dock
brew "xorriso"              # setup devbox-usb (installer ISO with config)
brew "rsync"                # bin/move-project, bin/pi-sessions (>= 3.2; macOS ships openrsync)
brew "mas"                  # Mac App Store installs below

# ── Git / review ──────────────────────────────────────
brew "gh"
brew "git-delta"
brew "difftastic"
brew "lazygit"
brew "hunk"
brew "worktrunk"            # provides `wt`
brew "gnupg"
brew "pinentry-mac"

# ── System monitors / disk ────────────────────────────
brew "btop"
brew "procs"
brew "dust"
brew "mole"

# ── Dev tooling ───────────────────────────────────────
brew "ast-grep"
brew "shellcheck"
brew "ruff"
brew "tree-sitter-cli"
brew "hyperfine"
brew "scc"
brew "agent-browser"
brew "cmake"
brew "overmind"
brew "caddy"

# ── Languages ─────────────────────────────────────────
brew "erlang"               # needed by mise elixir and gleam
brew "gleam"
brew "python"               # tracks latest python3
brew "libyaml"              # mise ruby build (psych)
brew "bun"                  # global packages (pi) land in ~/.bun/bin
brew "bob"                  # neovim version manager

# ── Services ──────────────────────────────────────────
brew "redis"

# ── Cloud / infra ─────────────────────────────────────
brew "awscli"
brew "flyctl"

# ── Media ─────────────────────────────────────────────
brew "ffmpeg"
brew "imagemagick"
brew "yt-dlp"

# ── Bootstrap ─────────────────────────────────────────
brew "ansible"

# ── Apps ──────────────────────────────────────────────
cask "1password"
cask "1password-cli"
cask "arc"
cask "zen"
cask "google-chrome"
cask "claude"
cask "chatgpt"
cask "ghostty"
cask "orbstack"
cask "cleanshot"
cask "abue-ammar/tinycast/tinycast"
cask "obsidian"
cask "notion"
cask "opencode-desktop"
cask "slack"
cask "spotify"
cask "zoom"
cask "whatsapp"
cask "tableplus"
cask "postgres-app"
cask "mongodb-compass"
cask "google-drive"
cask "autofirma"            # cert imported from 1Password by roles/autofirma

# ── Tailscale: one variant per Mac (HOMEBREW_SETUP_TAILSCALE, set by bin/setup;
# Homebrew drops env vars that don't start with HOMEBREW_) ──
#   daemon:     remote Macs; open-source tailscaled as a LaunchDaemon (roles/
#               remote_mac), up after `fdesetup authrestart` with no one logged in
#   appstore:   MDM Macs (Stark); the standalone app's system extension is
#               blocked there (OSSystemExtension error 10). Needs App Store sign-in.
#   standalone: everything else; Tailscale's recommended app
case ENV.fetch("HOMEBREW_SETUP_TAILSCALE", "standalone")
when "daemon" then brew "tailscale"
when "appstore" then mas "Tailscale", id: 1475387142
else cask "tailscale-app"
end
