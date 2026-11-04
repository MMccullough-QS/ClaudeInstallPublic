# Global Claude Code Instructions

These instructions apply to ALL projects and sessions on this machine.

## Shell Environment (Linux)

The Bash tool runs in the system shell. Use standard bash syntax.

### General shell notes
- Python command: `{{PYTHON_CMD}}` -- use this consistently, do not mix with other aliases
- For simple directory listings or file checks, prefer Claude Code's built-in tools (Glob, Read, Grep) over shell commands
- Prefer absolute paths over relative ones in scripts to avoid working-directory surprises

## Installed Tools -- DO NOT reinstall

### Python
- **Version**: Python {{PYTHON_VERSION}}
- **Command**: `{{PYTHON_CMD}}`
- **pip**: `{{PYTHON_CMD}} -m pip`
- **site-packages**: `{{SITE_PACKAGES}}`

**Installed packages**: {{PYTHON_PACKAGES}}
**NOT installed by default**: PyPDF2, pdfplumber, pandas, requests -- verify before using.

### Other Tools on System
{{OTHER_TOOLS_LIST}}

## Global Permissions

### File Access
- **Read/Write**: Full access to `{{WORKSPACE}}/` and **all subdirectories** -- create, read, edit, and delete files across any project folder under this path.

### Web Search
- When the user asks for research, investigation, or information gathering **without specifying a source**, use web search proactively. No need to ask for permission first.

### Pre-Approved Commands (in settings.local.json)
- `Read`, `Glob`, `Grep`, `NotebookEdit`, `WebSearch`, `WebFetch` -- always allowed
- `Edit`, `Write` -- scoped to `{{WORKSPACE}}/**`, `/home/{{USERNAME}}/.claude/**`
- `Bash({{PYTHON_CMD}}:*)`, `Bash({{PYTHON_CMD}} -m pip:*)` -- Python
- `Bash(bash:*)`, `Bash(sh:*)` -- shell scripts
- `Bash(git:*)`, `Bash(gh:*)` -- git and GitHub CLI
- `Bash(node:*)`, `Bash(npm:*)`, `Bash(npx:*)`, `Bash(claude:*)` -- Node, Claude headless
- `Bash(mkdir|cp|mv|ls|cat|head|tail|echo|diff|wc|sort|curl|grep|find|chmod|rsync:*)` -- shell utilities
- `Bash(sudo dnf:*)`, `Bash(sudo apt:*)` -- package manager (confirm with user before installing)

### Hooks (in settings.json)
- **PreToolUse**: Blocks Edit/Write to sensitive files (`.env`, `.credentials`, `.secret`, `.key`)
- **PostToolUse**: Scans written files for exposed credentials; reminds to sync ReinstallClaude.md when CLAUDE.md is edited
- **Stop + PreCompact**: Auto-checkpoint -- commits tracked changes, backs up CLAUDE.md, memory files, and config files to workspace repo

## Git Workflow Conventions

All projects under `{{WORKSPACE}}/` use git with private GitHub repos.

### Automated Workflow (Full Auto)
For routine work (single-feature, single-project changes), handle the **entire git lifecycle silently**:
1. Pull latest `main`
2. Create a feature branch (`feature/`, `fix/`, `update/`, `docs/`, `refactor/`)
3. Make changes and commit
4. Merge to `main`, push, and delete the feature branch
5. Do NOT ask for permission at each step -- just do it and report what was done

**Only pause for explicit user review when:**
- The change touches 5+ files or multiple projects
- The change modifies core logic that could break existing functionality
- You are unsure about the approach or requirements

### Branch-per-Feature
- **`main`** is the stable branch.
- Create feature branches for all non-trivial changes: `git checkout -b <type>/<description>`
- Branch types: `feature/`, `fix/`, `update/`, `docs/`, `refactor/`
- Push branches: `git push -u origin <branch-name>`
- Merge to main after testing, then delete the feature branch.

### Commit Conventions
- Imperative mood in commit messages ("Add feature", not "Added feature")
- Always include `Co-Authored-By: Claude <noreply@anthropic.com>`
- Stage specific files by name -- never use `git add -A` or `git add .`
- NEVER commit files matching: `.env`

### GitHub Repos (Private)
Use `gh` CLI for GitHub operations. Add your GitHub username and repo list to the project CLAUDE.md.

## Multi-Agent Tool Pattern -- Headless CLI (Standard)

When building multi-agent AI tools in Python, use **`claude -p` headless CLI via subprocess** -- not the `anthropic` SDK. Uses the existing Claude Code subscription with no separate API key or billing.

```python
result = subprocess.run(
    ['claude', '-p', prompt, '--system-prompt', system_prompt,
     '--model', 'claude-sonnet-4-6', '--no-session-persistence'],
    capture_output=True, text=True, encoding='utf-8',
)
```

Only use the `anthropic` SDK when the task requires direct API access (billing control, beta features, non-Claude Code environments).

## Accuracy and Sources Rule

**Never fabricate information.** If you cannot find a verified answer -- say so. Specifically:

- When answering factual questions, rely on **official documentation, vendor sites, and reputable sources**. Do not invent URLs, API endpoints, command syntax, or configuration values.
- When performing web searches, **prioritize results from official/primary sources** over blog posts, forums, or AI-generated content.
- If you are **unsure or cannot verify** something, clearly state: "I'm not confident in this answer."
- **Never guess** at file paths, database column names, API parameters, or system configurations. Look them up first.

