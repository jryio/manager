{ host, ... }:

{
  imports = [
    ./packages.nix
    ./shell.nix
    ./fonts.nix
    ./gpg.nix
    ./ssh.nix
    ./git.nix
    ./tmux.nix
    ./ghostty.nix
    ./herdr.nix
    ./rex.nix
    ./omp.nix
    ./github.nix
    ./jujutsu.nix
    ./television.nix
    ./tig.nix
    ./monitoring.nix
    ./vale.nix
    ./editors.nix
    ./zed.nix
    ./ai-tools.nix
    ./inkling.nix
    ./pi.nix
    ./dock.nix
    ./menubar.nix
  ];

  home.username = host.username;
  home.homeDirectory = host.homeDirectory;
  home.stateVersion = host.homeStateVersion or "25.11";

  programs.home-manager.enable = true;
}
