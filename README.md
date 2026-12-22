# ansible-setup

Sets up a fresh Mac the way I like it. You can re-run it at any time: steps that are already done are skipped.

## New Mac

```sh
curl -fsSL https://raw.githubusercontent.com/bjufre/ansible-setup/main/bootstrap.sh | bash
```

1. `bootstrap.sh` installs the Command Line Tools and Homebrew, clones this repo to `~/code/ansible-setup`, and links `setup` into `~/.local/bin`.
2. `setup` then:
   - runs `brew bundle`
   - waits for 1Password: sign in, then in Settings → Developer turn on **SSH agent** and **CLI integration**
   - runs `gh auth login`
   - runs the playbook
3. Log out and back in so the keyboard input source takes effect.

## Afterwards

```sh
setup                          # re-sync everything
setup --no-brew                # skip brew bundle
setup --tags keyboard,macos    # only some roles
setup tinycast-export          # snapshot Tinycast settings into ~/.config/tinycast, then commit them in ~/.config
setup rex-export               # snapshot Rex themes/font/appearance into ~/.config/rex/app, then commit
```

## Moving a project and its sessions (cutover)

Both commands copy to a machine with the **same home path** (`cdog`: `/Users/bj`), so nothing is rewritten. Both refuse once the target's live marker exists, meaning sessions already run there.

```sh
setup move-project coursedog bj@cdog [--dry-run]   # pre-seed (source may be live)
setup move-project coursedog bj@cdog --delta       # after the freeze: exact catch-up
setup move-project coursedog bj@cdog --verify      # refs, stash reflog, worktrees, plain paths

setup pi-sessions --manifest crew-a.json,crew-b.json bj@cdog [--dry-run|--delta|--verify]
setup pi-sessions --ids ids.txt bj@cdog            # ids or session file paths, one per line
```

- **move-project** (`config.yml` → `move_projects`): each repo's `.bare` git store is copied 1:1, except its `worktrees/` admin folder. Every worktree is rebuilt on the target at the same path, the first one first, then the repo's hook installs dependencies natively. Uncommitted work travels as patches plus a tar. The delta removes worktrees the source no longer has, resets the rest to the source's commit, and reinstalls only where `pnpm-lock.yaml` changed.
- **pi-sessions --manifest/--ids**: copies the exact sessions plus their parent chain, subagents, claude-agent records and Claude transcripts. `trust.json` and MCP approvals are merged. Receipts record what arrived, so a later copy stops if a session already ran on the target.

## Remote VMs (profiles)

```sh
setup vm stark-vm <user>@<host>      # devbox.yml + profiles/stark-vm.yml
```

A profile switches parts of `devbox.yml` for machines that someone else administers. For `stark-vm`:
- **No forwarding:** your 1Password agent and the Mac's GitHub token stay off the VM. Its admins have root, so either would be usable by them while you're connected.
- **Own SSH key:** generated on the VM and added to your GitHub account (login and signing) as `stark-vm`. Revoke it there on its own.
- **No Docker; Node, pnpm, Go and Ruby only:** elixir and erlang are skipped through mise's `disable_tools`.
- **No Tailscale:** Rex and SSH reach the VM over Stark's network. The profile can turn it on through Stark's Headscale (`devbox_tailscale`, `tailscale_login_server`).

For `cdog` (GitHub without ssh, by design):
- **Signing only:** cdog's key (`machine_key_kinds: [signing]`) is registered on GitHub as a signing key, never as a login key. `~/.gitconfig.local` signs with it (`gpg.ssh.program ssh-keygen`), so commits show Verified.
- **Git over HTTPS:** `/etc/gitconfig` rewrites `git@github.com:` and `ssh://git@github.com/` to HTTPS, and `git-credential-github-route` hands out the token for the repo's owner (roles/github_tokens). Every ssh URL keeps working.
- **So `ssh -T git@github.com` fails** with "Permission denied (publickey)", and that's expected. Registering the key for login would add a second account-wide credential. If a tool truly needs ssh, add a deploy key for that one repo.
- **The Coursedog token is a classic one** (`cdog-classic-token`, since 12-22): GitHub offers no Checks permission for fine-grained tokens, so `gh pr checks` failed. Unlike them it's account-wide: git only uses it for `coursedog/*`, but `gh` on cdog can reach every repo you can, the dotfiles included. Go back to a fine-grained token if GitHub adds that permission.

