#!/bin/bash
# check-secrets.sh
# PostToolUse hook for Write|Edit tool calls.
# Scans written file content for exposed credentials.

raw="$CLAUDE_TOOL_INPUT"
[[ -z "$raw" ]] && exit 0

path=$(echo "$raw" | python3 -c "
import json, sys
d = json.load(sys.stdin)
p = (d.get('tool_input') or {}).get('file_path') or d.get('file_path', '')
print(p)
" 2>/dev/null)

[[ -z "$path" || ! -f "$path" ]] && exit 0

# Skip binary/non-text files
case "${path##*.}" in
    exe|dll|zip|tar|gz|png|jpg|jpeg|gif|mp3|mp4|mdb|accdb|xlsx|docx|pdf|db|sqlite)
        exit 0 ;;
esac

content=$(cat "$path" 2>/dev/null)
[[ -z "$content" ]] && exit 0

hits=()
echo "$content" | grep -qE 'sk-ant-api0[3-9]-[A-Za-z0-9_-]{93}'    && hits+=("Anthropic API key")
echo "$content" | grep -qE 'AKIA[A-Z0-9]{16}'                        && hits+=("AWS access key")
echo "$content" | grep -qE 'ghp_[A-Za-z0-9]{36}'                     && hits+=("GitHub PAT (classic)")
echo "$content" | grep -qE 'github_pat_[A-Za-z0-9_]{82}'             && hits+=("GitHub fine-grained PAT")
echo "$content" | grep -qE 'xoxb-[0-9A-Za-z-]+'                     && hits+=("Slack bot token")
echo "$content" | grep -qE 'AIza[0-9A-Za-z_-]{35}'                  && hits+=("Google API key")
echo "$content" | grep -qE '-----BEGIN .{0,20}PRIVATE KEY'           && hits+=("Private key block")

if [[ ${#hits[@]} -gt 0 ]]; then
    filename=$(basename "$path")
    joined=$(IFS=', '; echo "${hits[*]}")
    printf '{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"SECRET SCAN WARNING: Possible credential(s) detected in %s -- %s. Verify these are not real credentials before continuing."}}\n' \
        "$filename" "$joined"
fi

exit 0
