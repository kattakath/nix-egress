# Provenance

This repository is the `wg-egress` capsule of
[kattakath/nix-config](https://github.com/kattakath/nix-config), lifted out as a flake on
2026-12-31 (the lego-flakes Phase 1 plan, Task 7). Born in-tree there on 2026-12-10.

| Here | Was, in the capsule's directory |
|---|---|
| `modules/darwin/server.nix` | `module.nix` |
| `adapters/`, `lib/`, `packages/`, `checks/` | the same directories |
| `flake.nix` `checks` | `flake-module.nix` |

What changed in the lift:

- Import paths, for the new layout.
- **No data (R1):** `account.reserve`, `account.headroom` and `cooldownSeconds` lost their
  defaults (they are the consumer's decisions). The checks set the same values as fixtures.
- A new check, `wg-egress-off-switch`.

## The mail-cloak plugin

`plugins/mail-cloak/` is mail-cloak 1.5.1 from
[kattakath/skills](https://github.com/kattakath/skills), moved here on 2026-12-31 (Phase 1,
Task 8) as 2.0.0. What changed in the move:

- `egress-check.sh` never starts wireproxy: the `nohup` fallback and the `WIREPROXY_CONFIG`
  key are gone (doctor WARNs on the obsolete line), and `MAIL_CLOAK_PROXY_AGENT` has no
  default label. Out-of-band spawns would bypass the lease's session budget.
- The tests' narrowed PATHs take `MAIL_CLOAK_TEST_SYSPATH`, so they run in a Nix sandbox as
  flake checks.
- The homepage, repository and install line name this repository.

skills' own history keeps the plugin's commits before the move.

## Before the lift

nix-config's own history keeps the commits before the lift; the decision record is its
`docs/wireproxy-bind-adr.md` (ADR-023).
