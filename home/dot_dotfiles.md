# Dotfiles Cheatsheet

Repo: <https://github.com/pmgledhill102/dotfiles>

## Quick Commands

```bash
dot                   # Version applied here, then every command and script
dot up                # Update dotfiles, OMZ and plugins; ends with the version change
dot up --all          # The same, then dot brew for the packages
dot status            # Version (v52), latest on GitHub, last applied, pending changes
dot guide             # macOS: open the shortcut guide (dot guide md: in the terminal)
dot guide git push    # macOS: search the guide; a command you pick lands on the prompt
dot guide tip         # macOS: one Daily shortcut, as shown when a terminal opens
mytool | mdc          # Render piped markdown with aligned tables
chezmoi diff          # Preview what would change
chezmoi apply -v      # Apply changes
chezmoi edit ~/.zshrc # Edit a managed file
chezmoi add ~/.foo    # Start managing a new file
```

On Windows, `dot` exists in PowerShell with `dot up` and `dot status`. `dot up` does the dotfiles half only —
`chezmoi update --refresh-externals`, config-drift recovery, profile reload.
There is deliberately no `wingetup`: package **upgrades** are UniGetUI's job,
because it spans winget, npm, pip, cargo and .NET tools rather than winget
alone. Package **installs** stay declarative here, in `.chezmoi.toml`. See
[#271](https://github.com/pmgledhill102/dotfiles/issues/271).

Full documentation: <https://github.com/pmgledhill102/dotfiles#readme>