## pi sessions (one-time copy)

```sh
setup pi-sessions personal <user>@<new-mac>  # everything except Coursedog
setup pi-sessions all <user>@<new-mac>       # everything
setup pi-sessions coursedog bj@cdog          # Coursedog only
setup pi-sessions personal --dry-run         # list what an area would copy
```

Areas are `include`/`exclude` regexes on each session's working directory, in `config.yml` under `pi_session_areas`. Paths are rewritten whenever the target's home folder differs (e.g. `/Users/bj` → `/Users/<other>` or `/home/bj`). The target needs Remote Login on (macOS: System Settings → General → Sharing); the `ssh` role already authorizes your 1Password key there. Scratch sessions outside `$HOME` (`/tmp`, review sandboxes) are skipped, and existing files on the target are never overwritten. On a Linux target, folder names and session headers (`cwd`, `parentSession`) are rewritten, so `pi -r` lists the sessions under the same projects there.

## Remote Mac (lid closed, always on)

Macs listed in `config.yml` under `remote_macs` (today `bj-macbook`) get `roles/remote_mac`: `setup` asks for sudo there. The plan is in `docs/plans/remote-mac.md`; how every machine reaches every other (Tailscale policy, keys, Rex hosts) is in `docs/plans/rex-topology.md`.

Nothing on a remote Mac ever asks 1Password (nobody approves prompts there): ssh uses only disk keys (`Host *` has `IdentityAgent none`), git signs and pushes with disk and deploy keys, `setup` skips the 1Password check and the `fonts`/`autofirma` roles, and reads public keys from `~/.ssh`. A full `setup` there asks only for sudo. New ssh targets get a disk key through `devbox_access`, which prints the authorize command to run from sf-macbook.

What the role does:
- **Lid closed:** sleep is disabled only while on AC; a LaunchDaemon checks the power source every minute.
- **Idle on AC:** never sleeps; the display turns off after 10 minutes.
- **Updates:** downloaded automatically, but macOS updates never install or restart on their own.
- **Tailscale:** runs as the `tailscaled` LaunchDaemon instead of the app.

```sh
setup --no-brew --tags remote_mac   # apply (asks for sudo)
setup remote-mac check              # verify
setup mac-restart                   # install updates + restart without typing the FileVault password
```

By hand, once:
1. **Tailscale switch.** Two clients fight over the tunnel, so the role won't start `tailscaled` while the app is installed:
   1. Tailscale app → Log out → Quit.
   2. `brew uninstall --cask tailscale-app`
   3. In the admin console, delete the old node.
   4. `setup --no-brew --tags remote_mac`, then `sudo tailscale up --hostname=bj-macbook` and approve in the browser.
   5. The new node has a new 100.x address. Update any ACL that names the old address.
2. **Screen Sharing:** System Settings → General → Sharing. After `mac-restart`, nobody is logged in: from sf-macbook open `vnc://bj-macbook` (the Tailscale policy allows port 5900 from it), log in, then reopen the pi sessions with `rex-crew up` (see `docs/plans/rex-topology.md`, Reboots).
3. **Charge Limit 80%:** System Settings → Battery → Charging (macOS 26.4+).
4. **Wired network (USB-C Ethernet), not Wi-Fi.** With the lid closed the Wi-Fi antennas (in the hinge) are shielded: bj-macbook measured −72 dBm, 34 Mbit/s and 34–61 ms to a Mac on the same Wi-Fi (12-21), which made Rex from sf-macbook barely usable. macOS prefers the wired link on its own; Tailscale follows. Check with `ping` from another Mac (a few ms) or `system_profiler SPAirPortDataType` (Wi-Fi only).
5. **HDMI dummy plug, always connected.** With the lid closed and no display at all, WindowServer stalled and was killed, which logged out the session (12-16). The plug puts the Mac in Apple's clamshell mode.
6. **Screen lock off:** `sysadminctl -screenLock off -password -` (asks your login password). Otherwise the session locks as soon as the display turns off (lid closed), and computer use and VoiceOver can't drive it. ssh, Rex and git keep working either way. Trade-off: whoever holds the running Mac has an open session; FileVault still protects it powered off. **bj-macbook is MDM-managed (Rippling):** its screensaver profile re-enables the lock, so there it stays locked; unlock over Screen Sharing for GUI tasks. `remote-mac check` reports it as info.

