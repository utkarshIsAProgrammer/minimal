# Migrating from VS Code to Minimal

## Keymap cheat sheet

| VS Code | Minimal | Notes |
|---|---|---|
| Ctrl+S | Ctrl+S | Save |
| Ctrl+P | Ctrl+P | Quick open |
| Ctrl+Shift+P | Ctrl+Shift+P | Command palette |
| Ctrl+F | Ctrl+F | Find |
| Ctrl+H | Ctrl+H | Find & replace |
| Ctrl+G | Ctrl+G | Go to line |
| Ctrl+Click / F12 | Ctrl+Click / F12 / gd | Go to definition (all languages & stdlib) |
| Shift+F12 | Shift+F12 / gr | Find references |
| F2 | F2 | Rename symbol |
| Ctrl+. | Ctrl+. | Quick fix / code actions |
| Ctrl+Shift+F | Ctrl+Shift+F | Search across files |
| Ctrl+` | Ctrl+` | Toggle terminal |
| Ctrl+B | Ctrl+B | Toggle sidebar |
| Ctrl+Shift+E | Ctrl+Shift+E | Explorer |
| Ctrl+Shift+G | Ctrl+Shift+G | Source control |
| Ctrl+Shift+D | Ctrl+Shift+D | Debug |
| Ctrl+Shift+X | Ctrl+Shift+X | Extensions (n/a) |
| Ctrl+, | Ctrl+, | Settings |
| Ctrl+K Ctrl+S | Ctrl+K Ctrl+S | Keyboard shortcuts |
| Ctrl+W | Ctrl+W | Close editor |
| Ctrl+Tab | Ctrl+Tab | Next tab |
| Ctrl+Shift+Tab | Ctrl+Shift+Tab | Prev tab |
| Alt+Up/Down | Alt+Up/Down | Move line |
| Shift+Alt+Up/Down | Shift+Alt+Up/Down | Copy line |
| Alt+Click | Alt+Click | Add / remove cursor |
| Ctrl+D | Ctrl+D | Add selection to next match |
| Ctrl+Shift+L | Ctrl+Shift+L | Select all occurrences |
| Ctrl+/ | Ctrl+/ | Toggle comment |
| Ctrl+Shift+K | Shift+Del | Delete line |
| Home/End | Home/End | Line start/end |
| Ctrl+Home/End | Ctrl+Home/End | File start/end |
| Ctrl+Shift+Left/Right | Ctrl+Shift+Left/Right | Select word |

## Settings import

Minimal stores settings as JSON preferences. There is no automatic VS Code settings
import yet; copy values manually via `:Settings`. Snippets live in
`~/.config/minimal/snippets/<lang>.json` in VS Code snippet format, so you can copy
your VS Code snippet files directly.

## Keybindings import/export

Use `:ExportKeybindings` / `:ImportKeybindings` with a JSON file of overrides.

## Differences to know

- Minimal is insert-first (no Normal mode by default). Toggle Modal Vim Mode with `Alt+;` (stable, not experimental).
- Extensions: no marketplace; use the Lua config and curated plugins.
- Debugging: DAP with launch.json support (`.vscode/launch.json` is read automatically).
- Remote dev: use `:SshMount` (SSHFS) to mount remote folders locally, or `:SshConnect <host>` to run a remote session in the terminal drawer. There is no VS Code-style Remote-SSH extension, and no terminal frontend.
- Notebooks / settings sync are not yet supported.

## OS-level Alt key conflicts
Some desktop environments and window managers (GNOME, KDE, Windows) intercept
Alt-based shortcuts (Alt+Tab, Alt+F4, Alt+Space, etc.). Minimal cannot override
the OS, so those grabs will win. Options:
- Disable the conflicting WM shortcut in your OS settings.
- Enable "Disable Alt Shortcuts" in Minimal Settings (Appearance) to skip
  registering Alt-based keybinds entirely, then rely on Ctrl/Leader alternatives.
- Use the Leader-based and Ctrl-based equivalents listed in the cheatsheet.

## OS-specific Alt key setup
- GNOME: Settings → Keyboard → Keyboard Shortcuts → disable "Switch applications" (Alt+Tab) or remap to Super+Tab; disable "Show the run command prompt" (Alt+F2).
- KDE: System Settings → Shortcuts → disable Alt-based window actions; remap Alt+F4 if desired.
- Windows: Alt+Tab/Alt+F4 are reserved; use Ctrl/Leader alternatives or disable via registry/group policy (advanced).
- After changes, enable "Disable Alt Shortcuts" in Minimal if conflicts persist, then use :AltShortcuts for fallbacks.
