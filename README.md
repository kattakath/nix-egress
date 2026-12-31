# nix-egress

**A Nix-declared roster of WireGuard egress lanes on one VPN provider account.** Each lane is a
loopback proxy (HTTP, SOCKS5, a TCP forward, or SOCKS5 with UDP) that exits through one
provider server. The roster checks the provider's session and key caps **at evaluation time**,
so a config that would overrun the account never builds.

- **Roles are keys.** One provider key per role (`scrape`, `mail`, …), never per place.
- **Consumers are listeners.** One loopback port per consumer, named for what it does.
- **Servers are opaque labels** (`s1`, `s2`, …). The label-to-host map lives only in an
  encrypted endpoints file, so no server name reaches the Nix store.

The decision record (the measurements behind every cap and default) is
[ADR-023 in kattakath/nix-config](https://github.com/kattakath/nix-config/blob/main/docs/wireproxy-bind-adr.md).

## Use it

```nix
# flake.nix
inputs.nix-egress = {
  url = "github:kattakath/nix-egress/stable";   # `stable` = the last green main
  inputs.nixpkgs.follows = "nixpkgs";
};

# a nix-darwin host (needs agenix and home-manager in the same configuration)
imports = [ inputs.nix-egress.darwinModules.server ];

services.egress.server = {
  enable = true;
  dns = [ "<in-tunnel resolver>" ];
  servers = [ "s1" "s2" "s3" ];
  endpointsFile = ./secrets/wg-endpoints.age;      # sN = host:port [socks=host:port] [pub=b64]
  roles.scrape.ageFile = ./secrets/wg-scrape.age;  # exactly: PrivateKey = …, Address = …
  roles.desktop.external = "wgApp";                # a device: counted, never read
  consumers.scrape-a = {
    role = "scrape";
    server = "s1";
    listener = { kind = "http"; port = 18001; };
  };
  # Your decisions: these have no default.
  account = { reserve = 2; headroom = 1; };
  cooldownSeconds = 180;
};
```

- **Secrets by handle.** Every key and the endpoints file is an agenix file the module decrypts at
  start. Nix only ever sees the path; the launcher moves the bytes file to file.
- **Host pkgs.** The module builds its tools from your `pkgs`. This flake's own nixpkgs only
  builds its checks.
- **One switch.** `enable = false` contributes no agent, secret or assertion (`wg-egress-off-switch`).

## Admission (eval-time, `config.assertions`)

| # | Rule | Strict (`pairSharing = false`, default) |
|---|---|---|
| A1 | `AO + EXT + reserve + headroom ≤ maxSessions`; `S_od ≥ 1` with any on-demand consumer | on |
| A2 | roles (external included) `≤ maxKeys` | on |
| A3 | roster listener ports unique | on |
| A4 | `socksTarget` exactly when `kind = "tcp-forward"` | on |
| A5 | a key role has an `ageFile`, an external role has none | on |
| A6 | `(role, server)` unique among always-on consumers | on only |
| A7 | no on-demand consumer on an always-on `(role, server)` | on only |
| A8 | runtime: two labels on one host → `render-invalid:endpoint-dup` | on only |

- `AO` counts always-on consumers.
- `EXT = (wgApp ? 1 : 0) + max(0, devices − reserve)`.
- `S_od = maxSessions − reserve − headroom − AO − EXT` is the lease-slot count
  (`services.egress.server.derived`).
- A consumer on an external role and a non-`sN` label are type errors.
- A9, the runtime pair lock, is `wg-lease`'s, on `<role>@<sN>`.

## Adapters, confinement, mkService

- **`adapter`** (`adapters/`):
  - `privatevpn` (default) owns `account.*`, `EXT`, `S_od`, A1's session sum and A2. Its caps
    (`maxSessions` 10, `maxKeys` 8) are the provider's published limits.
  - `wireguard` is a self-hosted stub: one peer (`WG1`), no caps (`account.*` fails evaluation),
    one lease slot per on-demand consumer.
- **`offers.confinement`** (read-only): darwin offers `[ "proxy" ]`. A consumer's `confinement`
  (default `proxy`) must be offered, or admission fails with a fix-it message.
- **`lib/mk-service.nix`**: `mkService.darwin` writes each `wireproxy-<c>` launchd agent.

## The launcher

`wg-egress-run [--check] <consumer>`:
1. renders one conf into `~/Library/Caches/wg-egress/run/<c>/` (0700);
2. runs `wireproxy -n`, and reads its exit code only;
3. writes `ok <epoch> gen=<agenix link>` or `render-invalid:<class> <epoch>` to
   `~/.local/state/wg-egress/status/<c>`;
4. `exec`s wireproxy.

Failures exit 78. `--check` stops before the exec and removes the render. Classes:
`role-missing`, `role-keys`, `endpoints-missing`, `endpoints-syntax`, `label`, `endpoint-dup`,
`pub-missing`, `pub-ambiguous`, `socks-missing`, `wireproxy-n`, `internal`.

## The lease

`wg-lease run <c> [-w S] -- cmd` gives an `on-demand` consumer one of the `S_od` slots under
`~/.local/state/wg-egress/slots/` (util-linux `flock`). It starts the launcher, waits for the
listener, runs the command, then stops wireproxy and holds the slot for `cooldownSeconds`.

| Exit | Meaning |
|---|---|
| the command's | it ran |
| 64 | usage, or the consumer is always-on |
| 69 | the listener never came up |
| 75 | no free slot, or the pair is busy (one line in `rejections`) |
| 78 | render-invalid |

Every verb: its `usage` in `packages/wg-lease.nix`.

## The mail-cloak plugin

`plugins/mail-cloak/` is a Claude Code plugin that sends plain-text email through a `mail` lane's
SOCKS5 listener, with a human approving every send (its README). This repository is its
marketplace, `nix-egress`:

```nix
# home-manager: the switch only; registering the marketplace is the consumer's own glue
imports = [ inputs.nix-egress.homeModules.client ];
services.egress.client.enable = true;
# the marketplace tree (.claude-plugin/marketplace.json + plugins/), a /nix/store path
inputs.nix-egress.packages.${system}.marketplace
```

Outside Nix: `/plugin marketplace add kattakath/nix-egress`, then
`/plugin install mail-cloak@nix-egress`.

The plugin **never starts a proxy**. A closed SOCKS port refuses and names the lane's owner: the
launchd agent in `MAIL_CLOAK_PROXY_AGENT`, or `wg-lease run mail -- <command>`.

## Checks

`nix flake check` runs all of these, on aarch64-darwin, aarch64-linux and x86_64-linux:

| Check | Proves |
|---|---|
| `wg-egress-module` | the wiring of a configured roster |
| `wg-egress-inert` | an unconfigured module contributes nothing |
| `wg-egress-off-switch` | a full roster with `enable = false` contributes nothing |
| `wg-egress-admission` | each mutation case fails with its own assertion |
| `wg-egress-adapter-wireguard` | the stub adapter |
| `wg-egress-confinement-match` | a `netns` requirement fails on darwin |
| `wg-egress-launcher` | a sandbox run, with keys made at build time |
| `wg-egress-lease` | the lease against a real wireproxy: N+1 → 75, pair lock, SIGKILL matrix, detached cool-down |
| `egress-client-off-switch` | `homeModules.client` evaluated alone, off and on: it defines nothing but its switch |
| `mail-cloak-guard-cases` | every send and raw SMTP bypass asks; reading the same words stays quiet |
| `mail-cloak-egress-cases` | the exit comparison, and that a closed port refuses and never spawns a proxy |
| `mail-cloak-send-cases` | send.sh against stub msmtp and curl: nothing is sent |
| `mail-cloak-inbox-cases` | inbox.sh's read-only IMAP config |
| `mail-cloak-himalaya-wire-cases` | the real himalaya on loopback: a read fetches `BODY.PEEK[]` and sends no `STORE` |

CI also runs `claude plugin validate` on the marketplace (the `plugin-validate` job).

Where this came from: [`docs/provenance.md`](docs/provenance.md).
