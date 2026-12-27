# First-run app setup on GROT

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
python3 setup.py --apply --policy grot.json openin orbstack ollama-app
```

[The profile](../scripts/gui/grot.json) records seven observed choices for
OpenIn 4.5.3, OrbStack 2.3.2 and Ollama 0.40.26. Check the update preferences
before applying elsewhere. Only boolean settings in the allowlist are accepted.
The runner reads the current state before clicking and checks the value again.
Unknown versions, missing controls and unexpected dialogs require review.
Rerun after completing a manual step. No URL handler is selected by the runner.

## License and login handoff

```bash
# Use a Mac where the intended account is already available to the CLI.
python3 setup.py --licenses-only --onepassword my.1password.com
# On the target, if the CLI is connected to that account
python3 setup.py --guide --onepassword my.1password.com choosy openin macwhisper
```

[1Password item list](https://developer.1password.com/docs/cli/reference/management-commands/item/)
matches titles in Software License, Secure Note and Login. Output contains
counts only. A match does not prove entitlement. Check the publisher, device
allowance and account locally. Use 1Password directly for secrets and confirm
activation in the app. Never put a key in JSON, terminal arguments or screenshots.

For the current GROT installation, the standalone runner is also available at
`~/.local/share/manager/gui/setup.py` on GROT. This copy is independent of the
checkout. Run `python3 scripts/gui/test_setup.py` from Manager for offline tests.
