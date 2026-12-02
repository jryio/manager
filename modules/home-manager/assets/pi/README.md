# pi customizations

Local pi packages, loaded from `~/.pi/agent/settings.json` `packages` by absolute path:

| Package | What it does |
|---|---|
| `packages/pi-vim` | Vim insert/normal modes for the editor. Bar cursor while inserting, block in normal mode, green/orange border, `❯` prompt. Emits the mode on `pi.events` channel `vim:mode`. |
| `packages/pi-statusline` | One-line oh-my-pi style footer: model · thinking, git, context %, cost, extension statuses, session name. `statusLine(options)` builds a variant. |
| `packages/pi-theme-equinox` | oh-my-pi's `dark-equinox` palette as the `equinox` theme. |
| `tools/tuicap` | Drives a TUI in a private tmux server: send keys, render the screen to PNG, and print raw escape codes (cursor shape, colors). |

Normal mode supports counts, `h l w b e W B E 0 ^ $ gg G f F t T`, `d c y` with those motions plus `dd cc yy`,
`x X D C s S r p P u i a I A o O`. `j`/`k` use the editor's own movement, so they browse history on the first and last line.
Escape in normal mode is pi's interrupt.

Test the vim engine: `bun test` in `packages/pi-vim`.

Inspect a TUI: `tuicap start s 120 30 pi`, `tuicap keys s Escape`, `tuicap snap s /tmp/s` (writes s.png, s.txt, s.ansi), `tuicap mark s` then `tuicap codes s`.
