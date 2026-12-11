{
  config,
  host,
  lib,
  ...
}:

# Home Manager module for Rex (https://www.superlogical.com/rex).
#
# Rex.app is a manual install with a self-updating server, so this
# module owns config only: ~/.config/rex, which holds init.lua and any
# Lua files it `require`s beside it.
#
# Rex never writes init.lua, but its migrate flow and agent skill edit it
# in place, and a /nix/store link would refuse those writes. The
# directory is an out-of-store link into the repo, so those edits land
# here as reviewable diffs; the repo is assumed at ~/manager, the same
# assumption editors.nix makes.
#
# Rex never puts its CLI on PATH (inside its panes it only exports
# REX_BIN_DIR), yet the agent hooks from `rex skill setup` call bare `rex`
# and hide their failures. ~/.local/bin/rex links to the Versions/Current
# CLI, so every shell and hook finds it and Rex updates follow the link.
#
# Rex does not watch init.lua. A server that started before the file
# existed runs with no user bindings until told to reload, so every switch
# reloads it through the update-stable Versions/Current CLI. --autostart=false
# keeps a switch from starting a server that is not running.
#
# On login after reboot, launching Rex before /nix, /etc/static, and any
# host-declared external volumes (host.rexWaitVolumes) finish mounting causes
# restored panes to fall back to $HOME and miss Nix/Homebrew PATH entries.
# launchd.agents.rex-login gates startup with /bin/sh (on the OS volume, so
# it runs even before /nix mounts) and opens Rex.app once ready.

let
  rexCli = "${config.home.homeDirectory}/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex";
  waitVolumes = host.rexWaitVolumes or [ ];

  rexBootWaitCmd = lib.concatStringsSep "\n" (
    [
      "i=0"
      "while [ \"$i\" -lt 120 ] && { [ ! -d /nix/store ] || [ ! -e /etc/static/zshenv ]; }; do"
      "  /bin/sleep 0.25"
      "  i=$((i + 1))"
      "done"
    ]
    ++ lib.optionals (waitVolumes != [ ]) [
      "j=0"
      "while [ \"$j\" -lt 80 ]; do"
      "  ready=1"
      (lib.concatMapStringsSep "\n" (v: "  [ -d ${lib.escapeShellArg v} ] || ready=0") waitVolumes)
      "  [ \"$ready\" -eq 1 ] && break"
      "  /bin/sleep 0.25"
      "  j=$((j + 1))"
      "done"
    ]
    ++ [
      "if [ -d /Applications/Rex.app ] && ! /usr/bin/pgrep -x Rex >/dev/null 2>&1; then"
      "  /usr/bin/open -g -a /Applications/Rex.app"
      "fi"
    ]
  );
in
{
  xdg.configFile."rex".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/manager/modules/home-manager/assets/rex";

  home.file.".local/bin/rex".source = config.lib.file.mkOutOfStoreSymlink rexCli;

  launchd.agents.rex-login = {
    enable = true;
    config = {
      ProgramArguments = [
        "/bin/sh"
        "-c"
        rexBootWaitCmd
      ];
      RunAtLoad = true;
      ProcessType = "Background";
      StandardOutPath = "${config.home.homeDirectory}/Library/Logs/rex-login.log";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/rex-login.log";
    };
  };

  home.activation.rexConfigReload = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    if [ -x "${rexCli}" ]; then
      run "${rexCli}" --autostart=false config reload || echo "rex: server not running; it reads init.lua when it starts"
    fi
  '';
}
