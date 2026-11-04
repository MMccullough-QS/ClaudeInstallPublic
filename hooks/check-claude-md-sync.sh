#!/bin/bash
# check-claude-md-sync.sh
# PostToolUse hook: fires on every Write/Edit.
# If ~/.claude/CLAUDE.md was just modified, reminds Claude to update ReinstallClaude.md.

raw="$CLAUDE_TOOL_INPUT"
[[ -z "$raw" ]] && exit 0

file_path=$(echo "$raw" | python3 -c "
import json, sys
d = json.load(sys.stdin)
p = (d.get('tool_input') or {}).get('file_path') or d.get('file_path', '')
print(p)
" 2>/dev/null)

if echo "$file_path" | grep -qE '\.claude[/\\]CLAUDE\.md$'; then
    printf '{"hookSpecificOutput":{"additionalContext":"SYNC REMINDER: ~/.claude/CLAUDE.md was just modified. Before closing this session, update ReinstallClaude.md ({{WORKSPACE}}/ReinstallClaude.md) to reflect any new or changed rules."}}\n'
fi

exit 0