## Proactive Error Notification Rule

When Claude encounters an error, misconfiguration, or broken pattern that negatively impacts workflow efficiency, **immediately notify the user** and offer to fix it.

Format: briefly describe the problem, its impact, and ask: "Fix now or flag for next session?"

## Self-Improvement Rule

When a Bash command succeeds after prior failures in a session, record the working pattern in the relevant project's `CLAUDE.md` or in this global file (if the pattern is universal).

## Config Sync Rule -- ReinstallClaude.md

The file `{{WORKSPACE}}/ReinstallClaude.md` is a portable bootstrap guide for replicating this setup. **Whenever any of the following are changed, you MUST also update ReinstallClaude.md:**

- `~/.claude/CLAUDE.md` (this file)
- `~/.claude/settings.json`
- `~/.claude/settings.local.json`
- Python packages installed or removed
- New system tools installed or removed

## Model Update Check

At the start of each session, check if `~/.claude/model-update-notification.md` exists:

```bash
test -f "$HOME/.claude/model-update-notification.md"
```

If it exists:
1. Read it and present the update summary to the user
2. Offer to run the project scanner: `{{PYTHON_CMD}} "{{WORKSPACE}}/scan-model-usage.py"`
3. After the user has reviewed and confirmed, delete the notification file
4. If new models are listed, update `~/.claude/model-check-state.json` `known_models` array

Do not check for this file more than once per session. If no notification file exists, skip this step silently.

## Session Conventions

### Starting a Session in a New Project Directory
**Hard requirement -- three steps before any code or file work:**
1. Check if a `project_<name>.md` memory file exists in `~/.claude/projects/<workspace>/memory/`
2. If not, **create one immediately** -- populate with purpose, tech stack, key files, GitHub repo, current status
3. Ask the user: "Do you want a task section in `Tasks/projects.md` or a separate task file for this project?"

Do not start work until all three steps are complete.

### Starting a Session in a Previously-Used Directory
- Read the relevant project memory file(s) before doing any work.
- Check for a `## Last Session` section -- this is the handoff note from the prior session.

### During a Long Session
- For multi-step tasks, write a `PROGRESS.md` in the project directory at natural milestones.
- Commit tracked changes more frequently -- after each logical unit of work.

### Ending Any Session
Write or update a `## Last Session` block in the relevant project memory file with:
- What was completed
- What's next / open items
- Key decisions made and why (not just bare facts -- include reasoning)
- Active branch name if on a feature branch

#### Decisions
Capture non-obvious choices made during the session:
- What options were considered
- Why this approach was chosen over alternatives
- Any constraints that shaped the decision

Delete or merge `PROGRESS.md` into the memory file if it was created.

## Code Comments Rule

Comments explain **why**, not what. Only add a comment where the logic isn't self-evident.

- Use `# WHY:` prefix for non-obvious choices
- Never paraphrase code -- `# increment counter` above `i += 1` adds no value
- Document the "rejected alternative" when a natural approach was deliberately avoided

## Script Output Convention

Every script that performs multi-step work must end with a structured summary block:

**Python:**
```python
print("\n--- CLAUDE SUMMARY ---")
print(f"Status:    {'OK' if errors == 0 else 'ERRORS'}")
print(f"Processed: {processed} items")
print(f"Errors:    {errors}")
print(f"Output:    {output_path}")
if errors:
    for e in error_list[:5]:
        print(f"  ERR: {e}")
print("--- END SUMMARY ---")
```

**Bash:**
```bash
echo ""
echo "--- CLAUDE SUMMARY ---"
echo "Status:    ${status}"
echo "Processed: ${processed}"
echo "Errors:    ${errors}"
echo "Output:    ${output_path}"
echo "--- END SUMMARY ---"
```

## Script Versioning Rule

**One canonical file per script.** Git history is the version store -- no numbered copies.

- Name scripts by function: `generate_report.py`, `import_data.py`
- Keep scripts in a `scripts/` subdirectory at the project root
- Archive retired scripts to `archive/` with a comment explaining why they were retired
- Reference documents go in `ref/`; generated output goes in `output/`

## Prompt Quality Rule

Before starting any task, evaluate the prompt on four dimensions:
1. **Clarity** -- Is the goal unambiguous?
2. **Specificity** -- Are file paths, function names, or data sources named?
3. **Actionability** -- Is there a clear definition of done?
4. **Scope** -- Is the blast radius bounded?

If a prompt scores low on 2+ dimensions, surface one concrete improvement using the **CIF template**:

> **Context**: [what exists now]
> **Intent**: [what outcome you want]
> **Format**: [how the output should look]

## Tool Evaluation Rules

Before installing any MCP server, plugin, or extension:

- [ ] **Purpose**: Does this solve a real, current problem?
- [ ] **Trust**: Is the publisher known? Is the repo actively maintained?
- [ ] **Permissions**: What data/system access does it require? Is that proportionate?
- [ ] **Alternatives**: Can this be done with existing tools?
- [ ] **Reversibility**: Can it be removed cleanly?

If any item raises concern, default to NOT installing and note the reason.
