---
name: alfie-arch-review
description: Find the one architecture problem most worth fixing, research it first-hand, and file it as a tracker issue.
disable-model-invocation: true
---

# Alfie architecture review

One run finds one **deepening opportunity**, a refactor that turns shallow modules into a deep one, proves it first-hand, and files one issue. Breadth is cheap and disposable; depth is spent on a single winner.

Start by calling the Skill tool with "codebase-design": every finding is written in its vocabulary and judged by its tests. `GLOSSARY.md` names the domain. ADRs in `docs/adr/` are settled decisions.

## Arguments

- `--unattended`: no human is present. Every step that would ask takes the first option it offers and reports where it landed. The run ends on the [result file](#result-file).
- `--jira`: file to Jira instead of GitHub.

## Process

### 1. Explore

Scope first. Take the direction the user named. Otherwise walk back through `git log --oneline` for the hot spots, the paths that keep changing: deepening pays off where change keeps landing. Where the history is scattered, widen the net.

Read `GLOSSARY.md` and the ADRs covering those paths, then spawn a sub-agent to walk them and note friction:

- one concept spread across many small modules
- shallow modules, the interface nearly as complex as the implementation
- pure functions extracted for testability while the bugs hide in how they are called
- modules leaking across their seams
- code that is untested, or hard to test through its current interface

Apply the deletion test to every suspect.

The tracker is the only memory between runs: rediscover from scratch.

**Done when**: every hot spot has yielded a named candidate or an explicit pass, and every candidate called shallow carries its deletion-test verdict.

### 2. Pick

One winner: the candidate with the strongest evidence, such as a defect you can reproduce, a deletion test that concentrates, or call sites you have counted. A live defect outranks latent friction. Take the one you can prove now over the one that looks biggest: a candidate passed over resurfaces next run.

Give the winner a **strength**: `Strong`, `Worth exploring` or `Speculative`.

Say in one sentence why this candidate and not the runner-up, naming the runner-up. The sentence goes into the issue, where the next run reads it.

**Done when**: the winner is named with its strength and its one-sentence why.

### 3. Check the tracker

Check before researching: a match ends the run cheaply.

Follow `docs/agents/issue-tracker.md`, unless `--jira` overrides it.

Compute the winner's **fingerprint**: `<slug>@<path to the seam>`, e.g. `error-seam@Sources/Core/Services/API/Product`. Week N counts from the first issue carrying that fingerprint, so a fresh filing is week 1.

Read the open and recently closed `[Architecture Review]` issues: from `.arch-review/prior-reviews.json` when it is present, otherwise from the tracker with `gh`. An issue closed as completed was **fixed**; one closed as not planned was **rejected**.

First gate, the fingerprint. Take the first branch that matches:

- **An open issue** → comment `Still present at HEAD <sha> — week N`, name what decayed since with counts (new call sites on the bad shape), and stop. From week 3, say plainly that it is structural.
- **A rejected issue** → the team decided. Stop, and report the issue and the reason it gave.
- **A fixed issue** → a regression. Carry it to the second gate with the commit that closed it (`git log --grep '#<n>'`) and what reintroduced the shape.
- **No match** → second gate.

Second gate, the field. For each other open issue:

- **The winner is a live defect or a regression** → it preempts. Comment on the open issue that it is superseded and still open, then continue.
- **Otherwise** → comment and stop.

Before posting a comment, show the issue it lands on and the exact text, then offer: post, edit, or skip.

**Done when**: the run has stopped, or no open issue stands in the winner's way.

### 4. Research the winner

The winner alone, exhaustively. This is the step the run exists for.

Open every file yourself. A sub-agent's count is a lead to check. Every `file:line` reaching the issue is confirmed **first-hand**.

Establish:

- The defect, proven reachable or unreachable by tracing the real path.
- The tests that cross the seam, the ones that would break, and the ones that become writable once it moves.
- The call-site count the leverage claim rests on.
- Prior art: `git log -S` on the key symbols, plus closed issues. A shape that drifted names the commit that introduced it. A shape that was chosen takes the deliberate branch below.

**Research disproves the winner** → take the runner-up: recompute the fingerprint, rerun step 3, then research it. One fallback only. If that falls too, file nothing and report both picks with what disproved each.

**The shape is deliberate** → the fix is a comment. Propose one line at the exact `file:line` giving the reason the shape is correct, so the next run reads it and moves on.

**Done when**: every `file:line`, count and verdict in the Establish list has been opened and confirmed first-hand.

### 5. File

One issue, titled `[Architecture Review] <names the deepening>`, its body per [ISSUE-FORMAT.md](ISSUE-FORMAT.md). Every step 4 finding lands in a section of the body or in one of step 4's branches.

Before publishing, name the surface and the title, then offer: publish there, publish to a different surface, or hold and print the body.

Write the body to a file and pass it by path (`gh issue create --body-file`), so Mermaid fences and backticks arrive intact. Under `--jira`, the flag is the explicit request `createJiraIssue` requires.

Apply the triage labels per `docs/agents/triage-labels.md`: open design decisions need a human, a fully specified issue is agent-ready.

**Done when**: every step 4 finding has reached its section or its branch, and the issue URL is reported, or the body printed where that was the choice.

## Result file

Under `--unattended`, the last act of every run, wherever it stops, is to write `.arch-review/result.json`:

    {"outcome": "filed" | "commented" | "nothing", "issue": <number, URL or null>, "reason": "<one sentence>"}

- `filed`: a new issue exists.
- `commented`: the run ended on a comment.
- `nothing`: neither.

When a tracker write fails or is denied, leave the file unwritten: its absence fails the run.
