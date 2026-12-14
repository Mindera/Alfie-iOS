---
name: alfie-arch-review
description: Find the one architecture problem most worth fixing, research it first-hand, and file it as a tracker issue.
disable-model-invocation: true
---

# Alfie architecture review

Surface architectural friction and propose **deepening opportunities**: refactors that turn shallow modules into deep ones. The aim is testability and AI-navigability.

One run finds one problem, proves it, and files one issue. Breadth is cheap and disposable; depth is spent on a single winner.

This command is _informed_ by the project's domain model and built on a shared design vocabulary:

- Call the Skill tool with "codebase-design" for the architecture vocabulary (**module**, **interface**, **depth**, **seam**, **adapter**, **leverage**, **locality**) and its principles (the deletion test, "the interface is the test surface", "one adapter = hypothetical seam, two = real"). Use these terms exactly in every suggestion, and don't drift into "component," "service," "API," or "boundary."
- The domain language in `GLOSSARY.md` gives names to good seams; ADRs in `docs/adr/` record decisions this command should not re-litigate.

## Arguments

- `--unattended` — no human is present. Confirm nothing: every step that would ask takes the first option it offers, and reports where it landed.
  Every way the run ends — a stop in step 3, "file nothing" in step 4, the filing in step 5, any other exit — first writes `.arch-review/result.json`: `{"outcome":"filed"|"commented"|"nothing","issue":<number or URL, or null>,"reason":"<one sentence>"}`. `filed`: a new issue exists. `commented`: the run ended on a comment. `nothing`: neither. A tracker write that fails or is denied is not an outcome: write no result file, so the run fails. Attended runs write no result file.
- `--jira` — file to Jira instead of the tracker the repo nominates.

## Process

### 1. Explore

**Scope before you scan: YAGNI.** Deepening a module pays off by making future changes to it easier, so put extra weight on the parts of the codebase that have recently changed. Decide *where* to look before you look:

- If the user named a direction (a module, a subsystem, a pain point), take it, and skip the inference below.
- Otherwise, walk back a good stretch of the commit history (`git log --oneline`) to find the codebase's hot spots, the files and areas that keep coming up, and let those paths pull your attention first. If the changes are scattered with no clear hot spot, widen the net.

Read the project's domain glossary (`GLOSSARY.md`) and any ADRs in the area you're touching first.

Then spawn a sub-agent to walk the codebase. Don't follow rigid heuristics; explore organically and note where you experience friction:

- Where does understanding one concept require bouncing between many small modules?
- Where are modules **shallow**, with an interface nearly as complex as the implementation?
- Where have pure functions been extracted just for testability, but the real bugs hide in how they're called (no **locality**)?
- Where do tightly-coupled modules leak across their seams?
- Which parts of the codebase are untested, or hard to test through their current interface?

Apply the **deletion test** to anything you suspect is shallow: would deleting it concentrate complexity, or just move it? A "yes, concentrates" is the signal you want.

Each run rediscovers from scratch. The tracker holds the only memory between runs.

**Done when**: every hot spot has yielded a named candidate or an explicit pass, and every candidate you called shallow carries its deletion-test verdict.

### 2. Pick

One winner: the candidate with the strongest evidence — a defect you can reproduce, a deletion test that concentrates, call sites you have counted. A live defect outranks latent friction, because a shopper is paying for it today.

Give the winner a **recommendation strength**: `Strong`, `Worth exploring` or `Speculative`. The issue carries the winner alone.

Passing costs nothing: the run repeats and rediscovers, so this run's pass is the next run's candidate. Take the one you can prove now over the one that looks biggest.

Then say in one sentence why this candidate and not the runner-up, naming the runner-up. That sentence reaches the issue: it is the only record of the choice the next run will find.

**Done when**: the winner is named with its strength badge and its one-sentence why.

### 3. Check the tracker

Do this before researching: a match ends the run cheaply.

