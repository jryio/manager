{ config, lib, ... }:

# Inkling 2 Mini as a local pi coding agent, served by LM Studio. `ink` lives in shell/inkling.zsh.
# models.json is seeded once and then user-owned, like the OMP config.
let
  modelsPath = "${config.home.homeDirectory}/.pi/agent/models.json";
  seed = ./assets/inkling/pi-models.json;
in
{
  xdg.configFile."inkling/code-prompt.md".source = ./assets/inkling/code-prompt.md;

  home.activation.piModelsSeed = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -e "${modelsPath}" ]; then
      /bin/mkdir -p "$(/usr/bin/dirname "${modelsPath}")"
      /usr/bin/install -m 0644 "${seed}" "${modelsPath}"
    fi
  '';
}
