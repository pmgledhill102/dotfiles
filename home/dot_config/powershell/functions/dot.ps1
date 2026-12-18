# dot: the dotfiles' own commands on Windows (dot, dot up, dot status)
#
# Windows counterpart to ~/.config/zsh/functions/dot.zsh, covering only what
# exists here: up and status. dot up keeps the zsh side's most important
# property: it does not touch packages. An unguarded
# package install here would fire on every chezmoi update, which is the trap
# ADR-0005's dot up/dot brew split exists to prevent.
#
# There is deliberately NO Windows counterpart to dot brew (dotfiles#271). On
# macOS, Homebrew *is* the package manager, so dot brew is a complete answer. On
# Windows it would cover winget only, while this machine also carries global
# npm packages, uv/Python tooling, cargo via Rustup and .NET SDK tools — so a
# "wingetup" would look symmetrical with macOS while covering a fraction of
# what dot brew does. UniGetUI owns upgrades here instead; it spans all of those
# sources, and upgrading on a desktop is a discretionary act better done
# somewhere you can see what is changing.
#
# What stays declarative in this repo is the part that has to be: the package
# list and the pins in .chezmoi.toml, applied by
# run_once_install-packages-windows.ps1 on a fresh machine. Install is
# reproducible; upgrade is a judgement call.

function Invoke-DotUp([string[]]$Rest) {
    if ($Rest -contains '-h' -or $Rest -contains '--help') {
        Write-Host "usage: dot up"
        Write-Host "Pulls and applies the dotfiles, then reloads this profile. Packages"
        Write-Host "are left to UniGetUI on Windows."
        return
    }
    if ($Rest.Count -gt 0) {
        Write-Host "dot up: unknown option: $($Rest[0]) (try dot help up)" -ForegroundColor Red
        return
    }

    Write-Host "==> Updating dotfiles..." -ForegroundColor Cyan

    if (-not (Get-Command chezmoi -ErrorAction SilentlyContinue)) {
        Write-Host "dot up: chezmoi is not installed or not in PATH." -ForegroundColor Red
        return
    }

    # --init regenerates chezmoi.toml from .chezmoi.toml.tmpl before applying,
    # so a pull that changes the config template applies once, with the fresh
    # config. Non-interactive: promptChoiceOnce reuses the stored answers. It
    # replaces a detect-the-warning-then-re-apply recovery that ran every
    # changed script twice (#461).
    #
    # --refresh-externals forces chezmoi externals (agentic-coding-config,
    # mounted at ~/.claude/) to re-fetch, bypassing their 168h refreshPeriod.
    # Without it a plain update re-applies the cached archive, so a merge
    # upstream can take up to a week to arrive. Cheap for a repo this small.
    #
    # No -v: verbose prints a full unified diff of every changed file, which
    # buries the run.
    chezmoi update --init --refresh-externals
    $applied = $LASTEXITCODE

    Write-Host "`n==> Reloading PowerShell profile..." -ForegroundColor Cyan
    if (Test-Path $PROFILE) {
        # Dot-sourcing re-runs the profile in the current scope, which
        # re-imports every function in ~/.config/powershell/functions/ —
        # including any that only arrived in the update that just ran.
        . $PROFILE
        Write-Host "Profile reloaded."
    } else {
        Write-Host "No profile at $PROFILE - skipping reload." -ForegroundColor Yellow
    }

    if ($applied -eq 0) {
        Write-Host "`n==> All updates complete." -ForegroundColor Green
    } else {
        Write-Host "`n==> Finished, but chezmoi update failed (exit $applied)." -ForegroundColor Yellow
    }
    Write-Host "Packages are not touched by dot up - UniGetUI owns upgrades on Windows (#271)." -ForegroundColor DarkGray
}


# The source clone's version: the first-parent commit count of the published
# main, the same number the zsh side shows. "v?" when it cannot be counted.
function Get-DotVersion([string]$Src, [string]$Rev) {
    $shallow = git -C $Src rev-parse --is-shallow-repository 2>$null
    if ($shallow -eq 'false') {
        $n = git -C $Src rev-list --count --first-parent $Rev 2>$null
        if ($LASTEXITCODE -eq 0 -and $n) { return "v$n" }
    }
    return 'v?'
}

function Get-DotSource {
    if (-not (Get-Command chezmoi -ErrorAction SilentlyContinue)) { return $null }
    $src = chezmoi source-path 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $src -or -not (Test-Path $src)) { return $null }
    return $src
}