After a crash, FileVault waits for the password at the Mac itself. Power cuts don't matter: the battery carries it.

## Devbox install (encrypted)

```sh
setup devbox-usb           # ~/.local/state/devbox-usb/devbox-install.iso (installer + config)
```

The ISO and `user-data` contain the disk passphrase. They live outside `~/Downloads`, which is privacy-protected and also blocks root `dd`. Delete them, and wipe the stick, after installing.

1. **BIOS:** turn **Secure Boot on** (the TPM unlock depends on it, and `disk_tpm` refuses without it); set restore-on-AC-loss to Power On.
2. **Flash one stick.** It erases the stick. Run it from your own terminal: background processes can't write to removable disks.
   ```sh
   diskutil list external physical                        # find the stick: /dev/diskN
   diskutil unmountDisk /dev/diskN
   sudo dd if=$HOME/.local/state/devbox-usb/devbox-install.iso of=/dev/rdiskN bs=4m
   diskutil eject /dev/diskN
   ```
3. Boot from the stick and choose "Try or Install Ubuntu Server". Answer **yes** to "Continue with autoinstall?". **Both NVMe disks are wiped.**
4. On first boot, type the disk passphrase once (1Password: `devbox disk`). It unlocks all three volumes.
5. In the Tailscale admin console, remove the old `devbox` node first, so the new one keeps the name. Then run `setup devbox-host bj@<lan-ip> -K` (sudo password: 1Password `devbox login`). `disk_tpm` enrolls the TPM, and from then on reboots need no passphrase.
6. Wipe the CIDATA stick: it contains the disk passphrase.

Layout:
- `nvme0n1`: EFI, `/boot`, LUKS2 root (80 GB), LUKS2 `srv_a`;
- `nvme1n1`: LUKS2 `srv_b`;
- `/srv` is a btrfs mirror (raid1) over `srv_a` and `srv_b`, and holds the Incus pool;
- no swap partition.

Unlock:
- `root`: TPM2, bound to PCR 7 (the Secure Boot state);
- `srv_a`/`srv_b`: key files on the encrypted root;
- recovery key: in 1Password, next to the passphrase.

If you change Secure Boot settings later, PCR 7 changes: the next boot asks for the passphrase. Re-run `setup devbox-host bj@devbox -K --tags disk` after wiping the TPM slot (`systemd-cryptenroll --wipe-slot=tpm2 <dev>`).

## Devbox (MS-A2, Ubuntu Server + Incus)

Run both from the Mac. Your 1Password SSH agent is forwarded to the devbox, so git and commit signing there use the Mac's key; no private key is copied to it.

```sh
setup devbox-host bj@devbox    # Incus host + reliability + creates and bootstraps the `cdog` container
setup devbox bj@cdog          # inside the container: dotfiles, CLI tools, runtimes, eagle, docker, dotsync
```

Each `devbox.yml` run first takes an Incus snapshot of the container (`ansible-<time>`, newest 5 kept): `incus snapshot restore cdog <name>` undoes a bad run. On the host, `devbox-sync` pulls dotfiles and eagle now in every running container and prints each one's dotsync status.

