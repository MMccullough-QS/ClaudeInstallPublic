#!/bin/bash
# setup.sh
# Claude Code workspace setup installer for Linux (Fedora / Ubuntu / Debian)
# Run with: bash setup.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
header() { echo ""; echo "================================================================"; echo "  $1"; echo "================================================================"; echo ""; }
section() { echo ""; echo "--- $1 ---"; echo ""; }
ok()   { printf "  [OK  ]  %-20s %s\n" "$1" "$2"; }
warn() { printf "  [WARN]  %-20s %s\n" "$1" "$2"; }
fail() { printf "  [FAIL]  %-20s %s\n" "$1" "$2"; }
info() { printf "  [i   ]  %s\n" "$1"; }

# ---------------------------------------------------------------------------
# SCREEN 1: Welcome
# ---------------------------------------------------------------------------
clear 2>/dev/null || true
header "Claude Code Workspace Setup (Linux)"

echo "  This installer configures Claude Code for a consistent, team-ready"
echo "  environment on Linux. It sets up four layers:"
echo ""
echo "  HOOKS        Run automatically on every Claude turn:"
echo "               - Sensitive file guard (blocks writes to .env, .key, etc.)"
echo "               - Secrets scanner (detects API keys in written files)"
echo "               - CLAUDE.md sync reminder (flags when global config changes)"
echo "               - Auto-checkpoint (commits + backs up memory/config on stop)"
echo ""
echo "  CONFIG       Claude Code settings files:"
echo "               - settings.json   (hooks, permissions, update channel)"
echo "               - settings.local.json  (pre-approved Bash commands)"
echo "               - .mcp.json        (MCP servers for live docs + GitHub)"
echo ""
echo "  CONVENTIONS  ~/.claude/CLAUDE.md with workflow rules:"
echo "               Session gates, WHY comments, CIF prompting, script output"
echo "               standards, versioning, SPEC.md, rejected approaches log"
echo ""
echo "  WORKSPACE    Scaffold in your workspace directory:"
echo "               CLAUDE.md, .gitignore, Tasks/projects.md, ReinstallClaude.md"
echo ""
read -rp "Press Enter to check prerequisites "

# ---------------------------------------------------------------------------
# SCREEN 2: Prerequisites
# ---------------------------------------------------------------------------
header "Prerequisites"

prereq_errors=0
prereq_warnings=0

# Detect distro
if command -v dnf &>/dev/null; then
    PKG_MGR="dnf"; INSTALL_CMD="sudo dnf install -y"
elif command -v apt-get &>/dev/null; then
    PKG_MGR="apt"; INSTALL_CMD="sudo apt-get install -y"
else
    PKG_MGR="unknown"; INSTALL_CMD=""
fi
info "Package manager: $PKG_MGR"
echo ""

