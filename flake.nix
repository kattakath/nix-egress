{
  # REQUIRED before first use: the `throw`s below and this description. Each throw
  # stops evaluation with its message, so a forgotten field can never generate (and
  # drift-check green) a LICENSE for a placeholder holder. kattakath/.github's
  # scripts/new-repo.sh fills every one of them.
  description = "WireGuard egress roster and mail-cloak as a lego";

  inputs = {
    repo-kit.url = "github:ismailkattakath/repo-kit";
    # One nixpkgs and one flake-parts for the whole fleet: follow the kit's.
    nixpkgs.follows = "repo-kit/nixpkgs";
    flake-parts.follows = "repo-kit/flake-parts";
  };

  outputs =
    inputs@{ flake-parts, repo-kit, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } (
      { lib, ... }:
      {
        imports = [ repo-kit.flakeModules.default ];

        # The service role: a nix-darwin module (services.egress.server) that writes the
        # primary user's home-manager launchd.agents and age.secrets. A PLAIN PATH, never a
        # flake-parts `flake.modules.*` deferredModule: that merge reorders definitions and
        # changes the consumer's system derivation (measured in nix-config). It uses the
        # consumer's pkgs; this flake's nixpkgs only builds the checks.
        flake.darwinModules.server = ./modules/darwin/server.nix;

        repoKit = {
          name = "nix-egress";
          license = {
            spdx = "MIT";
            year = "2026";
            holder = "Ismail Kattakath";
          };
          # .github/dependabot.yml is on by default; add ecosystems or directories through
          # repoKit.dependabot's other options BEFORE `nix run .#write-files`.
          gitignore.enable = true;
          # .claude/settings.json with the fleet's attribution block; add keys via claude.settings.
          claude.enable = true;
          # The repo-shape check: CLAUDE.md, the attribution block, LICENSE, the shared CI jobs
          # in .github/workflows, and kattakath/.github pins no more than one release behind.
          shape.enable = true;
          # The thin callers stay as `init` copied them: permissions, triggers, guards and secrets
          # match repo-kit's template; pins, comments and per-repo inputs may differ.
          shape.callers = [
            "arm-dependabot.yml"
            "status-labels.yml"
            "update-flake-lock.yml"
          ];
        };

        perSystem =
          { pkgs, ... }:
          let
            evalChecks = import ./checks/module-evaluations.nix {
              inherit lib pkgs;
              module = ./modules/darwin/server.nix;
            };
            # The launcher and the lease are FUNCTIONS of roster-derived arguments (slots,
            # cooldown), so they have no packages.<system> output: the module builds them.
            mkLauncher = import ./packages/wg-egress-run.nix {
              inherit lib;
              inherit (pkgs)
                writeShellApplication
                coreutils
                wireproxy
                sing-box
                ;
            };
            mkLease = import ./packages/wg-lease.nix {
              inherit lib;
              inherit (pkgs)
                writeShellApplication
                coreutils
                curl
                util-linux
                ;
            };
          in
          {
            repoKit = {
              devPackages = [ pkgs.git ];
              requiredBins = [ "git" ];
            };

            checks = {
              wg-egress-module = evalChecks.module;
              wg-egress-inert = evalChecks.inert;
              wg-egress-off-switch = evalChecks.offSwitch;
              wg-egress-admission = evalChecks.admission;
              wg-egress-adapter-wireguard = evalChecks.adapterWireguard;
              wg-egress-confinement-match = evalChecks.confinementMatch;
              wg-egress-launcher = import ./checks/launcher.nix { inherit pkgs mkLauncher; };
              wg-egress-lease = import ./checks/lease.nix { inherit pkgs mkLauncher mkLease; };
            };
          };
      }
    );
}
