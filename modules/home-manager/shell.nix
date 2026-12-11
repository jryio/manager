{
  config,
  lib,
  pkgs,
  ...
}:

let
  homeDir = config.home.homeDirectory;
  fzfTabPackage =
    if builtins.hasAttr "zsh-fzf-tab" pkgs then
      pkgs."zsh-fzf-tab"
    else if builtins.hasAttr "fzf-tab" pkgs then
      pkgs."fzf-tab"
    else
      throw "No fzf-tab package found in pkgs";

  # mkOrder layout (HM stages in parens, ours unparen'd):
  #   510  typeset/cdpath          [HM]
  #   520  NIX_PROFILES fpath      [HM]
  #   530  defaultKeymap bindkey   [HM]
  #   525  homebrew.zsh            <- brew shellenv, before compinit
  #   540  localVariables          [HM]
  #   550  completion-styles.zsh   <- fzf-tab zstyles, before compinit
  #   560  plugin path/fpath       [HM, fzf-tab]
  #   570  compinit                [HM]
  #   580  completions.zsh         <- compdef registrations, after compinit
  #   700  autosuggestion source   [HM]
  #   720  zsh-options.zsh         <- setopts, keybinds, take/mkcd
  #   750  git-aliases.zsh         <- vendored OMZ git plugin + helpers
  #   760  prune-branches.zsh      <- GitHub-aware interactive stale branch cleanup
  #   900  plugin sourcing         [HM, fzf-tab]
  #   910  history setopts         [HM]
  #   950  user setOptions         [HM, unused]
  #  1000  init.zsh                <- SSH agent, BUN, NVM, GPG, functions
  #         starship init zsh      [HM, default 1000]
  #  1010  mise.zsh                <- mise activate (after nvm so it wins its dirs)
  #  1020  herdr.zsh               <- hwt worktree + hlo relayout + per-repo layouts
  #  1030  darwin-rebuild.zsh      <- drs/drb, resolved at runtime not build time
  #  1040  kyutai-tts.zsh          <- speak: Gum interface over Kyutai TTS (MLX)
  #  1050  omp-config.zsh          <- import mutable OMP config into this repo
  #  1060  omp-commit.zsh          <- policy-bound OMP commit wrapper
  #  1070  inkling.zsh             <- ink: pi on Inkling 2 Mini via LM Studio
  zshInitContent = lib.mkMerge [
    (lib.mkOrder 525 (builtins.readFile ./shell/homebrew.zsh))
    (lib.mkOrder 526 ''
      # Homebrew shellenv prepends its bin directory. Keep Home Manager-owned
      # tools authoritative while retaining Homebrew-only commands on PATH.
      path=("${config.home.profileDirectory}/bin" $path)
    '')
    (lib.mkOrder 550 (builtins.readFile ./shell/completion-styles.zsh))
    (lib.mkOrder 580 (builtins.readFile ./shell/completions.zsh))
    (lib.mkOrder 720 (builtins.readFile ./shell/zsh-options.zsh))
    (lib.mkOrder 750 (builtins.readFile ./shell/git-aliases.zsh))
    (lib.mkOrder 760 (builtins.readFile ./shell/prune-branches.zsh))
    (lib.mkOrder 1000 (builtins.readFile ./shell/init.zsh))
    (lib.mkOrder 1010 (builtins.readFile ./shell/mise.zsh))
    (lib.mkOrder 1020 (builtins.readFile ./shell/herdr.zsh))
    (lib.mkOrder 1030 (builtins.readFile ./shell/darwin-rebuild.zsh))
    (lib.mkOrder 1040 (builtins.readFile ./shell/kyutai-tts.zsh))
    (lib.mkOrder 1050 (builtins.readFile ./shell/omp-config.zsh))
    (lib.mkOrder 1060 (builtins.readFile ./shell/omp-commit.zsh))
    (lib.mkOrder 1070 (builtins.readFile ./shell/inkling.zsh))
  ];
  # On macOS, /nix (Determinate APFS volume) and /etc/static (nix-darwin
  # activate-system) finish mounting a few seconds after GUI login. If
  # ~/.zshenv is a /nix/store symlink, any shell spawned in that window (such
  # as Rex restoring terminals at login) hits dangling symlinks for /etc/zshenv,
  # ~/.zshenv, ~/.zprofile, /etc/zshrc, and ~/.zshrc, drops into bare /bin/zsh
  # with PATH=/usr/bin:/bin:/usr/sbin:/sbin, and fails every resume command.
  #
  # Write ~/.zshenv as a regular file on the Data volume instead: when /nix is
  # already mounted it costs two stat checks; during early boot it waits for
  # /nix/store and /etc/static/zshenv, sources /etc/zshenv (which zsh skipped
  # while dangling), and then lets zsh continue normally into .zprofile/.zshrc.
  zshenvBootSafe = pkgs.writeText "zshenv-boot-safe" ''
    # Managed by Home Manager as a regular file (see modules/home-manager/shell.nix).
    if [[ ! -d /nix/store || ! -e /etc/static/zshenv ]]; then
      () {
        local -i i=0
        while (( i < 120 )) && [[ ! -d /nix/store || ! -e /etc/static/zshenv ]]; do
          /bin/sleep 0.25
          (( i++ ))
        done
      }
      [[ -o globalrcs && -r /etc/zshenv ]] && source /etc/zshenv
    fi

    ${config.home.file."${homeDir}/.zshenv".text}
  '';