# Python
PYTHON_CMD=""
PYTHON_VERSION=""
for cmd in python3 python; do
    if command -v "$cmd" &>/dev/null; then
        v=$("$cmd" --version 2>&1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
        if [[ -n "$v" ]]; then
            PYTHON_CMD="$cmd"; PYTHON_VERSION="$v"; break
        fi
    fi
done

if [[ -n "$PYTHON_CMD" ]]; then
    major_minor=$(echo "$PYTHON_VERSION" | cut -d. -f1,2)
    if awk "BEGIN{exit !($major_minor < 3.10)}"; then
        fail "Python $PYTHON_VERSION" "Too old -- minimum 3.10"
        echo "         Install: $INSTALL_CMD python3"
        ((prereq_errors++))
    else
        PYTHON_EXE=$(command -v "$PYTHON_CMD")
        SITE_PACKAGES=$("$PYTHON_CMD" -c "import site; print(site.getsitepackages()[0])" 2>/dev/null || echo "unknown")
        ok "Python $PYTHON_VERSION" "cmd: $PYTHON_CMD  |  $PYTHON_EXE"
        echo "                         site-packages: $SITE_PACKAGES"
    fi
else
    fail "Python" "NOT FOUND"
    echo "         Install: $INSTALL_CMD python3"
    ((prereq_errors++))
fi
echo ""

# Node.js
if command -v node &>/dev/null; then
    NODE_VERSION=$(node --version 2>/dev/null || echo "")
    NODE_PATH=$(command -v node)
    NPM_PATH=$(command -v npm 2>/dev/null || echo "not found")
    node_major=$(echo "$NODE_VERSION" | grep -oE '[0-9]+' | head -1)
    if [[ "${node_major:-0}" -lt 18 ]]; then
        fail "Node.js $NODE_VERSION" "Too old -- minimum v18"
        echo "         Install via nvm: curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/HEAD/install.sh | bash"
        echo "         Then: nvm install --lts"
        ((prereq_errors++))
    else
        ok "Node.js $NODE_VERSION" "$NODE_PATH"
        echo "                         npm: $NPM_PATH"
    fi
else
    fail "Node.js" "NOT FOUND"
    echo "         Recommended: install via nvm (https://github.com/nvm-sh/nvm)"
    echo "           curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/HEAD/install.sh | bash"
    echo "           source ~/.bashrc && nvm install --lts"
    echo "         Or: $INSTALL_CMD nodejs npm  (may be older version)"
    ((prereq_errors++))
fi
echo ""

# Git
if command -v git &>/dev/null; then
    GIT_VERSION=$(git --version 2>/dev/null)
    ok "Git" "$(command -v git)  ($GIT_VERSION)"
else
    fail "Git" "NOT FOUND"
    echo "         Install: $INSTALL_CMD git"
    ((prereq_errors++))
fi
echo ""

# GitHub CLI (optional)
if command -v gh &>/dev/null; then
    GH_VERSION=$(gh --version 2>/dev/null | head -1)
    GH_AUTH=$(gh auth status 2>&1 | head -1 || echo "unknown")
    ok "GitHub CLI" "$(command -v gh)"
    echo "                         $GH_VERSION"
    echo "                         auth: $GH_AUTH"
else
    warn "GitHub CLI" "not found (optional)"
    if [[ "$PKG_MGR" == "dnf" ]]; then
        echo "         Install: $INSTALL_CMD gh  (or: https://cli.github.com)"
    else
        echo "         Install: https://cli.github.com  then: gh auth login"
    fi
    ((prereq_warnings++))
fi
echo ""

# Claude Code
if command -v claude &>/dev/null; then
    CLAUDE_VERSION=$(claude --version 2>/dev/null || echo "")
    ok "Claude Code" "$(command -v claude)  $CLAUDE_VERSION"
else
    fail "Claude Code" "NOT FOUND"
    echo "         Install: npm install -g @anthropic-ai/claude-code"
    echo "         Then:    claude  (authenticate)"
    ((prereq_errors++))
fi
echo ""

# rsync (needed for auto-checkpoint memory backup)
if command -v rsync &>/dev/null; then
    ok "rsync" "$(command -v rsync)"
else
    warn "rsync" "not found -- memory backup will not work"
    echo "         Install: $INSTALL_CMD rsync"
    ((prereq_warnings++))
fi
echo ""

# Summary
if [[ $prereq_errors -gt 0 ]]; then
    echo "  ERRORS -- the following must be resolved before setup can complete:"
    echo "  ($prereq_errors error(s), $prereq_warnings warning(s))"
    echo ""
    read -rp "  Some prerequisites are missing. Continue anyway? (not recommended) [y/N]: " skip
    if [[ ! "$skip" =~ ^[Yy] ]]; then
        echo ""
        echo "  Setup cancelled. Install missing prerequisites and re-run."
        exit 1
    fi
fi
[[ $prereq_warnings -gt 0 ]] && echo "  ($prereq_warnings warning(s) -- non-blocking)"

echo ""
read -rp "Prerequisites checked. Press Enter to configure workspace "

# ---------------------------------------------------------------------------
# SCREEN 3: Configuration
# ---------------------------------------------------------------------------
header "Configuration"

echo "  Answer the prompts below. Press Enter to accept the default shown in [brackets]."
echo ""

default_ws="$HOME/Claude"
read -rp "  Workspace directory [$default_ws]: " ws_input
WORKSPACE="${ws_input:-$default_ws}"
WORKSPACE="${WORKSPACE%/}"

read -rp "  GitHub username: " GITHUB_USER

echo ""
echo "  GitHub Personal Access Token (optional)"
echo "    Enables GitHub MCP server (Claude reads repos, issues, PRs)"
echo "    Required scopes: repo, read:org"
echo "    Leave blank to skip"
read -rsp "  GitHub PAT: " GH_PAT
echo ""

if [[ -z "$PYTHON_CMD" ]]; then
    read -rp "  Python command [python3]: " pc
    PYTHON_CMD="${pc:-python3}"
    PYTHON_VERSION=$("$PYTHON_CMD" --version 2>&1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || echo "unknown")
fi

echo ""
read -rp "  Import memory files from an existing installation? (enter path or leave blank): " MEMORY_IMPORT_PATH

echo ""
echo "  --- Summary ---"
echo "  Workspace:     $WORKSPACE"
echo "  GitHub user:   ${GITHUB_USER:-(not set)}"
echo "  GitHub MCP:    $([ -n "$GH_PAT" ] && echo "yes (PAT provided)" || echo "no")"
echo "  Python:        $PYTHON_CMD ($PYTHON_VERSION)"
echo "  Memory import: ${MEMORY_IMPORT_PATH:-(none)}"
echo ""
read -rp "  Continue? [Y/n]: " confirm
[[ "$confirm" =~ ^[Nn] ]] && { echo "Cancelled."; exit 0; }

# ---------------------------------------------------------------------------
# SCREEN 4: Feature selection
# ---------------------------------------------------------------------------
header "Feature Selection"

echo "  Core (always installed): hooks, settings, CLAUDE.md, workspace scaffold"
echo ""

# Simple toggle implementation for bash
declare -A feat_enabled
declare -A feat_desc
declare -A feat_locked

feat_enabled[context7]="y";   feat_desc[context7]="Live docs for Python, npm libraries";           feat_locked[context7]=""
feat_enabled[github_mcp]="$([ -n "$GH_PAT" ] && echo y || echo n)"; feat_desc[github_mcp]="Claude reads repos, issues, PRs (needs PAT)"; feat_locked[github_mcp]=""
feat_enabled[model_check]="y"; feat_desc[model_check]="check-model-updates.py + scan-model-usage.py"; feat_locked[model_check]=""
feat_enabled[git_init]="y";   feat_desc[git_init]="git init + initial commit in workspace";        feat_locked[git_init]=""
feat_enabled[cron_task]="y";  feat_desc[cron_task]="Weekly model check via cron (Mondays 9 AM)";   feat_locked[cron_task]=""

feat_keys=(context7 github_mcp model_check git_init cron_task)

while true; do
    echo ""
    echo "  Optional features:"
    echo ""
    i=1
    for key in "${feat_keys[@]}"; do
        check="$([ "${feat_enabled[$key]}" == "y" ] && echo "x" || echo " ")"
        printf "  %d. [%s] %-32s %s\n" "$i" "$check" "$key" "${feat_desc[$key]}"
        ((i++))
    done
    echo ""
    read -rp "  Enter numbers to toggle (e.g. 2 3), or Enter to accept: " toggle_input
    [[ -z "$toggle_input" ]] && break
    for num in $toggle_input; do
        idx=$((num - 1))
        key="${feat_keys[$idx]:-}"
        if [[ -n "$key" ]]; then
            feat_enabled[$key]="$([ "${feat_enabled[$key]}" == "y" ] && echo n || echo y)"
        fi
    done
done

# ---------------------------------------------------------------------------
# SCREEN 5: Confirmation
# ---------------------------------------------------------------------------
header "Installation Summary"

echo "  Workspace:    $WORKSPACE"
echo "  GitHub user:  ${GITHUB_USER:-(not set)}"
echo "  GitHub MCP:   $([ -n "$GH_PAT" ] && echo "yes" || echo "no")"
echo "  Python:       $PYTHON_CMD ($PYTHON_VERSION)"
echo ""
echo "  Features:"
for key in "${feat_keys[@]}"; do
    state="$([ "${feat_enabled[$key]}" == "y" ] && echo "[ON ]" || echo "[OFF]")"
    printf "    %s  %s\n" "$state" "$key"
done
echo ""
read -rp "  Install with these settings? [Y/n]: " confirm
[[ "$confirm" =~ ^[Nn] ]] && { echo "Cancelled."; exit 0; }

# ---------------------------------------------------------------------------
# SCREEN 6: Installation
# ---------------------------------------------------------------------------
header "Installing"

CLAUDE_DIR="$HOME/.claude"

# Create directories
echo "  Creating directories..."
for dir in "$WORKSPACE" "$WORKSPACE/Tasks" "$WORKSPACE/memory-backup" "$WORKSPACE/config-backup" "$CLAUDE_DIR"; do
    if [[ ! -d "$dir" ]]; then
        mkdir -p "$dir"
        echo "    Created: $dir"
    fi
done

# Install hook scripts (substitute {{WORKSPACE}})
echo "  Installing hook scripts..."
for hook in auto-checkpoint.sh check-secrets.sh check-sensitive-file.sh check-claude-md-sync.sh; do
    src="$SCRIPT_DIR/hooks/$hook"
    dst="$WORKSPACE/$hook"
    if [[ ! -f "$src" ]]; then
        echo "    WARNING: $src not found -- skipped"
        continue
    fi
    sed "s|{{WORKSPACE}}|$WORKSPACE|g" "$src" > "$dst"
    chmod +x "$dst"
    echo "    $hook"
done

# Optional scripts
if [[ "${feat_enabled[model_check]}" == "y" ]]; then
    echo "  Installing model update scripts..."
    for f in check-model-updates.py scan-model-usage.py; do
        src="$SCRIPT_DIR/$f"
        [[ -f "$src" ]] && cp "$src" "$WORKSPACE/$f" && echo "    $f"
    done
fi

# settings.json
echo "  Writing ~/.claude/settings.json..."
hook_base="$WORKSPACE"
cat > "$CLAUDE_DIR/settings.json" << SETTINGSEOF
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Edit|Write",
        "hooks": [{ "type": "command", "command": "bash \"$hook_base/check-sensitive-file.sh\"" }]
      }
    ],
    "PostToolUse": [
      {
        "matcher": "Write|Edit",
        "hooks": [{ "type": "command", "command": "bash \"$hook_base/check-secrets.sh\"" }]
      },
      {
        "matcher": "Write|Edit",
        "hooks": [{ "type": "command", "command": "bash \"$hook_base/check-claude-md-sync.sh\"" }]
      }
    ],
    "Stop": [
      { "hooks": [{ "type": "command", "command": "bash \"$hook_base/auto-checkpoint.sh\"" }] }
    ],
    "PreCompact": [
      { "hooks": [{ "type": "command", "command": "bash \"$hook_base/auto-checkpoint.sh\"" }] }
    ]
  },
  "autoUpdatesChannel": "latest",
  "permissions": {
    "deny": [
      "Bash(rm -rf:*)",
      "Bash(git push --force:*)",
      "Bash(git push -f:*)",
      "Bash(git reset --hard:*)",
      "Bash(git clean -f:*)"
    ]
  }
}
SETTINGSEOF
echo "    settings.json"

