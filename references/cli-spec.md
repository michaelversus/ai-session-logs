# CLI specification: `find_current_session_transcript.sh`

Designed against [clig.dev](https://clig.dev/) (CLI interface guidelines).

## 1. Name

`find_current_session_transcript.sh` (invoked from the workspace root via `session-transcript/bin/find_current_session_transcript.sh` in this repository, `.agent/skills/session-transcript/bin/find_current_session_transcript.sh` in installed project skills, or `skills/session-transcript/bin/find_current_session_transcript.sh` in older layouts).

## 2. One-liner

Resolve the `*.jsonl` transcript for the requested AI coding client/tool (Codex, Cursor, Claude Code, or GitHub Copilot), print machine-readable fields, and **by default copy** that file into `<project-root>/.ai-session-logs/`.

## 3. USAGE

```bash
PROJECT_ROOT="$(git rev-parse --show-toplevel)"
SCRIPT_PATH="$PROJECT_ROOT/session-transcript/bin/find_current_session_transcript.sh"
if [[ ! -f "$SCRIPT_PATH" ]]; then
  SCRIPT_PATH="$PROJECT_ROOT/.agent/skills/session-transcript/bin/find_current_session_transcript.sh"
fi
if [[ ! -f "$SCRIPT_PATH" ]]; then
  SCRIPT_PATH="$PROJECT_ROOT/skills/session-transcript/bin/find_current_session_transcript.sh"
fi
bash "$SCRIPT_PATH" [options]
```

## 4. Global flags

| Flag | Type | Default | Description |
|------|------|---------|-------------|
| `-h`, `--help` | flag | — | Print usage to stdout and exit `0`. Other flags ignored. |
| `--version` | flag | — | Print semver to stdout and exit `0`. |
| `--tool` | enum | none | Required. One of `codex`, `cursor`, `claude`, `copilot`. |
| `--project-root` | path | auto | Repository/workspace root. **Auto:** `git rev-parse --show-toplevel` when inside a git work tree, else current working directory (`PWD`). |
| `--no-copy` | flag | off | Only resolve and print metadata; do not write a copy under the workspace. |
| `--skip-skill-trace` | flag | off | Take the **newest** candidate `*.jsonl` only. Default behavior walks candidates **newest first** and picks the first file whose contents match a **skill trace** (see §5.1). |
| `--anonymize` | flag | off | Write a pseudonymized `.anonymized.jsonl` export instead of a raw copy. |
## 5. I/O contract

### 5.1 Skill trace (default)

Before accepting a transcript, the script **scans file contents** (line-oriented `grep`) for evidence this skill or plugin was used in that session:

- Case-insensitive match for **`ai-session-logs`**, **`session-transcript`**, or **`find_current_session_transcript`** (optional `.sh`).

Candidates for the chosen tool are ordered **by modification time, newest first**. The script **skips** newer files that lack the trace and continues until it finds a match.

If **no** candidate contains the trace, the script **exits with an error** (and a message suggesting `--skip-skill-trace`). There is **no silent fallback** to an untraced newest file.

With **`--skip-skill-trace`**, the first candidate (newest) is used and stdout includes `SKILL_TRACE=skipped`.

### 5.2 stdout / stderr

- **stdout**
  - **stable `KEY=value` lines** (one key per line), suitable for agents and `grep`:
    - `TOOL=codex|cursor|claude|copilot`
    - `VERSION=x.y.z`
    - `SOURCE=/absolute/path/to/file.jsonl`
    - `CONFIDENCE=high|medium|low`
    - `REASON=short human explanation`
    - `PROJECT_ROOT=/absolute/...`
    - `SKILL_TRACE=verified|skipped` (verified = trace matched; skipped = `--skip-skill-trace`)
    - When copy runs: `DEST=/absolute/...`
- **stderr**
  - Fatal errors only.
- **TTY**
  - v1 always emits machine-friendly stdout by default (agents are the primary consumer).

## 6. Exit codes

| Code | Meaning |
|------|---------|
| `0` | Success: resolved (and copied unless `--no-copy`). |
| `1` | Runtime failure (no candidate file, copy failed, unreadable paths). |
| `2` | Invalid usage (unknown flag, bad `--tool` value). |

## 7. Env vars (read-only; discovery)

| Variable | Used for |
|----------|----------|
| `PWD` | Fallback project root when not in a git repo. |
| `CLAUDE_CONFIG_DIR` | Claude Code: override `~/.claude` base. |
| `CODEX_HOME` | Optional. Directory that contains `session_index.jsonl` and `sessions/` (default: `$HOME/.codex`). |
| `HOME` | Base for tool caches (`~/.codex`, `~/.cursor`, etc.). |

**Precedence:** CLI flags override env-derived defaults. No config file in v1.

## 8. Safety

- **Non-destructive source:** never modifies files under tool home dirs; only reads.
- **Writes:** only under `.ai-session-logs` in the project root. `mkdir -p` as needed.
- **Anonymized exports:** `--anonymize` reads the source and writes only the sanitized result. It consistently aliases emails, home-directory user names, IP addresses, and URL hosts within one file, and redacts likely credentials and JSON keys such as `token`, `authorization`, and `password`. It does not persist the alias mapping.
- **No prompts** in v1 (`--no-input` not required yet; reserved for future interactive disambiguation).

## 9. Shell completion

Not bundled in v1. Optional: document `--tool` static completions in README later.

## 10. Examples

```bash
# Resolve a Codex transcript and copy to ./.ai-session-logs/
PROJECT_ROOT="$(git rev-parse --show-toplevel)"
SCRIPT_PATH="$PROJECT_ROOT/session-transcript/bin/find_current_session_transcript.sh"
if [[ ! -f "$SCRIPT_PATH" ]]; then
  SCRIPT_PATH="$PROJECT_ROOT/.agent/skills/session-transcript/bin/find_current_session_transcript.sh"
fi
if [[ ! -f "$SCRIPT_PATH" ]]; then
  SCRIPT_PATH="$PROJECT_ROOT/skills/session-transcript/bin/find_current_session_transcript.sh"
fi
bash "$SCRIPT_PATH" --tool codex
```

```bash
PROJECT_ROOT="$(git rev-parse --show-toplevel)"
SCRIPT_PATH="$PROJECT_ROOT/session-transcript/bin/find_current_session_transcript.sh"
if [[ ! -f "$SCRIPT_PATH" ]]; then
  SCRIPT_PATH="$PROJECT_ROOT/.agent/skills/session-transcript/bin/find_current_session_transcript.sh"
fi
if [[ ! -f "$SCRIPT_PATH" ]]; then
  SCRIPT_PATH="$PROJECT_ROOT/skills/session-transcript/bin/find_current_session_transcript.sh"
fi
bash "$SCRIPT_PATH" --project-root /path/to/repo --no-copy
```

```bash
PROJECT_ROOT="$(git rev-parse --show-toplevel)"
SCRIPT_PATH="$PROJECT_ROOT/session-transcript/bin/find_current_session_transcript.sh"
if [[ ! -f "$SCRIPT_PATH" ]]; then
  SCRIPT_PATH="$PROJECT_ROOT/.agent/skills/session-transcript/bin/find_current_session_transcript.sh"
fi
if [[ ! -f "$SCRIPT_PATH" ]]; then
  SCRIPT_PATH="$PROJECT_ROOT/skills/session-transcript/bin/find_current_session_transcript.sh"
fi
bash "$SCRIPT_PATH" --tool cursor --skip-skill-trace --no-copy
```

```bash
PROJECT_ROOT="$(git rev-parse --show-toplevel)"
SCRIPT_PATH="$PROJECT_ROOT/session-transcript/bin/find_current_session_transcript.sh"
if [[ ! -f "$SCRIPT_PATH" ]]; then
  SCRIPT_PATH="$PROJECT_ROOT/.agent/skills/session-transcript/bin/find_current_session_transcript.sh"
fi
if [[ ! -f "$SCRIPT_PATH" ]]; then
  SCRIPT_PATH="$PROJECT_ROOT/skills/session-transcript/bin/find_current_session_transcript.sh"
fi
bash "$SCRIPT_PATH" --tool claude 2>/dev/null | grep '^SOURCE='
```

## 11. Confidence rules (resolver)

- **high:** `--tool` set and file found.

Current v1 behavior always emits `CONFIDENCE=high` on success because the caller must provide `--tool` explicitly.
