# Issue tracker: GitHub

Issues live in GitHub Issues on `psm8/dev-template`. Use the `gh` CLI for every operation.

## Conventions

- One issue per ticket, created in dependency order (blockers first) so each "Blocked by" names real issue numbers.
- Body: what to build, blocked by, acceptance criteria as checkboxes.
- Blocking: a `Blocked by: #N, #N` line near the top of the body. A ticket is unblocked when every issue it lists is closed.
- Triage state is a label: `needs-triage`, `ready-for-agent`, `ready-for-human`, `wontfix`.
- Conversation and history go in comments, not body edits.
- A pull request that delivers a ticket says `Closes #N`; one that delivers part of it says `Part of #N`.

## Publish a ticket

`gh issue create --repo psm8/dev-template --title "<title>" --body-file <file> --label ready-for-agent`. Create a missing label first with `gh label create`.

## Fetch a ticket

`gh issue view <N> --repo psm8/dev-template --comments`.