# settings.local.json
echo "  Writing ~/.claude/settings.local.json..."
cat > "$CLAUDE_DIR/settings.local.json" << LOCALEOF
{
  "permissions": {
    "allow": [
      "Read", "Glob", "Grep", "NotebookEdit", "WebSearch", "WebFetch",
      "Edit($WORKSPACE/**)", "Edit($CLAUDE_DIR/**)",
      "Write($WORKSPACE/**)", "Write($CLAUDE_DIR/**)",
      "Bash($PYTHON_CMD:*)", "Bash($PYTHON_CMD -m pip:*)",
      "Bash(bash:*)", "Bash(sh:*)",
      "Bash(git:*)", "Bash(gh:*)",
      "Bash(node:*)", "Bash(npm:*)", "Bash(npx:*)", "Bash(claude:*)",
      "Bash(mkdir:*)", "Bash(cp:*)", "Bash(mv:*)", "Bash(ls:*)",
      "Bash(cat:*)", "Bash(head:*)", "Bash(tail:*)", "Bash(echo:*)",
      "Bash(diff:*)", "Bash(wc:*)", "Bash(sort:*)", "Bash(curl:*)",
      "Bash(grep:*)", "Bash(find:*)", "Bash(chmod:*)", "Bash(rsync:*)"
    ]
  }
}
LOCALEOF
echo "    settings.local.json"

