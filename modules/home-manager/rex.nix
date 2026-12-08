{ config, lib, ... }:

# Home Manager module for Rex (https://www.superlogical.com/rex).
#
# Rex Beta.app is a manual install with a self-updating server, so this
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

let
  rexCli = "${config.home.homeDirectory}/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex";
in
{
  xdg.configFile."rex".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/manager/modules/home-manager/assets/rex";

  home.file.".local/bin/rex".source = config.lib.file.mkOutOfStoreSymlink rexCli;

  home.activation.rexConfigReload = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    if [ -x "${rexCli}" ]; then
      run "${rexCli}" --autostart=false config reload || echo "rex: server not running; it reads init.lua when it starts"
    fi
  '';
}
