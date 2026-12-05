{ ... }:
{
  # Tighter menu-bar icon spacing so Bartender's visible set fits beside the
  # notch. macOS reads these from the -currentHost (ByHost) global domain,
  # which nix-darwin's NSGlobalDomain options do not write.
  targets.darwin.currentHostDefaults.NSGlobalDomain = {
    NSStatusItemSpacing = 6;
    NSStatusItemSelectionPadding = 6;
  };
}