# .mcp.json
echo "  Writing ~/.claude/.mcp.json..."
mcp_content='{"mcpServers":{'
mcp_sep=""
if [[ "${feat_enabled[context7]}" == "y" ]]; then
    mcp_content+="${mcp_sep}\"context7\":{\"type\":\"stdio\",\"command\":\"npx\",\"args\":[\"-y\",\"@upstash/context7-mcp@latest\"]}"
    mcp_sep=","
fi
if [[ "${feat_enabled[github_mcp]}" == "y" && -n "$GH_PAT" ]]; then
    mcp_content+="${mcp_sep}\"github\":{\"type\":\"stdio\",\"command\":\"npx\",\"args\":[\"-y\",\"@modelcontextprotocol/server-github\"],\"env\":{\"GITHUB_PERSONAL_ACCESS_TOKEN\":\"$GH_PAT\"}}"
fi
mcp_content+="}}"
echo "$mcp_content" > "$CLAUDE_DIR/.mcp.json"
echo "    .mcp.json"

# CLAUDE.md from Linux template
echo "  Writing ~/.claude/CLAUDE.md..."
tmpl="$SCRIPT_DIR/templates/global-claude-md-linux.md"
if [[ -f "$tmpl" ]]; then
    python_pkgs=$("$PYTHON_CMD" -m pip list --format=columns 2>/dev/null | tail -n +3 | awk '{printf "%s %s, ", $1, $2}' | sed 's/, $//' || echo "")
    other_tools=""
    command -v node &>/dev/null && other_tools+="- **Node.js / npm**: in PATH ($(node --version 2>/dev/null))\n"
    command -v gh   &>/dev/null && other_tools+="- **GitHub CLI (gh)**: found\n"
    # Escape for sed
    ws_escaped=$(echo "$WORKSPACE"      | sed 's|[&/]|\\&|g')
    py_escaped=$(echo "$PYTHON_CMD"     | sed 's|[&/]|\\&|g')
    pv_escaped=$(echo "$PYTHON_VERSION" | sed 's|[&/]|\\&|g')
    pe_escaped=$(echo "$(command -v $PYTHON_CMD 2>/dev/null)" | sed 's|[&/]|\\&|g')
    sp_escaped=$(echo "$SITE_PACKAGES"  | sed 's|[&/]|\\&|g')
    un_escaped=$(echo "$USER"           | sed 's|[&/]|\\&|g')

    sed \
        -e "s|{{WORKSPACE}}|$ws_escaped|g" \
        -e "s|{{PYTHON_CMD}}|$py_escaped|g" \
        -e "s|{{PYTHON_VERSION}}|$pv_escaped|g" \
        -e "s|{{PYTHON_EXE}}|$pe_escaped|g" \
        -e "s|{{SITE_PACKAGES}}|$sp_escaped|g" \
        -e "s|{{USERNAME}}|$un_escaped|g" \
        "$tmpl" | \
    python3 -c "
