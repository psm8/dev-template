---
name: ps-autoloop
description: Works through the ready tickets of an OpenSpec change (or a filtered issue list) as stacked PRs, each passing a code-review plus anti-slop review gate.
argument-hint: Repo, OpenSpec change or issue filter, and an optional time budget ("8 hours", "quick prototype")
disable-model-invocation: true
---

# ps-autoloop

Implement tickets one at a time, test first, and open one PR per ticket. A ticket ships only through the **gate**: `code-review`, `ps-anti-ai-slop-code-review` and `ps-break-it` are re-run until a round leaves nothing to fix, and the repo's check command is green.

Needs: the `ps-solid` skill (psm8/solid-skills; its `ps-solid-agent` is better where the harness supports agents: copy `agents/ps-solid-agent.agent.md` to `~/.claude/agents/`), `code-review` and `retro` from mattpocock/skills, `ps-anti-ai-slop-code-review` and its prerequisites, `ps-break-it`, `gh` or a GitLab MCP, and the `openspec` CLI for OpenSpec changes.

Leading words:

- **change**: one OpenSpec change (`openspec/changes/<name>/`) or, without OpenSpec, the issue set the user named.
- **frontier**: open tickets whose blockers all have a gated PR, and that nobody else has claimed. Tickets claimed by your own identity are resumable.
- **gate**: the review round above. **Round**: one pass of the reviewers plus the fixes.
- **check command**: what the repo calls "done" (AGENTS.md, CI workflow, or the build's verify target).

## Before the first ticket

1. Read `AGENTS.md`, `docs/agents/issue-tracker.md`, the coding-standards file, git hooks (`core.hooksPath`, `.githooks/`, `.husky/`), harness hooks, and the CI workflow. Learn the check command.
2. With OpenSpec: run `openspec instructions apply --change <name> --json`. Stop if it is `blocked` or `all_done`, or if `tasks.md` has no `#<ticket>` lines: the human "go" on the tickets has not happened. Never run grilling, propose, update-change or archive yourself. Where the apply instruction differs from this skill, this skill wins.
3. Read every ticket of the change: `Blocked by`, status, assignee, linked PRs, comments. A ticket is **claimed** when it has an assignee, `Status: claimed`, a "working on it" comment, or an open PR that is not yours. Skip claimed tickets.
4. With OpenSpec, tick the `tasks.md` box of every ticket whose PR has merged into the change branch, and commit that to the change branch.
5. If the change directory or tracked ticket files are untracked or dirty, commit them to the change branch first, so worktrees see them. Local tracker files that git ignores on purpose are written in the main working tree.
6. Set the budget (see **Time**) and write the plan in chat: frontier, stacks, budget. Then start without waiting.

## Stacks

- **Change branch**: `<type>/<change-name>` from the default branch. Without OpenSpec, the default branch plays this role.
- **Ticket branch**: `<type>/<NN>-<slug>`. Its base is its single blocker's branch, or the change branch for a ticket with no blockers. Each ticket PR targets its base, so the stack reviews one ticket at a time.
- **Change PR** (only when the change branch is not the default branch): one PR from it to the default branch, opened as a draft with the first ticket PR. Its body lists `Closes #<n>` for every ticket whose acceptance criteria are all met; closing keywords act only on merges into the default branch, so this PR is the one that closes the tickets. With OpenSpec, archive runs on this branch before the squash-merge.
- A ticket blocked by tickets on **different** branches waits until those merge into the change branch. Report it as waiting; never merge stacks together yourself.
- **The user reviews and merges every PR**, fixes found late included. Merge one yourself only when the user named that PR or its ticket for merging; that does not cover a PR opened afterwards. Keep working meanwhile: stack the next PR on the unmerged one, and give the user the links in merge order at the end.
- Frontier tickets may run in parallel (at most 3), each in its own `git worktree` on its own ticket branch. Never switch, stash or reset the user's working tree.
- Once a branch is pushed, merge its base into it; do not rebase. When a parent is squash-merged, retarget the child PR to the parent's target.
- When a gated branch gets a new commit (CI fix, review comment), merge it into every descendant branch, run each one's check command, and re-run the gate on any descendant whose diff against its base changed.

## Per ticket

1. **Claim**: assign yourself, or set `Status: claimed` in a local ticket, before any work.
2. **Implement**: spawn `ps-solid-agent` (if missing, a general-purpose subagent told to use the `ps-solid` skill) with the ticket, its story delta (OpenSpec) and the coding-standards path. Brief: test first; the smallest change that meets the acceptance criteria; no new abstraction, parameter or wrapper the ticket does not need; keep existing names; do not touch another ticket's scope. Commit with conventional commits; let hooks run.
3. **Gate**: run the reviewers on `git diff <base>...HEAD` (see **Gate**).
4. **Triage** every finding before fixing it. Verify it against the code, the ticket and `docs/adr/`. Reject it with a one-line reason when it repeats a recorded decision, needs work another ticket owns, or is wrong.
5. **Fix** the accepted blocking findings in one new commit (or the ticket's fix commit, if the repo prefers one). Run the check command. Go to step 3.
6. **Pass**: push, open the PR (draft while its base is unmerged). PR body: the owner section from `ps-break-it` first, then what was built, `Refs #<n>` and whether every acceptance criterion is met (when the base is the default branch, `Closes #<n>` or `Part of #<n>` instead), rejected findings with reasons, non-blocking findings left. Watch the PR's CI while starting the next frontier ticket; red CI is a blocking finding and its fix counts as a round.
7. **Record**: tick the verified acceptance criteria, set the tracker's "in review" state (or a `gated` label or line), comment with the PR link, and add `Closes #<n>` to the change PR when every criterion is met. The `tasks.md` box waits for the merge (see **Before the first ticket**); the change PR's merge closes the issue.

## Gate

Subagents cannot start subagents, so run `code-review` from the main loop (it starts its own Standards and Spec sub-agents) and `ps-anti-ai-slop-code-review` as one subagent alongside it.

Each reviewer gets: the diff command, the ticket and delta, the other tickets of the change (so it does not flag scheduled work), and this note: "No human is available: infer, state assumptions, do not ask. Read-only. Skip writing `ai-reports/`; return the report in chat. Tag every finding with its source dimension (critique, SOLID, anti-slop), the critique bucket, the anti-slop severity and the LOC class."

A finding is **blocking** when it is:

| Reviewer | Blocking | Not blocking |
|---|---|---|
| `code-review`, Spec axis | (a) missing or partial requirement; (b) unrequested behaviour; (c) implemented but wrong | none: every Spec finding blocks |
| `code-review`, Standards axis | a hard violation of a documented repo standard | baseline smells (always judgement calls) |
| `ps-anti-ai-slop-code-review` | critique's **Change before review** bucket; anti-slop **high** severity; any `REMOVING LOC` finding that deletes code the ticket added and does not need | everything else |

- Non-blocking findings are applied only when they are `REMOVING LOC` or `REPLACING LOC`; the rest go into the PR body.
- The gate passes on a **clean round**: the reports, after triage, hold no finding to apply (blocking, `REMOVING LOC` or `REPLACING LOC`), `ps-break-it` left no bug and no gap, and the check command is green. Any applied fix, blocking or not, starts another round.
- **Round cap**: 10 rounds per ticket, a guard against loops. Stop the ticket earlier when the same blocking finding comes back after a fix, or a fix would add more than about 5 net lines outside the ticket's scope. A stopped ticket gets a comment saying why, its claim is released, and the loop continues with tickets that do not depend on it.

### Break it

Run `ps-break-it` once both reviewers have nothing left to apply, and again after any later change to production code or tests, on the changed behaviour only. It skips tickets that do not change what the application does.

- **Blocking**: every bug and every gap. Fix the bug, or add or strengthen one test. A surviving break that nobody would notice points at code the ticket may not need: remove it, or give the reason in the PR body.
- **Not blocking**: a Decide line. Leave the behaviour as it is; the owner answers it in the final report.

## Optional steps

- **Benchmark**: only when the ticket names the workload, the environment and the pass criteria; otherwise use `Part of #<n>` and report it as needing a human. Run `ps-backend-benchmark` after the gate, in its own bench directory, and only if the remaining budget covers its ladder. A failed pass criterion is an unmet acceptance criterion: no `Closes`, ticket stopped.
- **Retro**: `retro` is user-invoked, so you cannot run it. Recommend `/retro` in the final report when a ticket hit the round cap, the loop stopped, or a reviewer and the user's instructions disagreed.

## Time

- No budget given: work until the frontier is empty or a stop below fires.
- **Large budget** ("you have 8 hours"): use the surplus only on ready tickets of the change, through the normal per-ticket flow. Never produce experiment results the repo expects a human to predict or run first (check AGENTS.md). Do not add scope.
- **Quick prototype**: one branch and one PR for the whole change, no benchmark. The gate still runs per ticket, to a clean round.
- At about 80% of the budget, finish the ticket in progress and start no new one.

## Stop and report

Stop the whole loop when: the check command is red on the change branch itself; implementation shows a design problem that affects every ticket (suggest `/openspec-update-change`); the frontier is empty; the budget ends.

A red check after a fix is a failed round under the ticket's cap. An unclear ticket, or one that would need narrowing or deferring specified behaviour, stops only that ticket and its dependents.

Before the report, do the "Whole change" run of `ps-break-it` on the last branch of each stack. A bug or gap it finds goes through the gate on the ticket branch it belongs to, or, when that ticket is already merged, on a new branch with its own PR to the change branch, stacked when there are several.

Final report in chat:

- the change PR link, then per ticket: PR link, base, rounds used, gate result, rejected findings with reasons, CI state;
- tickets waiting or stopped, and why;
- the joined **Decide** and **Read** list of all PRs, from the whole-change run above;
- merge order for the human;
- next steps: merge the stack; with OpenSpec and all boxes ticked, `/openspec-archive-change`; `/retro` if recommended above.
