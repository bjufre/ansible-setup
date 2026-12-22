# Rex, Tailscale and ssh topology

How the machines reach each other, and why. Settled 12-17 to 12-21; the decisions log is at the end.

## Machines

| Machine | What it is | Runs | Reached as |
|---|---|---|---|
| sf-macbook | daily driver (Stark, MDM-managed, Remote Login off) | Rex app, Tailscale (App Store) as `tag:stark-laptop`; Rex's own node `sf-macbook-rex` as `tag:rex-remote` | the iPhone only, via `https://sf-macbook-rex` |
| iPhone | control on the move | Rex iOS, with Rex's built-in Tailscale (`bj-iphone`) | nothing reaches it |
| bj-macbook | always-on hub, lid closed (Rippling-managed) | Rex server, `tailscaled` as `tag:mac`, dotsync | `bj@bj-macbook` |
| devbox | MS-A2 host, encrypted, Incus | `tailscaled` as `tag:devbox` | `devbox` |
| cdog | Coursedog container on devbox | Rex server, `tailscaled` as `tag:devbox`, the coordinators | `bj@cdog` |
| z8 | Stark VM | its own Rex server; no system Tailscale; Rex's own node `z8-rex` as `tag:rex-remote` | Rex from sf-macbook and the iPhone via `https://z8-rex` (no VPN); plain `ssh z8` from sf-macbook needs the Stark VPN and jump host |

Every hop is ssh where ssh can reach: bj-macbook and cdog. Two exceptions: sf-macbook accepts no ssh (Remote Login off) and z8 accepts ssh only through Stark's jump host, so their Rex servers run their own tailnet node (`rex server tailscale`), tagged `tag:rex-remote`. A tagged node has no user owner, so Rex must admit tailnet members (`--tailscale-allow-tailnet-members`), else it answers 403; the policy lets only the iPhone and sf-macbook reach `tag:rex-remote`, on 443. No shared Rex home.

Only the arrows below are allowed; everything else is blocked. devbox + cdog is one box (cdog is a container on the devbox); z8-rex is Rex's node on z8.

From the iPhone:

```mermaid
flowchart LR
  IP["iPhone"]
  IP -- "ssh" --> BJ["bj-macbook"]
  IP -- "ssh" --> DC["devbox + cdog"]
  IP -- "https" --> SFR["sf-macbook-rex"]
  IP -- "https" --> Z8R["z8-rex"]
```

From the desk (sf-macbook) and between servers:

```mermaid
flowchart TD
  SF["sf-macbook"]
  SF -- "https" --> Z8R["z8-rex"]
  SF -- "vpn ssh" --> JP["z8-jump"] --> Z8["z8"]
  SF -- "ssh, vnc" --> BJ["bj-macbook"]
  SF -- "any port" --> DC["devbox + cdog"]
  BJ <-- "ssh" --> DC
```

(Two small diagrams on purpose: pi renders Mermaid in the terminal only when it fits the pane, and one diagram with every edge was 278 columns wide. Keep additions narrow: `TD` for many arrows out of one node, labels of a word or two.)

### Why sf-macbook reaches the devbox on any port

The policy rule `tag:stark-laptop → tag:devbox, ip: *` predates this setup and was kept on purpose (12-21): sf-macbook's browser can open what runs on cdog directly, e.g. a dev server at `http://cdog:3000`. Rex itself needs only ssh (22).

Cost: anything on cdog or the devbox host that listens on all interfaces (dev servers, Docker-published ports, databases if published) is reachable from sf-macbook, a Mac Stark manages, so their agents or anything compromising it reach it too. The Biscuit status page listens on cdog's localhost only, so the rule doesn't expose it.

To narrow it later: change that grant to `"ip": ["tcp:22"]` and forward ports on demand from sf-macbook (`rex -S bj@cdog forward 3000` or `ssh -L 3000:localhost:3000 bj@cdog`, then `http://localhost:3000`).

## Tailscale policy

Lives in the admin console, not in git (it names tailnet IPs). Shape:

- tags: `tag:devbox` (devbox, cdog), `tag:stark-laptop` (sf-macbook), `tag:mac` (bj-macbook), `tag:rex-remote` (Rex-only nodes: sf-macbook-rex, z8-rex)
- iPhone, sf-macbook → `tag:rex-remote` tcp 443; nothing from `tag:rex-remote`
- sf-macbook → `tag:devbox` all ports; → `tag:mac` tcp 22 and 5900
- iPhone (`bj-iphone`, by IP) → `tag:devbox`, `tag:mac` tcp 22
- cdog (by IP) → `tag:mac` tcp 22
- `tag:mac` → `tag:devbox` tcp 22
- nothing from the devbox host; nothing to sf-macbook or the iPhone
- tests in the policy assert each of these and their denials