import sys, os
content = sys.stdin.read()
pkgs = os.environ.get('PYTHON_PACKAGES', '')
tools = os.environ.get('OTHER_TOOLS', '').replace('\\\\n', '\n')
content = content.replace('{{PYTHON_PACKAGES}}', pkgs)
content = content.replace('{{OTHER_TOOLS_LIST}}', tools if tools else '- (add installed tools here)')
sys.stdout.write(content)
" > "$CLAUDE_DIR/CLAUDE.md"
    PYTHON_PACKAGES="$python_pkgs" OTHER_TOOLS="$(printf "$other_tools")" \
    python3 -c "
import sys, os
content = open('$CLAUDE_DIR/CLAUDE.md').read()
pkgs = '''$python_pkgs'''
content = content.replace('{{PYTHON_PACKAGES}}', pkgs)
sys.stdout.write(content)
" > "$CLAUDE_DIR/CLAUDE.md.tmp" && mv "$CLAUDE_DIR/CLAUDE.md.tmp" "$CLAUDE_DIR/CLAUDE.md"
    echo "    CLAUDE.md"
else
    echo "    WARNING: Linux template not found -- CLAUDE.md not written"
fi

# Workspace scaffold
echo "  Writing workspace scaffold..."

[[ ! -f "$WORKSPACE/CLAUDE.md" ]] && cat > "$WORKSPACE/CLAUDE.md" << 'WSEOF'
# Claude Projects

