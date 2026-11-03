{ config, ... }:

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
# Rex does not watch the file: run `rex config reload` (or Reload Config
# in Rex) after editing, and after a switch that changes it.

{
  xdg.configFile."rex".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/manager/modules/home-manager/assets/rex";
}