Stage A (applied 12-21) still has the old "your devices reach everything" rule; stage B removes it and the IP-based rules. Untagged devices reach nothing under B: add a rule before joining a new one.

## Keys: nothing asks 1Password in an unattended hop

| From → to | Key | Role |
|---|---|---|
| bj-macbook → cdog | `~/.ssh/id_ed25519_cdog`, `IdentityAgent none`, accepted only from bj-macbook's tailnet IP | `devbox_access` |
| cdog → bj-macbook | `~/.ssh/id_ed25519_macs`, accepted only from cdog's tailnet IP | `mac_access` |
| iPhone → bj-macbook, cdog | Rex iOS key, accepted only from the iPhone's tailnet IP | `client_devices` |
| Macs → GitHub | disk keys: signing key on every Mac; bj-macbook pushes listed clones with write deploy keys, other Macs with an account key | `git_keys` |
| cdog → GitHub | HTTPS with per-owner tokens; its key signs only (ssh to github.com is refused by design) | `machine_key`, `github_tokens` |
| sf-macbook → bj-macbook, cdog | 1Password agent (you're at the keyboard) | `ssh` |
| sf-macbook → z8 | `~/.ssh/id_z8` (passphrase in the Keychain), via `z8-jump` | by hand, `~/.ssh/config.local` |

## Rex hosts

| Machine | Hosts | Kept by |
|---|---|---|
| sf-macbook | `bj@bj-macbook`, `bj@cdog`, `z8` | the Rex app (Switch Host → Add Remote Host) |
| bj-macbook | `cdog` | `rex_app` (`config.yml rex_hosts`) |
| cdog | `bj-macbook` | `mac_access` |

Don't add hosts by hand on a Mac ansible manages, and don't list app-managed Macs in `rex_hosts`: the two lists pile up as duplicates.

`rex open` follows the block's owner (the app that created it), so URLs open on the device you're using. Blocks an agent creates have no owner.

## Performance

**Keep the Stark VPN off on sf-macbook** except for Stark pages, docs and plain `ssh z8`. With it on (12-22), paths to bj-macbook and cdog went through the relay with spikes near 500 ms; with it off, bj-macbook was direct at about 10 ms.

**Two networks at home:** the TP-Link units run their own network behind the router's. cdog is a container behind the devbox's address on the router's network, so when sf-macbook is on the TP-Link network neither side advertises an address the other can reach, and they fall back to the relay (30-40 ms, 12-22). bj-macbook and the devbox itself aren't affected. Fix: TP-Link units in access point mode (one network).

Otherwise, at home every path is direct (LAN, single-digit ms). Away from home everything to bj-macbook and cdog goes through Tailscale's DERP relay (Madrid): the home line sits behind the ISP's carrier-grade NAT and the router maps ports per destination, so NAT traversal fails. Fine from the phone; heavy from a Mac's full-size Rex window. Kept as is (12-21). Fixes if needed: allow inbound UDP 41641 over IPv6 on the router, a peer relay on a small cloud VM, or a public IPv4 from the ISP.

## Reboots of bj-macbook

FileVault is on and auto-login is impossible with it. `setup mac-restart` unlocks the disk once, but nobody is logged in afterwards, so the Rex server and dotsync (per-user launch agents) wait for a login. `rex server install` doesn't support macOS.

After a reboot:

1. sf-macbook: Screen Sharing → `vnc://bj-macbook`, log in.
2. sf-macbook, Rex app → Switch Host → `bj@bj-macbook`, a shell, then reopen the pi sessions:
   `rex-crew up ~/.local/state/rex-crew/bj-macbook-<session>.json` for each manifest there. Keep those manifests current when you start or retire long-lived sessions on bj-macbook.

The screen stays locked on bj-macbook: Rippling's profile enforces it. ssh, Rex and git work while locked; unlock over Screen Sharing for GUI tasks.

## Decisions (12-17 to 12-21)

- Every hop is ssh where possible; Rex Tailscale nodes removed 12-21 (bj-macbook-rex, sf-macbook-rex, z8-dev), then sf-macbook-rex and z8-rex brought back the same day as `tag:rex-remote`, iPhone-only, because ssh can't reach those two. sf-macbook was allowed too on 12-22, so z8 works without the VPN. z8's flags live in its systemd drop-in `~/.config/systemd/user/rex.service.d/tailscale.conf`; on sf-macbook the Rex app's Tailscale setting.
- No shared Rex home; no separate macOS user for cdog-driven tasks.
- 1Password for people, disk keys for machines; no service account on bj-macbook until an agent there needs a secret (README follow-ups).
- z8 on the tailnet was tried and removed: it accepts ssh only through Stark's jump host, so the iPhone can't reach it either way.
- Phone push waits for Rex's mobile notifications.
