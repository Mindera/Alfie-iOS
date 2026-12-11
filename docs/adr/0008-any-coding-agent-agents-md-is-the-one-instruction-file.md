---
status: accepted
---

# Any coding agent works here: AGENTS.md is the one instruction file

ADR-0005 kept one instruction file, `CLAUDE.md`, because the team wrote code with Claude Code only.
Each person now picks their coding agent (Claude Code, Codex, Cursor, GitHub Copilot or Gemini
CLI), so the one file is `AGENTS.md`, which all of them read, and the project skills live in
`.agents/skills/`.

## Considered options

- **Keep `CLAUDE.md` and add an `AGENTS.md` that points to it.** Rejected. Every agent but Claude
  Code would start from a pointer and have to follow it.
- **A one-line `CLAUDE.md` holding `@AGENTS.md`.** Rejected. Claude Code reads `AGENTS.md` itself
  when there is no `CLAUDE.md`, and Copilot CLI would load both files.

## Consequences

- Claude Code needs v2.1.277 or later to read `AGENTS.md` without a `CLAUDE.md`.
- `.claude/skills` is a symlink to `.agents/skills`: Claude Code reads skills only from
  `.claude/skills`.
- The `mattpocock-skills` plugin pinned in `.claude/settings.json` stays, as an extra for Claude
  Code sessions started in this repo.
- `.github/copilot-instructions.md` points at `AGENTS.md` for Copilot's pull request reviews.
