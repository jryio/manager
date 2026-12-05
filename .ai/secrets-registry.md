# Secrets registry

Every secret lives in 1Password (my.1password.com). None may enter this repo or
the Nix store; `scripts/check.sh` runs gitleaks over the full git history.

Three places a credential can live, best first:

1. **1Password** — the SSH agent (git auth, commit signing), `op run`/`op read`,
   or a 1Password Shell Plugin (`op plugin init <cli>`; `init.zsh` sources the
   generated `~/.config/op/plugins.sh`, which holds aliases only).
2. **macOS keychain** — CLIs whose own login stores the token there.
3. **Plaintext login cache** — a token the CLI wrote to a dotfile. Move these
   to (1) where a plugin exists.

## Consumers (audited on AVA 2026-12-05; counts only, values never read out)

| Consumer | Where the credential lives | Status | Next step |
| --- | --- | --- | --- |
| git SSH + commit signing | 1Password SSH agent | done | — |
| GPG signing key | `~/.gnupg`; backup is the 1Password document "GPG signing key" | done on AVA | create the backup once: `gpg --export-secret-keys --armor 715CED2327899E28 \| op document create - --title "GPG signing key" --file-name gpg-715CED2327899E28.asc`; `./install` restores it on new machines |
| `gh` | macOS keychain (`hosts.yml` has no token) | done | — |
| `docker` | macOS keychain (`credsStore = osxkeychain`, no inline auths) | done | — |
| `hey` | macOS keychain | done | — |
| `gcloud`/`gsutil` | gcloud credential DB; `~/.boto` holds no secret keys | login cache | re-login on a new machine |
| `az` | MSAL token cache in `~/.azure` | login cache | re-login on a new machine |
| `doctl` | plaintext `access-token` in `~/Library/Application Support/doctl/config.yaml` (2024) | **move** | `op plugin init doctl`, then delete the token line |
| `flyctl` | plaintext `access_token` in `~/.fly/config.yml` | **move** | `op plugin init flyctl` |
| `vault` | `~/.vault-token` (short-lived, from `vault login`) | login cache | optional `op plugin init vault` |
| `kubectl` | one inline token in `~/.kube/config` | login cache | prefer exec-based auth (`aws eks`/`doctl`) per cluster |
| `heroku`, `stripe` | no credential on disk | — | `op plugin init heroku` / `stripe` when next used |
| Anthropic / OpenAI / Gemini API keys | not exported by any managed shell file | done | `op run --env-file` when a script needs one |

## Out of scope

- sops-nix, agenix, age, GPG-encrypted env files.
