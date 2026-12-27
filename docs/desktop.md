# Drive a local or remote Mac

Run [Manager’s desktop command](../scripts/desktop) from the checkout on your
control machine. Omit `--host` for this desktop. For a remote Mac use an
[OpenSSH alias](https://man.openbsd.org/ssh_config) or `user@hostname`.
The destination needs Python 3, a logged-in desktop and Peekaboo. The SSH
user must own the active desktop. No checkout or custom SSH wrapper is required there.

## Prepare each desktop user once

From Manager in that Mac’s desktop session, run the installer. In Peekaboo.app
approve [Screen Recording and Accessibility](https://github.com/openclaw/Peekaboo/blob/v4.11.1/docs/permissions.md).
Approve Events for typing. Reopen the app after granting access.

```bash
scripts/install-peekaboo.sh
scripts/desktop peek permissions status
scripts/desktop setup --guide
```

## Connect from another machine

Set the destination in your shell. Confirm the hostname and both usernames
before interacting. Use the same SSH profile you use for ordinary logins.

```bash
printf 'SSH alias or user@host: '
read -r target
ssh "$target" 'hostname; id -un; stat -f %Su /dev/console'
desktop=(scripts/desktop --host "$target")
"${desktop[@]}" peek bridge status
"${desktop[@]}" peek permissions status
"${desktop[@]}" setup
```

For a separate SSH config, add `--ssh-config "$config"` before the tool name.
If the bridge is offline, run `ssh "$target" 'open -g "$HOME/Applications/Peekaboo.app"'`.
After a reboot, unlock FileVault locally if prompted.

## Inspect, act and verify

```bash
"${desktop[@]}" peek app launch --bundle-id com.apple.calculator --foreground --wait-ready
"${desktop[@]}" wait com.apple.calculator button Equals --timeout 20
"${desktop[@]}" peek see --app Calculator --fresh --tree --no-screenshot
"${desktop[@]}" textedit                    # inspect New Document width
"${desktop[@]}" textedit --round-trip       # temporarily change, verify and restore
```

The [TextEdit example](../scripts/textedit-settings.py) expects English UI and
the New Document tab selected. Use fresh snapshots after every action. Inspect
unexpected dialogs before retrying. Remote helpers run from a temporary folder
on the destination. Interactive onboarding runs locally on the target Mac.
See [first-run setup](gui-setup.md) for profiles, licenses and sign-in.
