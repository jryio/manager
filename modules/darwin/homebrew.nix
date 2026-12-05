{
  config,
  lib,
  pkgs,
  host,
  ...
}:
let
  cfg = config.homebrew;
  failedMarker = "${host.homeDirectory}/.local/state/manager/brew-bundle.failed";
  asUser = "sudo --user=${lib.escapeShellArg cfg.user} --set-home";
in
{
  # Same command nix-darwin runs, but one failing entry (an upstream tap that
  # no longer parses, a cask that needs a newer macOS, a network blip) no
  # longer aborts the rest of activation -- Home Manager, defaults, and the
  # /run/current-system switch still happen. It retries once, then leaves a
  # marker that ./install and scripts/audit.sh report.
  system.activationScripts.homebrew.text = lib.mkForce ''
    echo >&2 "Homebrew bundle..."
    if [ -f "${cfg.brewPrefix}/brew" ]; then
      brewBundle() {
        PATH="${cfg.brewPrefix}:${lib.makeBinPath [ pkgs.mas ]}:$PATH" \
          ${asUser} --preserve-env=PATH env ${cfg.onActivation.brewBundleCmd}
      }
      if brewBundle || { echo >&2 "brew bundle failed; retrying once..."; brewBundle; }; then
        ${asUser} rm -f ${lib.escapeShellArg failedMarker}
      else
        ${asUser} mkdir -p ${lib.escapeShellArg (dirOf failedMarker)}
        ${asUser} touch ${lib.escapeShellArg failedMarker}
        echo -e "\e[1;33mwarning: some Homebrew entries failed to install (see above); activation continues. scripts/audit.sh lists what is missing.\e[0m" >&2
      fi
    else
      echo -e "\e[1;31merror: Homebrew is not installed, skipping...\e[0m" >&2
    fi
  '';

  homebrew = {
    enable = true;

    onActivation = {
      autoUpdate = false;
      upgrade = false;
      cleanup = "none";
    };

    global.brewfile = false;

    # homebrew/{aliases,bundle,cask-versions,services} were removed 2026-07:
    # deprecated upstream and now empty (functionality migrated into brew
    # core), so tapping them fails on a fresh machine. They remain tapped
    # locally on AVA per cleanup = "none"; that is harmless.
    taps = [
      "anomalyco/tap"
      "can1357/tap"
      "docker/tap"
      "hashicorp/tap"
      "heroku/brew"
      "neovim/neovim"
      "oven-sh/bun"
      "rbenv/tap"
      "stripe/stripe-cli"
    ];

    brews = [
      "tuicr"
      "agent-browser"
      "argocd"
      "avro-tools"
      "awk"
      "ast-grep"
      "awscli"
      "bat"
      "beads" # issue tracker CLI (bd); replaces the deprecated steveyegge/beads/bd
      "black"
      "blueutil"
      # btop: Nix-managed via programs.btop in modules/home-manager/monitoring.nix (D5)
      "caddy"
      "can1357/tap/omp" # Oh My Pi; authored config will belong in a future Home Manager module
      "cask"
      "ccusage"
      "cloc"
      "cmake"
      "curl"
      "difftastic"
      "doctl"
      "dos2unix"
      "edencommon"
      "eksctl"
      "elixir"
      "exercism"
      "exiftool"
      "fd" # neovim picker + general search; a stale ~/.cargo/bin/fd 8.5.3 was 4x slower
      "figlet"
      "fluent-bit"
      "flyctl"
      "fontforge"
      "fzf"
      "gawk"
      # gh: Nix-managed via programs.gh in modules/home-manager/github.nix (D5)
      # git: Nix-managed via programs.git in modules/home-manager/git.nix (D5)
      "gitleaks"
      "git-spice" # stacked branches; `gs` alias + completion in home-manager/shell/completions.zsh
      "git-who"
      "gnupg"
      "gnuplot"
      "go-task"
      "gobject-introspection"
      "golangci-lint"
      "goreleaser"
      "gpsbabel"
      "graphviz"
      "grep"
      "grpcurl"
      "harper"
      "hashicorp/tap/vault"
      "helix"
      "helm"
      "heroku"
      "hf"
      # htop: Nix-managed via programs.htop in modules/home-manager/monitoring.nix (D5)
      "hugo"
      "hyperfine"
      "imagemagick"
      "iperf3"
      # jj: Nix-managed via programs.jujutsu in modules/home-manager/jujutsu.nix (D5)
      "jq"
      "lazygit"
      "macmon" # Apple Silicon power/thermal monitor
      "libass"
      "libffi"
      "libfido2"
      "libmagic"
      "librist"
      "markdownlint-cli"
      "mas" # declared so brew bundle's masApps calls use a current CLI (bundle now invokes `mas get`)
      "mintoolkit"
      "mise"
      "mosh"
      "mysql"
      "nmap"
      "nono" # capability-based sandbox shell for AI agents
      "nushell"
      "oha"
      "opentofu"
      "openvino"
      "oven-sh/bun/bun"
      "pinentry-mac"
      "pipx"
      "poppler"
      "portaudio"
      # postgresql@14 is disabled upstream; @17 is the supported line. AVA keeps
      # its @14 keg undeclared (scripts/audit.sh "retained") because the 41 GB
      # legacy cluster in var/postgresql@14 needs that binary to dump or upgrade.
      "postgresql@17"
      "powershell"
      "pre-commit"
      "prek"
      "pstree"
      "pyenv"
      "python-matplotlib"
      "rclone"
      "rbenv"
      "resvg"
      "rsync"
      "ripgrep" # backs the neovim file picker and its grep (modules/home-manager/assets/nvim-lazy)
      "sevenzip"
      "shared-mime-info"
      "shellcheck"
      "srt"
      "sshpass"
      "stripe/stripe-cli/stripe"
      # television: Nix-managed via programs.television in modules/home-manager/television.nix (D5)
      "tailscale"
      "tesseract"
      "tig"
      "toxiproxy"
      # tmux: Nix-managed via programs.tmux in modules/home-manager/tmux.nix (D5)
      "tree"
      "trivy"
      "trufflehog"
      "uv"
      # vale: Nix-managed via home.packages in modules/home-manager/vale.nix (D5)
      "vegeta"
      "vhs"
      "vim"
      "wget"
      "yarn"
      "yt-dlp"
      "z3"
      "zeromq"
      "zola"
    ];

    casks = [
      "1password-cli"
      "azure-cli" # moved from homebrew-core to a cask in 2026
      # AI tools: binaries/apps only. Their local state (~/.claude, ~/.claude.json,
      # ~/.codex, ~/Library/Application Support/Claude|Codex) is intentionally
      # unmanaged -- these files change too often to declare.
      # (claude-code CLI is NOT a cask: the native installer self-updates, the
      # cask does not -- see modules/home-manager/ai-tools.nix)
      "claude" # Claude Desktop (auto_updates: brew installs once, app updates itself)
      "clickhouse"
      "codex"
      "anomalyco/tap/hex" # on-device dictation
      "antigravity-cli" # replaces the deprecated gemini-cli formula
      "gcloud-cli"
      "ghostty"
      "gitify"
      "gpg-suite"
      "macfuse"
      "miniconda"
      # ngrok retired 2026-11-10: root `ngrok service` daemon removed and authtoken revoked.
      "openlogi" # local-first Logi Options+ alternative for HID++ devices (auto_updates)
      # powershell cask removed 2026-07: deleted upstream (Gatekeeper); the
      # `powershell` FORMULA above still provides pwsh. AVA's old cask install
      # stays per cleanup = "none".
      "codexbar" # menu-bar usage meter for Codex/Claude CLI sessions
      "timemachineeditor"
      "vagrant"
      "wireshark-app"
      "xquartz"
    ]
    # Daily-driver GUI apps: everything from the dock seed and the permissions
    # walkthrough that has a cask (names verified against the live cask index
    # 2026-07-28; mapping from .ai/inventory/applications-manual.txt). AVA
    # predates these as manual installs and sets `guiAppCasks = false` in its
    # host file until they are adopted (`brew install --cask --adopt/--force`);
    # fresh machines get them all. No cask exists for: Conductor, Mercury,
    # ZMK Studio, Geotag Photos Pro — those stay manual.
    ++ lib.optionals (host.guiAppCasks or true) [
      "1password"
      "backblaze"
      "bartender"
      "betterdisplay"
      "cap"
      "chatgpt"
      "choosy"
      "cleanshot"
      "copilot-money"
      "discord"
      "docker-desktop"
      "dropbox"
      "fantastical"
      "firefox"
      "google-chrome"
      "hazel"
      "hey"
      "httpie-desktop"
      "istat-menus"
      "keybase"
      "linear"
      "little-snitch"
      "lm-studio"
      "logi-options-plus"
      "macwhisper"
      "monitorcontrol"
      "mullvad-vpn"
      "notion"
      "notion-calendar"
      "obsidian"
      "ollama-app"
      "openin"
      "orbstack"
      "pdf-expert"
      "raycast"
      "rectangle"
      "rocket"
      "signal"
      "spotify"
      "sublime-text"
      "tableplus"
      "zed"
      "zoom"
      "zulip"
    ];

    # MAS installs need an interactive App Store sign-in and can hang or abort
    # the whole activation on a fresh machine (mas may block on auth). Hosts
    # can defer them with `masApps = false;` in hosts/<name>/default.nix and
    # re-enable (set true or remove the key) once sign-in is stable.
    masApps = lib.optionalAttrs (host.masApps or true) {
      "1Blocker" = 1365531024;
      "1Password for Safari" = 1569813296;
      "Adobe Lightroom" = 1451544217;
      "Amphetamine" = 937984704;
      "Anybox" = 1593408455;
      "Backgroundifier" = 1040333206;
      "Calca" = 635758264;
      "Cardhop" = 1290358394;
      "Color Picker" = 641027709;
      "Craft" = 1487937127;
      "Crypto Pro" = 980888073;
      "DaisyDisk" = 411643860;
      "Deliveries" = 924726344;
      "Flighty" = 1358823008;
      "Focused Work" = 1523968394;
      "Foodnoms" = 1479461686;
      "Instapaper Save" = 1481302432;
      "Liftin" = 1445041669;
      "Keynote" = 409183694;
      "Microsoft Excel" = 462058435;
      "Microsoft Word" = 462054704;
      "Noir" = 1592917505;
      "Pages" = 409201541;
      "Parcel Classic" = 639968404;
      "Photomator" = 1444636541;
      "PiPifier" = 1160374471;
      "Portal" = 1436994560;
      "Shortery" = 1594183810;
      "Slack" = 803453959;
      "Structured" = 1499198946;
      "Tailscale" = 1475387142;
      "TickTick" = 966085870;
      "Vimari" = 1480933944;
      "Xcode" = 497799835;
    };
  };
}
