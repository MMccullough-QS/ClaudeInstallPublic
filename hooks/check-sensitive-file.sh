#!/bin/bash
# check-sensitive-file.sh
# PreToolUse hook for Edit and Write tool calls.
# Blocks writes to sensitive files by checking file_path only.

raw="$CLAUDE_TOOL_INPUT"
[[ -z "$raw" ]] && exit 0

path=$(echo "$raw" | python3 -c "
import json, sys
d = json.load(sys.stdin)
print(d.get('file_path', ''))
" 2>/dev/null)

[[ -z "$path" ]] && exit 0

filename=$(basename "$path")
if echo "$filename" | grep -qE '\.(env|credentials|secret|key)$'; then
    echo "BLOCKED: Sensitive file path detected: $filename" >&2
    exit 1
fi

exit 0
