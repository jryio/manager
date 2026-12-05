{
  config,
  inputs,
  pkgs,
  ...
}:

let
  # nixpkgs-unstable: Neovim, plus CLIs whose Homebrew taps stopped cloning.
  unstablePkgs = inputs.nixpkgs-neovim.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  heyPkgs = inputs.hey-cli.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  # Home Manager's profile must precede Homebrew so the Nix-built Neovim is
  # selected even while `cleanup = "none"` retains Homebrew's old binary.
  home.sessionPath = [ "${config.home.profileDirectory}/bin" ];

  home.packages = [
    pkgs.gum
    # hey-cli is not in nixpkgs; upstream's flake owns the Go toolchain pin and
    # vendor hash, so it keeps its own nixpkgs rather than following ours.
    heyPkgs.hey
    unstablePkgs.neovim
    # charmbracelet and yfedoseev taps fail to clone on current Homebrew. crush
    # is left out: unused since 2026-05, and as an unfree package the binary
    # cache lacks it, so every fresh install compiled it (~10 min).
    unstablePkgs.charm-freeze
    unstablePkgs.pdf-oxide
    pkgs.zig_0_15
  ];
}
