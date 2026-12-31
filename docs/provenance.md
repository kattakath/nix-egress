# Provenance

This repository is the `wg-egress` capsule of
[kattakath/nix-config](https://github.com/kattakath/nix-config), lifted out as a flake on
2026-12-31 (the lego-flakes Phase 1 plan, Task 7). Born in-tree there on 2026-12-10.

| Here | Was, in nix-config |
|---|---|
| `modules/darwin/server.nix` | `modules/features/wg-egress/module.nix` |
| `adapters/`, `lib/`, `packages/`, `checks/` | the same directories under `modules/features/wg-egress/` |
| `flake.nix` `checks` | `modules/features/wg-egress/flake-module.nix` |

What changed in the lift:

- Import paths, for the new layout.
- **No data (R1):** `account.reserve`, `account.headroom` and `cooldownSeconds` lost their
  defaults (they are the consumer's decisions). The checks set the same values as fixtures.
- A new check, `wg-egress-off-switch`.

nix-config's own history keeps the commits before the lift; the decision record is its
`docs/wireproxy-bind-adr.md` (ADR-023).
