#!/bin/bash
# auto-checkpoint.sh
# Called by Claude Code Stop and PreCompact hooks.
# Commits tracked changes in the active git repo, then backs up
# ~/.claude/CLAUDE.md, memory files, and config files to the workspace repo.

WORKSPACE_REPO="{{WORKSPACE}}"
WORK_DIR="${CLAUDE_WORKING_DIRECTORY:-$WORKSPACE_REPO}"

# Walk up from WORK_DIR to find nearest git root
dir="$WORK_DIR"
while [[ "$dir" != "/" && -n "$dir" ]]; do
    if [[ -d "$dir/.git" ]]; then
        cd "$dir" || break
        status=$(git status --porcelain 2>/dev/null)
        if [[ -n "$status" ]]; then
            git add -u 2>/dev/null
            timestamp=$(date '+%Y-%m-%d %H:%M')
            git commit -m "Auto-checkpoint ($timestamp)" --no-verify 2>/dev/null
        fi
        ahead=$(git rev-list --count "@{u}..HEAD" 2>/dev/null || echo 0)
        [[ "${ahead:-0}" -gt 0 ]] && git push 2>/dev/null
        break
    fi
    dir=$(dirname "$dir")
done

# Backup ~/.claude/CLAUDE.md -> workspace repo as global-CLAUDE.md
claude_md_src="$HOME/.claude/CLAUDE.md"
claude_md_dst="$WORKSPACE_REPO/global-CLAUDE.md"
if [[ -f "$claude_md_src" ]]; then
    if [[ ! -f "$claude_md_dst" ]] || ! diff -q "$claude_md_src" "$claude_md_dst" >/dev/null 2>&1; then
        cp "$claude_md_src" "$claude_md_dst"
        cd "$WORKSPACE_REPO" || exit 0
        git add global-CLAUDE.md 2>/dev/null
        ts=$(date '+%Y-%m-%d %H:%M')
        git commit -m "Backup global CLAUDE.md ($ts)" --no-verify 2>/dev/null
        ahead=$(git rev-list --count "@{u}..HEAD" 2>/dev/null || echo 0)
        [[ "${ahead:-0}" -gt 0 ]] && git push 2>/dev/null
    fi
fi

# Backup memory files
# Linux path encoding: /home/user/Claude -> home-user-Claude (strip leading /, replace / with -)
encoded=$(echo "$WORKSPACE_REPO" | sed 's|^/||' | tr '/' '-')
memory_src="$HOME/.claude/projects/$encoded/memory"
memory_dst="$WORKSPACE_REPO/memory-backup"

if [[ -d "$memory_src" ]]; then
    mkdir -p "$memory_dst"
    # WHY: rsync --include/--exclude pattern backs up only .md files, mirrors deletions
    rsync -a --delete --include="*.md" --exclude="*" "$memory_src/" "$memory_dst/" 2>/dev/null
    cd "$WORKSPACE_REPO" || exit 0
    if [[ -n "$(git status --porcelain memory-backup/ 2>/dev/null)" ]]; then
        git add "memory-backup/" 2>/dev/null
        ts=$(date '+%Y-%m-%d %H:%M')
        git commit -m "Backup memory files ($ts)" --no-verify 2>/dev/null
        ahead=$(git rev-list --count "@{u}..HEAD" 2>/dev/null || echo 0)
        [[ "${ahead:-0}" -gt 0 ]] && git push 2>/dev/null
    fi
fi

# Backup config files (settings.json, settings.local.json, mcp.json sanitized)
config_src="$HOME/.claude"
config_dst="$WORKSPACE_REPO/config-backup"
mkdir -p "$config_dst"
config_changed=false

for f in settings.json settings.local.json; do
    src="$config_src/$f"
    dst="$config_dst/$f"
    if [[ -f "$src" ]]; then
        if [[ ! -f "$dst" ]] || ! diff -q "$src" "$dst" >/dev/null 2>&1; then
            cp "$src" "$dst"
            config_changed=true
        fi
    fi
done

mcp_src="$config_src/.mcp.json"
mcp_dst="$config_dst/mcp.json"
if [[ -f "$mcp_src" ]]; then
    result=$(python3 - "$mcp_src" "$mcp_dst" <<'PYEOF'
import re, sys, os
raw = open(sys.argv[1]).read()
out = re.sub(r'"GITHUB_PERSONAL_ACCESS_TOKEN"\s*:\s*"[^"]*"',
             '"GITHUB_PERSONAL_ACCESS_TOKEN":"{GITHUB_PERSONAL_ACCESS_TOKEN}"', raw)
cur = open(sys.argv[2]).read() if os.path.exists(sys.argv[2]) else ''
changed = out != cur
if changed:
    open(sys.argv[2], 'w').write(out)
print(1 if changed else 0)
PYEOF
    )
    [[ "$result" == "1" ]] && config_changed=true
fi

if [[ "$config_changed" == "true" ]]; then
    cd "$WORKSPACE_REPO" || exit 0
    git add "config-backup/" 2>/dev/null
    ts=$(date '+%Y-%m-%d %H:%M')
    git commit -m "Backup config files ($ts)" --no-verify 2>/dev/null
    ahead=$(git rev-list --count "@{u}..HEAD" 2>/dev/null || echo 0)
    [[ "${ahead:-0}" -gt 0 ]] && git push 2>/dev/null
fi
