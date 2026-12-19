# Remove the agent config from ~/.claude on native Windows, once.
#
# Native Windows is not an agent surface: agent work on the Windows PC runs in
# WSL, which has its own profile, or in cloud sessions. So the .claude
# external skips Windows (.chezmoiexternal.toml.tmpl). chezmoi never removes a
# target whose source went away, so a machine that applied it earlier keeps
# the payload, including a CLAUDE.md written for macOS. This removes it.
#
# ~/.claude is shared with Claude Code's own state (projects, sessions,
# history.jsonl, settings.local.json, ...). Only the entries below are the
# external's, and only they are removed. The list is the same as
# run_once_remove-claude-config-nonpersonal.sh.tmpl's, and
# scripts/test-claude-payload-lists.sh fails if the two differ.
#
# Exits 0 unconditionally: a path that cannot be removed must never fail a
# chezmoi apply.

$claudeDir = Join-Path $HOME ".claude"
if (-not (Test-Path -LiteralPath $claudeDir -PathType Container)) { exit 0 }

$entries = @(
    '.claude-plugin'
    'AGENTS.md'
    'bin'
    'CLAUDE.md'
    'commands'
    'conformance'
    'hooks'
    'retired-paths'
    'rules'
    'settings.json'
    'settings.json.md'
    'skills'
    'standards'
)

$removed = 0
foreach ($entry in $entries) {
    $target = Join-Path $claudeDir $entry
    if (Test-Path -LiteralPath $target) {
        try {
            Remove-Item -LiteralPath $target -Recurse -Force -ErrorAction Stop
            Write-Host "  removed ~/.claude/$entry"
            $removed++
        } catch {
            Write-Warning "remove-claude-config-windows: could not remove ${target}: $_"
        }
    }
}

if ($removed -gt 0) {
    Write-Host "==> Removed $removed agent config path(s) from ~/.claude (native Windows takes none)."
    Write-Host "    Claude Code's own state (projects, sessions, history, ...) left intact."
}
exit 0
