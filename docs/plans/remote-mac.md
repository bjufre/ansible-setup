# Plan: bj-macbook as an always-on remote Mac

Status: applied 12-16 (role, tailscaled switch, Screen Sharing, Charge Limit). Lid test **failed**; fix in progress (HDMI dummy plug). Owner: ansible-setup session.

## Lid test 12-16: failed
- Sleep stayed disabled the whole time (`SleepDisabled 1`, no watcher change), so the Mac did not sleep.
- At 09:58, with the lid closed, WindowServer's main thread stalled for 40 s and the userspace watchdog killed it (`WindowServer_…userspace_watchdog_timeout.spin`). That ends the GUI session: Rex server, pi, the 1Password agent and dotsync go with it; sshd and tailscaled survive.
- Context: heavy indexing after a restart at 08:53 (cpu_resource reports for mds_stores, fseventsd, apfsd, spotlightknowledged).
- [Inferred] Lid closed with no display at all isn't a configuration Apple supports, and WindowServer has nothing to drive.
- **Decision (user):** an HDMI dummy plug, so the Mac runs in Apple's clamshell mode (lid closed with a display attached). The role is unchanged. Retest with the plug in.

## What
bj-macbook stays plugged in with the lid closed. You use it from sf-macbook (Rex over ssh): side projects, and the main place where `~/.config` changes are made. It should come back with as little help as possible after a restart.

## Why it needs a role
- **Lid sleep:** closing the lid puts it to sleep. It's only awake today because `caffeinate` processes are running (one for 32 h), and they go away.
- **FileVault restarts:** after a restart, FileVault keeps the data volume locked until someone types the password at the Mac. Until then nothing runs: no ssh, no Tailscale.
- **Login-only services:** even once unlocked, these run only after a GUI login: the Tailscale app, the 1Password SSH agent and `op`, and dotsync (LaunchAgent).

## Decisions to confirm
| # | Topic | Proposal | Alternative |
|---|---|---|---|
| 1 | Which Macs | `remote_macs: [bj-macbook]` in config.yml, matched against `scutil --get LocalHostName`. Explicit and visible in git. | a per-machine flag file (`setup --remote-mac on`) |
| 2 | Lid closed | `pmset -a disablesleep 1` **only while on AC**. A LaunchDaemon checks the power source every 60 s and flips it, so an unplugged laptop sleeps in a bag as usual. | always on (overheats in a bag), or clamshell with a dummy display plug |
| 3 | AC idle | `pmset -c sleep 0 disksleep 0 displaysleep 10 standby 0 powernap 0 tcpkeepalive 1 womp 1`. Battery settings untouched. | — |
| 4 | Updates | Keep automatic downloads and security responses. **Turn off automatic macOS update installs**, which restart the Mac. You install with `setup mac-restart` (= `sudo fdesetup authrestart` after installing). | leave automatic, and accept a lost box until someone types the password |
| 5 | FileVault | **Keep it on.** Planned restarts use `authrestart`. After a crash, someone opens the lid once. Power cuts are covered by the battery. | turn it off (box always comes back, disk unencrypted) |
| 6 | Tailscale | On remote Macs, **replace the GUI app** with the open-source `tailscaled` as a system LaunchDaemon (`brew "tailscale"` + `sudo brew services start tailscale`). It runs after `authrestart` with no one logged in. Other Macs keep the app. | keep the standalone app: after any restart the Mac is off the tailnet until a GUI login |
| 7 | Getting a GUI session back after a restart | Turn on **Screen Sharing** (manual switch). After `authrestart`, log in once from sf-macbook through Screen Sharing over Tailscale. That starts the 1Password agent and dotsync. | live without the 1Password agent until you're physically there |
| 8 | Battery | **Charge Limit 80%**: System Settings → Battery → Charging (macOS 26.4+). Manual; no CLI found [unverified]. | — |
| 9 | Rex host | `rex_hosts += { label: bj-macbook, endpoint: ssh://bj@bj-macbook }`, skipped on bj-macbook itself | sf-macbook adds it by hand |

## How (files)
- `config.yml`: `remote_macs: [bj-macbook]`; the `rex_hosts` entry.
- `roles/remote_mac` (site.yml, `when: local_hostname in remote_macs`, needs sudo → `setup -K`):
  - pmset AC settings (#3);
  - `/usr/local/libexec/remote-mac-power` + `/Library/LaunchDaemons/dev.bjufre.remote-mac-power.plist` (`StartInterval` 60, `RunAtLoad`): `pmset -g ps` shows "AC Power" → `pmset -a disablesleep 1`, else 0. Changes only when it differs, and logs to `/var/log/remote-mac-power.log`;
  - `/Library/Preferences/com.apple.SoftwareUpdate`: `AutomaticallyInstallMacOSUpdates=false`, `AutomaticDownload=true`, `CriticalUpdateInstall=true`, `ConfigDataInstall=true`;
  - Tailscale (#6): `tailscaled` LaunchDaemon. Logged in once with the auth key from 1Password (a separate, untagged personal key; the devbox key is `tag:devbox`). The GUI app is quit and removed from login items, not deleted.
- `Brewfile`: the Tailscale entry depends on the machine. Remote Macs get `brew "tailscale"`; others keep the App Store app (`mas`), except **this Mac, which today runs the standalone app**, so that needs deciding anyway (see Q2).
- `roles/rex_app`: skip a `rex_hosts` entry whose label is this Mac.
- `bin/setup`: `setup mac-restart` → install pending updates (`softwareupdate -ia`), then `sudo fdesetup authrestart`.
- `bin/setup`: `setup remote-mac check` →
  - `pmset -g` (SleepDisabled on AC) and `pmset -g assertions`;
  - the SoftwareUpdate prefs;
  - `tailscale status` and the daemon state;
  - `rex hosts list`.

## Verify (planned, not done)
1. `setup --tags remote_mac -K`, then `setup remote-mac check`: all green.
2. Lid closed, on AC, 15 min idle: from sf-macbook `ssh bj@bj-macbook uptime` and `rex -S bj-macbook whoami` answer.
3. Unplugged, lid closed: it sleeps within ~1 min (the LaunchDaemon flips it back).
4. `setup mac-restart`: comes back on the tailnet with no one logged in (`tailscale ping bj-macbook` from sf-macbook, ssh works). Screen Sharing login works; the 1Password agent then answers.
5. Re-run the role: no changes.

## Risks
- **`disablesleep` is undocumented.** A macOS update could change it, which is why the check command matters.
- **Heat:** lid closed under sustained load (eagle builds, Docker). Fine for light work; for long builds, a stand or a slightly open lid.
- **`tailscaled` without the app:** MagicDNS and exit-node behaviour differ slightly from the GUI app, and there's no menu bar icon.

## Unresolved questions
1. Decision 6: switch bj-macbook to `tailscaled` (works headless after `authrestart`), or keep the GUI app and accept being off the tailnet until a GUI login?
2. This Mac runs the **standalone** Tailscale app while the Brewfile says App Store. Should non-remote personal Macs use the standalone app (cask `tailscale-app`), with App Store only on MDM-managed Macs like sf-macbook? That needs a per-Mac choice in the Brewfile either way.
3. Is Screen Sharing (#7) acceptable on this Mac, reachable over the tailnet only?
4. Should pi's `caffeinate` extension stay? It isn't needed once the role exists, and it keeps the display awake too.
