---
status: accepted
---

# Any coding agent works here: AGENTS.md is the one instruction file

ADR-0005 kept one instruction file, `CLAUDE.md`, because the team wrote code with Claude Code only.
Each person now picks their coding agent (Claude Code, Codex, Cursor, GitHub Copilot or Gemini
CLI), so the one file is `AGENTS.md` and the project skills live in `.agents/skills/`. `CLAUDE.md`
is a symlink to it, as in Alfie-Home, and `.gemini/settings.json` points Gemini CLI at it.

## Considered options

- **Keep `CLAUDE.md` and add an `AGENTS.md` that points to it.** Rejected. Every agent but Claude
  Code would start from a pointer and have to follow it.
- **No `CLAUDE.md` at all.** Rejected. Claude Code reads `AGENTS.md` on its own only from
  v2.1.277; a symlink works for every version and matches Alfie-Home. Copilot CLI reads both names,
  so it may load the same text twice.

## Consequences

- Gemini CLI reads `GEMINI.md` unless told otherwise, so `.gemini/settings.json` sets
  `context.fileName` to `AGENTS.md`.
- `.claude/skills` is a symlink to `.agents/skills`: Claude Code reads skills only from
  `.claude/skills`.
- The `mattpocock-skills` plugin pinned in `.claude/settings.json` stays, as an extra for Claude
  Code sessions started in this repo.
- `.github/copilot-instructions.md` points at `AGENTS.md` for Copilot's pull request reviews.