- `devbox-host.yml` (MS-A2): roles `incus_host`, `host_reliability`, `tailscale`, `incus_container`. Containers are listed in `config.yml` under `devbox_containers`. Each one gets nesting for docker, the mknod/setxattr intercepts, an isolated idmap, a memory limit, `/dev/net/tun`, plus sshd with your 1Password key and its own Tailscale node.
- `devbox.yml` (container): roles `devbox_base` (apt, zsh, signing through `ssh-keygen`), `dotfiles`, `devbox_tools` (`/etc/mise/config.toml`: the Linux equivalent of the Brewfile's CLI section), `runtimes`, `projects`, `eagle`, `docker`, `tailscale`, `dotsync`.
- Needs a 1Password item `Tailscale devbox auth key` (API Credential): a reusable, pre-approved key tagged `tag:devbox`.
- The OS install itself (autoinstall, btrfs raid1 `/srv`) is in the plan: `~/.config/.pi/.scratch/remote-devbox/PLAN.md`.

## Roles

| Role | What it does |
|---|---|
| keyboard | Sets key repeat and makes **ABC the only layout**. Colemak-DH is in the Corne firmware, so macOS must read it as US QWERTY. |
| macos | Dark mode, Dock autohide, Finder list view, tap to click, screenshots to `~/Downloads`, autocorrect off |
| dock | Dock = `dock_apps` + `dock_folders` in `config.yml`, rebuilt with dockutil whenever it differs; apps not installed yet are skipped. Bottom-right hot corner: Quick Note. Pin apps in `config.yml`, not by hand. |
| ssh | Writes `~/.ssh/config` to use the 1Password agent, and adds keys marked `authorize` to `~/.ssh/authorized_keys` so your other machines can log in. Only public keys go to disk. |
| fonts | Installs paid fonts (Berkeley Mono) from 1Password Documents |
| autofirma | Imports the FNMT `.p12` from 1Password into the login keychain |
| dotfiles | Clones `bjufre/.dotfiles` into `~/.config` (includes the Neovim config in `nvim/`), then adds the symlinks |
| runtimes | mise and its tools, neovim through bob, Claude Code, pi through bun |
| projects | Clones the repos in `config.yml` → `projects` |
| obsidian | Clones the vault `bjufre/through-the-mist` and registers it with Obsidian. Afterwards the obsidian-git plugin syncs it: pull on open, then commit, push and pull every 10 minutes. |
| tinycast | Applies the `~/.config/tinycast` snapshot (hotkeys, features, bindings) whenever it differs, quitting and reopening Tinycast. Quicklinks are copied the first time only. Change settings, then `setup tinycast-export` and commit, or the next `setup` reverts them. The macos role turns off Spotlight's ⌘Space so the palette can use it. |
| rex_app | Links Rex's `Shortcuts` folder to `~/.config/rex/app/shortcuts`. On a Mac without Rex themes yet, imports `~/.config/rex/app/prefs.plist`. `init.lua`, `nvim.lua` and `themes/` come with the dotfiles. |
| eagle | rustup, then `just setup` (with the Mac's gh token) and `just install`, so `~/.cargo/bin/eagle` exists on every pi host |
| dotsync | Runs `~/.config/dotsync/dotsync install` **last**: launchd on the Mac, a systemd user timer plus linger on Linux. It auto-pulls `~/.config` and eagle every 2 minutes, links `~/.agents` → `~/.config/agents` (skills shared by pi and Claude Code) and `~/.claude/{settings.json,CLAUDE.md,agents}` plus each shared skill into `~/.claude`. A repo with uncommitted edits to files origin changed is skipped until fixed (`dotsync status`, `dotsync clear <repo>`). |

All personal values (1Password items, repos, symlinks) are in `config.yml`.

## 1Password items (vault `Private`)

| Item | Type | Used by |
|---|---|---|
| `GitHub bjufre` | SSH Key (ed25519) | ssh, git clones, commit signing (`op-ssh-sign`) |
| `Berkeley Mono` | Document: zip of the `.otf` files | fonts |
| `AutoFirma certificate` | Document: `.p12`, plus a `password` field | autofirma |

## Install by hand

Dia, Rex, Hex, AWS VPN Client, and Xcode (App Store or `xcodes`) if you need it. Rippling and SentinelOne are not needed: the company's device management installs its own agents.

## Follow-ups

- [ ] **Devbox host, still missing**: NUT (needs the UPS model), btrbk and restic backups (need a backup target), Caddy with DNS (needs a domain), the OpenVPN profile in `cdog`, and the `devbox-base` image (clone it once there is more than one client).

- [ ] **Work setup**: move the work repos, git identity, shell helpers and VPN profiles into a role.
- [ ] **zshrc**: remove the leftover Fig pre and post blocks.
- [ ] **Agent secrets on bj-macbook (deferred 12-21)**: when an agent there first needs a secret, add a 1Password service account scoped to one vault (like cdog's `cdog-op-service-account`), its token in a 0600 file exported only by agent launchers. Today nothing there needs one: git uses disk keys (roles/git_keys), Coursedog secrets live on cdog. Don't hand agents the desktop app's `op`: it prompts, and nobody is at the Mac.
- [ ] **Phone notifications (deferred 12-21)**: wait for Rex's mobile push (on its roadmap). Until then nothing pushes to the iPhone; `open-on-me` opens links on whichever Rex app owns the block (sf-macbook or iPhone). If push is needed sooner: ntfy with the topic stored in 1Password (the topic name is the secret).
