{ lib, ... }:
let
  # Captured from AVA's `pmset -g custom`. nix-darwin's power.sleep options
  # apply one value to every power source, so the two profiles are set here.
  battery = "displaysleep 5 sleep 25 disksleep 10 powernap 0 lessbright 1 womp 0";
  charger = "displaysleep 5 sleep 1 disksleep 0 powernap 1 womp 1";
in
{
  system.activationScripts.postActivation.text = lib.mkAfter ''
    echo "applying power settings..." >&2
    /usr/bin/pmset -c ${charger}
    # Desktops have no battery profile; pmset -b would fail there.
    if /usr/bin/pmset -g batt | /usr/bin/grep -q InternalBattery; then
      /usr/bin/pmset -b ${battery}
    fi
  '';
}
