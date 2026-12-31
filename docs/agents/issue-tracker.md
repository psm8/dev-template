# Issue tracker: GitHub

Issues live in GitHub Issues on `psm8/dev-template`. Use the `gh` CLI for every operation.

## Conventions

- One issue per ticket, created in dependency order (blockers first) so each "Blocked by" names real issue numbers.
- Blocking: a `Blocked by: #N, #N` line near the top of the body. A ticket is unblocked when every issue it lists is closed.
- Conversation and history go in comments, not body edits.
- A pull request that delivers a ticket says `Closes #N`; one that delivers part of it says `Part of #N`.

## Kinds of issues

One label says who acts next, and so what the body looks like. `wontfix` closes any of them.

| Label | What it is | Body |
|---|---|---|
| `needs-triage` | An idea or report the owner has not decided on | Plain words, see below. No acceptance criteria. |
| `ready-for-agent` | A ticket an agent can build | What to build, blocked by, acceptance criteria as checkboxes |
| `ready-for-human` | Decided, but only the owner can do it | The steps, and why an agent cannot do them |

An idea is short enough to read in half a minute:

```markdown
**Problem:** what is annoying or missing today.
**Idea:** what could be better, in a sentence or two.
**Not decided:** the open questions.
**Next step:** for example a prototype, or `/openspec-propose`.
```

An idea is never relabelled `ready-for-agent`. Once the owner decides, `/openspec-propose` writes the tickets, they link to the idea, and the idea is closed.

## Publish a ticket

`gh issue create --repo psm8/dev-template --title "<title>" --body-file <file> --label ready-for-agent`. Create a missing label first with `gh label create`.

## Fetch a ticket

`gh issue view <N> --repo psm8/dev-template --comments`.