## Active Projects

| Directory | Description | Language | Key Dependencies |
|-----------|-------------|----------|-----------------|
| (add your projects here) | | | |

## Task Tracking

| Directory | Description | GitHub Repo |
|-----------|-------------|-------------|
| `./Tasks/` | Task lists | (add repo) |

## SPEC.md Convention

Maintain a `SPEC.md` at the root of any project in active development with:
- **Problem**, **Acceptance Criteria**, **Out of Scope**, **Dependencies**, **Rejected Approaches**

## Git Repositories

| Local Directory | GitHub Repo | Org |
|----------------|-------------|-----|
| `./` (root) | (add repo) | (your org) |
WSEOF
echo "    CLAUDE.md"

if [[ ! -f "$WORKSPACE/.gitignore" ]]; then
    cat > "$WORKSPACE/.gitignore" << 'GIEOF'
# Root workspace -- track only utility files
*
!.gitignore
!CLAUDE.md
!ReinstallClaude.md
!Tasks/
!Tasks/**
!auto-checkpoint.sh
!check-sensitive-file.sh
!check-secrets.sh
!check-claude-md-sync.sh
!global-CLAUDE.md
!memory-backup/
!memory-backup/**
!config-backup/
!config-backup/**
GIEOF
    if [[ "${feat_enabled[model_check]}" == "y" ]]; then
        printf "!check-model-updates.py\n!scan-model-usage.py\n" >> "$WORKSPACE/.gitignore"
    fi
    echo "    .gitignore"
fi

[[ ! -f "$WORKSPACE/Tasks/projects.md" ]] && cat > "$WORKSPACE/Tasks/projects.md" << 'TEOF'
# Project Tasks

## Open

- [ ] Set up first project and SPEC.md
- [ ] Create GitHub repo for workspace and push

## Done
TEOF
echo "    Tasks/projects.md"

if [[ ! -f "$WORKSPACE/ReinstallClaude.md" ]]; then
    cat > "$WORKSPACE/ReinstallClaude.md" << REOF
# ReinstallClaude.md

Bootstrap guide for replicating this Claude Code setup on a new Linux machine.
Generated: $(date '+%Y-%m-%d')

## Prerequisites

1. Node.js v18+:    nvm install --lts  (via https://github.com/nvm-sh/nvm)
2. Python 3.10+:    $INSTALL_CMD python3
3. Git:             $INSTALL_CMD git
4. GitHub CLI:      $INSTALL_CMD gh  then: gh auth login
5. rsync:           $INSTALL_CMD rsync
6. Claude Code:     npm install -g @anthropic-ai/claude-code
                    Then: claude  (authenticate)

## Quick Setup

    git clone https://github.com/MMccullough-QS/ClaudeInstallPublic.git
    cd ClaudeInstallPublic
    bash setup.sh

## Python Packages

    $PYTHON_CMD -m pip install $(python3 -m pip list --format=columns 2>/dev/null | tail -n +3 | awk '{print $1}' | tr '\n' ' ')

## Notes

- Workspace: $WORKSPACE
- GitHub user: ${GITHUB_USER:-(set during install)}
- Add machine-specific notes here as you discover them.
REOF
    echo "    ReinstallClaude.md"
fi

# Git init
if [[ "${feat_enabled[git_init]}" == "y" ]]; then
    echo "  Initializing git repo..."
    cd "$WORKSPACE"
    if [[ ! -d ".git" ]]; then
        git init 2>/dev/null
        for f in .gitignore CLAUDE.md auto-checkpoint.sh check-secrets.sh check-sensitive-file.sh check-claude-md-sync.sh; do
            [[ -f "$f" ]] && git add "$f" 2>/dev/null
        done
        [[ -f "Tasks/projects.md"  ]] && git add "Tasks/projects.md"  2>/dev/null
        [[ -f "ReinstallClaude.md" ]] && git add "ReinstallClaude.md" 2>/dev/null
        if [[ "${feat_enabled[model_check]}" == "y" ]]; then
            for f in check-model-updates.py scan-model-usage.py; do
                [[ -f "$f" ]] && git add "$f" 2>/dev/null
            done
        fi
        [[ -n "$GITHUB_USER" ]] && git config user.name "$GITHUB_USER"
        git commit -m "Initial Claude Code workspace setup" 2>/dev/null
        echo "    git init + initial commit done"
        echo "    Next: create a private GitHub repo and push:"
        echo "      git remote add origin https://github.com/$GITHUB_USER/claude-workspace-linux.git"
        echo "      git push -u origin main"
    else
        echo "    (git repo already exists -- skipped)"
    fi
fi

# Memory import
if [[ -n "$MEMORY_IMPORT_PATH" && -d "$MEMORY_IMPORT_PATH" ]]; then
    echo "  Importing memory files from $MEMORY_IMPORT_PATH..."
    encoded=$(echo "$WORKSPACE" | sed 's|^/||' | tr '/' '-')
    memory_dst="$HOME/.claude/projects/$encoded/memory"
    mkdir -p "$memory_dst"
    cp "$MEMORY_IMPORT_PATH"/*.md "$memory_dst/" 2>/dev/null && \
        echo "    Memory files imported to $memory_dst" || \
        echo "    WARNING: No .md files found in $MEMORY_IMPORT_PATH"
fi

# Cron task (model update check)
if [[ "${feat_enabled[cron_task]}" == "y" && "${feat_enabled[model_check]}" == "y" ]]; then
    echo "  Setting up weekly cron task..."
    py_script="$WORKSPACE/check-model-updates.py"
    log_file="$WORKSPACE/check-model-updates.log"
    cron_line="0 9 * * 1 $PYTHON_CMD \"$py_script\" >> \"$log_file\" 2>&1"
    if ! crontab -l 2>/dev/null | grep -qF "check-model-updates.py"; then
        (crontab -l 2>/dev/null; echo "$cron_line") | crontab -
        echo "    Cron job registered (Mondays 9 AM)"
    else
        echo "    (cron job already exists -- skipped)"
    fi
    # Seed state file
    [[ -f "$py_script" ]] && "$PYTHON_CMD" "$py_script" >/dev/null 2>&1 && echo "    State file seeded"
fi

# ---------------------------------------------------------------------------
# SCREEN 7: Done
# ---------------------------------------------------------------------------
header "Setup Complete"

echo "  Everything is installed. Next steps:"
echo ""
echo "  1. Open a terminal in: $WORKSPACE"
echo "  2. Run 'claude' and authenticate with your Anthropic account"
echo "  3. Update CLAUDE.md in $WORKSPACE with your active projects"
if [[ "${feat_enabled[git_init]}" == "y" ]]; then
    echo "  4. Create a private GitHub repo and push:"
    echo "       git remote add origin https://github.com/${GITHUB_USER:-<username>}/claude-workspace-linux.git"
    echo "       git push -u origin main"
fi
echo ""
echo "  Your hooks are live. Every session stop will:"
echo "    - Auto-commit any tracked changes"
echo "    - Back up ~/.claude/CLAUDE.md, memory files, and config files"
echo ""
echo "  To update when new conventions are published:"
echo "    cd $(dirname "$SCRIPT_DIR") && git pull"
echo "    bash setup.sh   (safe to re-run)"
echo ""
