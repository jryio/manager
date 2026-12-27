# First-run app setup

Run from the active Mac desktop after signing in. For a new machine, use
`./install --gui-setup` in place of the normal install. This runs the existing
bootstrap and permissions walkthrough, installs the signed Peekaboo app and
CLI, then offers each [catalog entry](../scripts/gui/apps.json) individually.
Use the commands below to resume without another system switch.

```bash
# From Manager on the target desktop
scripts/install-peekaboo.sh
# Finish the app's macOS permissions locally, then inspect running apps
python3 scripts/gui/setup.py
python3 scripts/gui/setup.py --guide choosy openin hex little-snitch
```

In the guide, Enter opens the app, s skips and q exits. The guide offers
Settings when available. Review activation, terms and permissions in the app.
A window or a sign-in button alone cannot verify configuration. Menu bar
apps may need to be opened from their status icon. If Homebrew failed, run
`scripts/audit.sh` and compare receipts with actual bundles before reinstalling.

## Replay reviewed steps

```bash
cd scripts/gui
# Inspect the welcome screens. Only --apply advances a reviewed screen.
python3 setup.py --launch openin ollama-app
python3 setup.py --apply openin ollama-app
# Preview actual settings, then reconcile the reviewed profile
python3 setup.py --settings openin orbstack ollama-app
python3 setup.py --apply --policy example.json openin orbstack ollama-app
```

[The profile](../scripts/gui/example.json) records seven observed choices for
OpenIn 4.5.3, OrbStack 2.3.2 and Ollama 0.40.26. Check the update preferences
before applying elsewhere. Only boolean settings in the allowlist are accepted.
The runner reads the current state before clicking and checks the value again.
Unknown versions, missing controls and unexpected dialogs require review.
Rerun after completing a manual step. No URL handler is selected by the runner.

## License and login handoff

```bash
# Use a Mac where the intended account is already available to the CLI.
op account list
printf '1Password account ID or sign-in address: '
read -r account
python3 setup.py --licenses-only --onepassword "$account"
# On the target, if the CLI is connected to that account
python3 setup.py --guide --onepassword "$account" choosy openin macwhisper
```

[1Password item list](https://developer.1password.com/docs/cli/reference/management-commands/item/)
matches titles in Software License, Secure Note and Login. Output contains
counts only. A match does not prove entitlement. Check the publisher, device
allowance and account locally. Use 1Password directly for secrets and confirm
activation in the app. Never put a key in JSON, terminal arguments or screenshots.

## Use a different Mac or user

Run the [desktop command](desktop.md) from the checkout on your control machine.
The bundled example is opt-in. For a custom profile, copy the example to a private
file on the target and use `--policy` with that file’s path instead of `--example`.
Keep credentials out of settings profiles. The runner checks both `~/Applications`
and `/Applications` and pauses on duplicate bundles.

```bash
# From the repository root, with the SSH destination set in the desktop guide
scripts/desktop --host "$target" setup --settings openin orbstack ollama-app
scripts/desktop --host "$target" setup --apply --example openin orbstack ollama-app
```

See [host configuration](../hosts/README.md) for per-machine package selection.
Run `python3 scripts/gui/test_setup.py` from Manager for offline tests.