in
{
  home.file."${homeDir}/.zshenv".enable = lib.mkForce false;

  home.activation.zshenvBootSafe = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    target="${homeDir}/.zshenv"
    tmp="$target.hm-tmp.$$"
    /usr/bin/install -m 0644 "${zshenvBootSafe}" "$tmp"
    /bin/mv -f "$tmp" "$target"
  '';

  programs.zsh = {
    enable = true;
    dotDir = homeDir;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    defaultKeymap = "emacs";

    envExtra = builtins.readFile ./shell/env.zsh;
    profileExtra = builtins.readFile ./shell/profile.zsh;
    initContent = zshInitContent;

    history = {
      size = 50000;
      save = 50000;
      extended = true;
      expireDuplicatesFirst = true;
      ignoreDups = true;
      ignoreSpace = true;
      share = true;
    };

    shellAliases = {
      n = "lazyvim";
      # LunarVim is gone; the LazyVim config IS ~/.config/nvim now, so this is
      # muscle memory rather than a different editor.
      lazyvim = "nvim";
      la = "ls -lah";
      irb = "irb --simple-prompt";
      lg = "lazygit";
      kk = "clear";
      z = "zed";
      htop = "btm";
      golint = "golangci-lint";
      ai = "ollama run";
      bgrep = "/usr/bin/grep --color=auto --exclude-dir={.bzr,CVS,.git,.hg,.svn}";
      gc = "git commit -v -S";
      gcob = "gco -b";
      gd = "git difftool";
      gdc = "git difftool --cached";
      grba = "LEFTHOOK=0 git rebase --abort";
      grbc = "LEFTHOOK=0 git rebase --continue";
      grbsign = "LEFTHOOK=0 git rebase --exec 'git commit --amend --no-edit -n -S' --update-refs -i";
      grbsign_auto = "LEFTHOOK=0 git rebase --gpg-sign --update-refs";
      ggpush = "git push -u origin $(git_current_branch)";
      grs = "git restore --staged";
      jjgi = "jj git init --colocate";
      jjst = "jj st";
      jjl = "jj log";
      jjn = "jj new";
      tx = "nocorrect tmux attach-session 2>/dev/null || tmux new-session";
      jqs = "jq -r '[path(..)|map(if type==\"number\" then \"[]\" else tostring end)|join(\".\")|split(\".[]\")|join(\"[]\")]|unique|map(\".\" + .)|.[]'";
      cc = "claude --dangerously-skip-permissions";
      cdx = "codex --dangerously-bypass-approvals-and-sandbox";
      herder = "herdr";
      # drs/drb are functions in shell/darwin-rebuild.zsh, not aliases: an alias
      # bakes the repo path and host name into ~/.zshrc at build time, so a
      # stale generation cannot be repaired with the very command that repairs it.
    };

    shellGlobalAliases = {
      "..." = "../..";
      "...." = "../../..";
      "....." = "../../../..";
    };

    plugins = [
      {
        name = "fzf-tab";
        src = fzfTabPackage;
        file = "share/fzf-tab/fzf-tab.plugin.zsh";
      }
    ];
  };

  programs.starship = {
    enable = true;
    enableZshIntegration = true;
    settings = {
      add_newline = true;
      command_timeout = 1000;

      format = lib.concatStrings [
        "$username"
        "$hostname"
        "$directory"
        "$git_branch"
        "$git_state"
        "$git_status"
        "$fill"
        "$cmd_duration"
        "$line_break"
        "$character"
      ];

      right_format = lib.concatStrings [
        "$status"
        "$jobs"
        "$direnv"
        "$nodejs"
        "$bun"
        "$golang"
        "$rust"
        "$python"
        "$haskell"
      ];

      character = {
        success_symbol = "[❯](bold green)";
        error_symbol = "[❮](bold red)";
        vimcmd_symbol = "[V](bold green)";
        vimcmd_replace_symbol = "[▶](bold magenta)";
      };

      username = {
        show_always = false;
        format = "[$user]($style)@";
        style_user = "yellow";
        style_root = "bold red";
      };

      hostname = {
        ssh_only = true;
        format = "[$hostname]($style) ";
        style = "yellow";
      };

      directory = {
        truncation_length = 3;
        truncation_symbol = "…/";
        truncate_to_repo = false;
        fish_style_pwd_dir_length = 1;
        repo_root_style = "bold blue";
        style = "blue";
        read_only = " ";
      };

      fill = {
        symbol = "─";
        style = "bright-black";
      };

      git_branch = {
        symbol = " ";
        format = "[$symbol$branch]($style) ";
        style = "magenta";
      };

      git_status = {
        format = "([\\[$ahead_behind$stashed$staged$modified$untracked$conflicted\\]]($style) )";
        ahead = "⇡\${count}";
        behind = "⇣\${count}";
        diverged = "⇡\${ahead_count}⇣\${behind_count}";
        stashed = "*\${count}";
        staged = "+\${count}";
        modified = "!\${count}";
        untracked = "?\${count}";
        conflicted = "~\${count}";
        style = "yellow";
      };

      git_state.format = "\\([$state( $progress_current/$progress_total)]($style)\\) ";

      cmd_duration = {
        min_time = 2000;
        format = "[ took $duration]($style) ";
        style = "yellow";
      };

      jobs = {
        symbol = "⚙ ";
        format = "[$symbol$number]($style) ";
        style = "blue";
        number_threshold = 1;
      };

      status = {
        disabled = false;
        symbol = "✘";
        format = "[$symbol $common_meaning$signal_name$maybe_int]($style) ";
        style = "red";
        pipestatus = true;
      };

      direnv = {
        disabled = false;
        format = "[direnv:$loaded/$allowed]($style) ";
      };

      nodejs = {
        format = "[$symbol($version )]($style)";
        symbol = " ";
        style = "green";
      };
      bun = {
        format = "[$symbol($version )]($style)";
        symbol = "🍞 ";
        style = "yellow";
      };
      golang = {
        format = "[$symbol($version )]($style)";
        symbol = " ";
        style = "cyan";
      };
      rust = {
        format = "[$symbol($version )]($style)";
        symbol = " ";
        style = "red";
      };
      python = {
        format = "[\${symbol}\${pyenv_prefix}(\${version} )(\\($virtualenv\\) )]($style)";
        symbol = " ";
        style = "yellow";
      };
      haskell = {
        format = "[$symbol($version )]($style)";
        symbol = " ";
        style = "magenta";
      };

      aws.disabled = true;
      gcloud.disabled = true;
      azure.disabled = true;
      kubernetes.disabled = true;
      docker_context.disabled = true;
      package.disabled = true;
      conda.disabled = true;
      ruby.disabled = true;
      java.disabled = true;
      php.disabled = true;
      scala.disabled = true;
      swift.disabled = true;
      dotnet.disabled = true;
      terraform.disabled = true;
      memory_usage.disabled = true;
      time.disabled = true;
    };
  };

  home.sessionPath = [
    "${homeDir}/.local/bin"
    "${homeDir}/go/bin"
  ];

  home.sessionVariables = {
    FZF_DEFAULT_COMMAND = "rg --files --hidden --smart-case --follow --glob '!.git/*'";
  };

  # speak runtime: Kyutai TTS generator + ASR verification harness, executed
  # via `uv run --script` (PEP 723 headers pin their Python dependencies).
  xdg.configFile."speak/kyutai-tts.py".source = ./assets/speak/kyutai-tts.py;
  xdg.configFile."speak/speak-verify.py".source = ./assets/speak/speak-verify.py;
}
