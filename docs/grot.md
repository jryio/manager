# Drive GROT from AVA

Run these commands **on AVA, from the Manager checkout**. The local `ssh-grot` wrapper uses
[OpenSSH over Tailscale](https://man.openbsd.org/ssh_config)
with a pinned host key and the [1Password SSH agent](https://developer.1password.com/docs/ssh/agent/).
`grot-peek` forwards arguments to the signed [Peekaboo GUI Bridge](https://github.com/openclaw/Peekaboo/blob/v4.11.1/docs/bridge-host.md)
in GROT’s logged-in desktop. These wrappers live in AVA’s `~/.local/bin` outside Manager.
Keep keys, passwords, screenshots and raw UI trees out of Git and shell arguments.

## Check the connection

```bash
command -v ssh-grot grot-peek
ssh-grot 'hostname; id -un; stat -f %Su /dev/console; sw_vers -productVersion'
grot-peek bridge status
grot-peek permissions status
```

Expect GROT and matching SSH and console users. On a missing socket, run
`ssh-grot 'open -g "$HOME/Applications/Peekaboo.app"'` and recheck. For a fresh Apple Silicon
desktop, run [the pinned installer](../scripts/install-peekaboo.sh) **there** as the console user.
Approve [Screen Recording and Accessibility](https://github.com/openclaw/Peekaboo/blob/v4.11.1/docs/permissions.md)
for Peekaboo.app and Events for typing. Reopen if prompted. After reboot, unlock FileVault locally.

For a clean per-user test, run these **inside the test desktop**, pausing for grants.
A second account shares system packages. Use [Tart](../scripts/test-fresh-vm.sh) for a full rebuild.

```bash
scripts/install-peekaboo.sh
scripts/textedit-settings.py --round-trip
```

## Inspect, act once, then verify

```bash
grot-peek window list --app Rex
grot-peek menu list --app Rex --json | grep 'Full Screen'
# Only if the target window is active and the menu says Enter Full Screen
grot-peek menu click --app Rex --item 'Enter Full Screen'
grot-peek menu list --app Rex --json | grep 'Exit Full Screen'
```

[TextEdit example](../scripts/textedit-settings.py) opens Settings with New Document selected, finds the
Width field, [sets its value](https://github.com/openclaw/Peekaboo/blob/v4.11.1/docs/commands/set-value.md)
and checks it after closing and reopening Settings. Use English UI with New Document selected. Choose one mode.

```bash
scripts/textedit-settings.py --grot                 # inspect only
scripts/textedit-settings.py --grot --round-trip    # test and restore
scripts/textedit-settings.py --grot --width 100      # keep 100 characters
```

## First-run workflows

1. Check [host flags](../hosts/GROT/default.nix) before [package installation](../modules/darwin/homebrew.nix).
   GROT defers App Store apps. Check the actual bundle and version even if activation succeeded.
2. Prefer managed settings. For GUI-only steps, wait for the exact app, window, role and label.
   Use fresh snapshots after each action. Stop on unknown dialogs, changed layouts or multiple matches.
   A timeout can follow a successful click. Read back the result before retrying.
3. Handle sign-in and consent locally via the [permissions walkthrough](../scripts/permissions-walkthrough.sh).
   Reconcile [login items](../scripts/login-items.sh) once. Preserve [Dock order](../modules/home-manager/dock.nix).

```bash
ssh-grot 'test ! -e "$HOME/.local/state/manager/brew-bundle.failed" || echo "Review Homebrew failures"'
grot-peek app launch --bundle-id com.apple.calculator --foreground --wait-ready
scripts/wait-for-app.py com.apple.calculator button Equals --timeout 20
grot-peek see --app Calculator --fresh --tree --no-screenshot
```