Read the repo's tracker convention — `docs/agents/issue-tracker.md` in Alfie — and obey it, unless `--jira` overrides it. Where no convention file exists, default to GitHub when `gh` is authenticated against a GitHub remote, and to holding the body otherwise.

Compute the winner's **fingerprint**: `<slug>@<path to the seam>`, e.g. `error-seam@Sources/Core/Services/API/Product`. Week N counts from the first issue carrying that fingerprint, so a fresh filing is week 1.

Read the open and recently closed `[Architecture Review]` issues: from `.arch-review/prior-reviews.json` when it is present, from the tracker with `gh` when it is absent. The file is a JSON array of issues: `{number,title,state,stateReason,body,labels:[name],createdAt,updatedAt,closedAt,author,comments:[{author,body,createdAt}]}`.

Then take two gates in order.

First the fingerprint, first branch that matches:

- **Matches an open issue** → comment `Still present at HEAD <sha> — week N`, name what decayed since with counts (new call sites landed on the bad shape), and stop. At week 3 or more, say plainly that it is structural: it keeps surfacing because something is genuinely wrong.
- **Matches a closed issue that was rejected** → the team decided, and the closed issue is that decision. Stop, and report which issue it was and the reason given.
- **Matches a closed issue that was fixed** → the shape came back. Carry the regression to the second gate: the commit that closed it, and what reintroduced the shape since.
- **No match** → second gate.

Then the field, one open issue at a time:

- **Nothing else open** → continue.
- **Another issue is open, and the winner is a live defect or a regression** → it preempts. Comment on the open issue that it is superseded and still open, then continue.
- **Another issue is open** → comment and stop.

A comment is a write the team sees. Show the issue it lands on and the exact text, then offer: post, edit, or skip.

**Done when**: the run has stopped, or the field is confirmed clear.

### 4. Research the winner

The winner alone, exhaustively. This is the step the run exists for.

Open every file yourself. Every `file:line` reaching the issue is confirmed **first-hand**. A sub-agent's count is a lead to check, never a fact to paste.

Establish:

- The defect proven reachable or unreachable, by tracing the real path.
- Which tests cross the seam, which would break, and which become writable once it moves.
- The call-site count the leverage claim rests on.
- Prior art: `git log -S` on the key symbols, plus closed issues. Did this shape drift, or was it chosen? A shape that drifted names the commit that introduced it; a shape that was chosen routes to the branch below.

**When research disproves the winner**, take the runner-up — but step 3 cleared the field for a fingerprint that no longer applies. Recompute it for the runner-up, rerun step 3 against it, then research it. One fallback: if that falls too, file nothing and report both picks with what disproved them.

**When the shape turns out to be deliberate**, the fix is a comment, not a refactor. Propose one line at the exact `file:line` giving the reason the shape is correct, so the next run reads it and moves on. State the reason only; the code already says what it does.

**Done when**: every `file:line`, count and verdict in the Establish list has been opened and confirmed first-hand.

### 5. File

Read [ISSUE-FORMAT.md](ISSUE-FORMAT.md) for the body. Every step 4 finding lands in a section, or in one of step 4's branches: research that reaches neither was wasted. One issue, titled `[Architecture Review] <names the deepening>`.

**Confirm the destination before publishing.** Name the surface step 3 settled and the title, then offer three ways on:

- publish there,
- publish to a different surface,
- hold, and print the body for review.

The team reads whatever gets published, so the confirmation is the last point at which that is still the user's call.

Publish to the issue tracker on the confirmed surface. Write the body to a file and pass it by path (`gh issue create --body-file`, or the tracker's equivalent). Mermaid fences and backticks reach the tracker intact that way.

Under `--jira`, the flag is the explicit request `createJiraIssue` requires.

Apply the repo's triage labels per its convention. Labels describe readiness: an issue with open design decisions needs a human, a fully specified one is agent-ready.

**Done when**: every step 4 finding has reached its section or its branch, and the issue URL is reported — or the body printed, where that was the choice.
