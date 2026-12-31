# The mail-cloak plugin's own case suites, one check each, as skills' validate.yml ran them.
# Each copies the plugin (its scripts find their siblings from their own path) and runs one
# suite offline: stub msmtp and curl, loopback listeners, documentation IPs. Nothing is sent.
{
  pkgs,
  plugin,
}:
let
  # The system tools a suite's narrowed PATH falls back on. It holds no wg-lease, msmtp
  # or himalaya, so the "absent" cases stay absent (MAIL_CLOAK_TEST_SYSPATH in the tests).
  sysTools = pkgs.symlinkJoin {
    name = "mail-cloak-test-syspath";
    paths = with pkgs; [
      bash
      coreutils
      gnugrep
      gnused
      gawk
      findutils
      curl
      file
    ];
  };
  mk =
    suite: extra:
    pkgs.runCommand "mail-cloak-${suite}-cases"
      {
        nativeBuildInputs = [
          sysTools
          pkgs.python3
          pkgs.nodejs
        ]
        ++ extra;
        # The suites bind loopback listeners (a fake SOCKS and IMAP server).
        __darwinAllowLocalNetworking = true;
      }
      ''
        export HOME="$TMPDIR/home" XDG_CONFIG_HOME="$TMPDIR/config" XDG_STATE_HOME="$TMPDIR/state"
        export MAIL_CLOAK_TEST_SYSPATH=${sysTools}/bin
        mkdir -p "$HOME"
        cp -R ${plugin} plugin
        chmod -R u+w plugin
        # The suites write stub binaries with `#!/usr/bin/env <x>`, which a sandbox lacks.
        for i in bash python3 node sh; do
          find plugin -type f -exec sed -i "s|#!/usr/bin/env $i\b|#!$(command -v $i)|g" {} +
        done
        bash plugin/tests/${suite}-cases.sh
        touch "$out"
      '';
in
{
  guard = mk "guard" [ ];
  egress = mk "egress" [ ];
  send = mk "send" [ ];
  inbox = mk "inbox" [ ];
  # The real himalaya against a loopback fake IMAP and SOCKS server: a read must fetch
  # BODY.PEEK[] and send no STORE, so a himalaya that starts marking mail \Seen turns it red.
  himalaya-wire = mk "himalaya-wire" [ pkgs.himalaya ];
}
