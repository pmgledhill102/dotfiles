# Dotfiles Cheatsheet

Repo: <https://github.com/pmgledhill102/dotfiles>

## Quick Commands

```bash
dotup                 # Update dotfiles, OMZ and plugins; ends with the version change (packages: brewup)
dotstatus             # Machine type, source path, commit and date last applied, pending changes
dotversion            # Version applied here (v52), latest on GitHub, how far behind
dotguide              # macOS: open the shortcut guide (dotguide md: in the terminal)
dotguide git push     # macOS: search the guide; a command you pick lands on the prompt
dotguide tip          # macOS: one Daily shortcut, as shown when a terminal opens
mytool | mdc          # Render piped markdown with aligned tables
chezmoi diff          # Preview what would change
chezmoi apply -v      # Apply changes
chezmoi edit ~/.zshrc # Edit a managed file
chezmoi add ~/.foo    # Start managing a new file
```

On Windows, `dotup` exists in PowerShell and does the dotfiles half only —
`chezmoi update --refresh-externals`, config-drift recovery, profile reload.
There is deliberately no `wingetup`: package **upgrades** are UniGetUI's job,
because it spans winget, npm, pip, cargo and .NET tools rather than winget
alone. Package **installs** stay declarative here, in `.chezmoi.toml`. See
[#271](https://github.com/pmgledhill102/dotfiles/issues/271).

Full documentation: <https://github.com/pmgledhill102/dotfiles#readme>
