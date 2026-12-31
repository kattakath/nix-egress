# The client module's off-switch: evaluated ALONE (no home-manager surface at all), so any
# definition it made outside its own option would fail as "option does not exist". It
# evaluates off and on, defaults to off, and the mutation case (a variant that sets
# home.packages) must fail under the same harness, or this check proves nothing.
{
  lib,
  pkgs,
  # ../modules/home/client.nix, passed down by flake.nix.
  module,
}:
let
  evalWith =
    mods: builtins.tryEval (builtins.deepSeq (lib.evalModules { modules = mods; }).config true);
  enabled = enable: {
    services.egress.client.enable = enable;
  };
  defaultOff = (lib.evalModules { modules = [ module ]; }).config.services.egress.client.enable;
  mutant =
    { lib, ... }:
    {
      imports = [ module ];
      config.home.packages = lib.mkIf true [ ];
    };
in
{
  offSwitch =
    pkgs.runCommand "egress-client-off-switch"
      {
        off =
          toString
            (evalWith [
              module
              (enabled false)
            ]).success;
        on =
          toString
            (evalWith [
              module
              (enabled true)
            ]).success;
        defaultOff = toString (!defaultOff);
        mutantFails = toString (!(evalWith [ mutant ]).success);
      }
      ''
        fail() { echo "$*" >&2; exit 1; }
        [ "$off" = 1 ] || fail "the client module does not evaluate alone with enable = false"
        [ "$on" = 1 ] || fail "the client module does not evaluate alone with enable = true"
        [ "$defaultOff" = 1 ] || fail "services.egress.client.enable does not default to false"
        [ "$mutantFails" = 1 ] || fail "a module setting home.packages evaluated alone: the harness cannot see a stray definition"
        touch "$out"
      '';
}