# The headline: this machine's version against the latest main this clone
# knows of. Windows has no apply record, so "this machine" is the clone's HEAD.
function Write-DotHeadline([string]$Src) {
    $head = git -C $Src rev-parse HEAD 2>$null
    $latest = git -C $Src rev-parse --verify --quiet origin/main 2>$null
    Write-Host -NoNewline "dotfiles $(Get-DotVersion $Src $head)"
    if ($latest -and $head -ne $latest) {
        git -C $Src merge-base --is-ancestor $head $latest 2>$null
        if ($LASTEXITCODE -eq 0) {
            $behind = git -C $Src rev-list --count --first-parent "$head..$latest" 2>$null
            Write-Host "  $behind behind: run dot up" -ForegroundColor Yellow
        } else {
            Write-Host "  not on main: dot up will reset it" -ForegroundColor Yellow
        }
    } elseif ($latest) {
        Write-Host "  up to date" -ForegroundColor Green
    } else {
        Write-Host ""
    }
}

function Invoke-DotStatus([string[]]$Rest) {
    $offline = $Rest -contains '--offline'
    if ($Rest -contains '-h' -or $Rest -contains '--help') {
        Write-Host "usage: dot status [--offline]"
        Write-Host "Shows the dotfiles version here, the latest on GitHub, and changes"
        Write-Host "chezmoi would make. --offline skips the fetch."
        return
    }
    $src = Get-DotSource
    if (-not $src) { Write-Host "dot: cannot find the chezmoi source directory" -ForegroundColor Red; return }
    if (-not $offline) {
        $env:GIT_TERMINAL_PROMPT = '0'
        git -C $src fetch --quiet --no-tags origin '+refs/heads/main:refs/remotes/origin/main' 2>$null
        if ($LASTEXITCODE -ne 0) {
            Write-Host '  could not reach GitHub: "latest" is as of the last fetch' -ForegroundColor DarkGray
        }
    }
    Write-DotHeadline $src
    Write-Host ""
    Write-Host "  Source       $src" -ForegroundColor DarkGray
    $pending = @(chezmoi status 2>$null)
    if ($pending.Count -gt 0) {
        Write-Host "  Pending      $($pending.Count) file(s) differ from the source" -ForegroundColor Yellow
        foreach ($line in $pending) { Write-Host "                 $line" }
    } else {
        Write-Host "  Pending      none" -ForegroundColor DarkGray
    }
}

function Write-DotList {
    $src = Get-DotSource
    if ($src) { Write-DotHeadline $src } else { Write-Host "dotfiles  no chezmoi source found" -ForegroundColor Yellow }
    Write-Host ""
    Write-Host "Dotfiles" -ForegroundColor Cyan
    Write-Host "  up          pull and apply the dotfiles, reload this profile"
    Write-Host "  status      version, latest on GitHub, pending changes"
    Write-Host ""
    Write-Host "dot help <command> for its options, dot --version for the number" -ForegroundColor DarkGray
}

function dot {
    $cmd = if ($args.Count -gt 0) { [string]$args[0] } else { '' }
    $rest = @($args | Select-Object -Skip 1)
    switch -CaseSensitive ($cmd) {
        '' { Write-DotList; return }
        { $_ -in 'help', '-h', '--help' } {
            switch ([string]$rest[0]) {
                '' { Write-DotList }
                'up' { Invoke-DotUp @('--help') }
                'status' { Invoke-DotStatus @('--help') }
                default { Write-Host "dot: no command '$($rest[0])'. Run dot for the list." -ForegroundColor Red }
            }
            return
        }
        { $_ -in 'version', '--version' } {
            $src = Get-DotSource
            if ($src) { "dotfiles $(Get-DotVersion $src (git -C $src rev-parse HEAD 2>$null))" }
            else { Write-Host "dot: cannot find the chezmoi source directory" -ForegroundColor Red }
            return
        }
        'up' { Invoke-DotUp $rest; return }
        'status' { Invoke-DotStatus $rest; return }
        default {
            # A call shaped like Graphviz's goes to that program when it is
            # installed: an option that is not ours, or a file.
            $gv = Get-Command dot -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($gv -and ($cmd.StartsWith('-') -or (Test-Path -LiteralPath $cmd -PathType Leaf))) {
                & $gv.Source @args
                return
            }
            Write-Host "dot: no command '$cmd'. Run dot for the list." -ForegroundColor Red
        }
    }
}
