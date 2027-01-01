# devtemplate

A Java, Maven and Spring Boot service.

<!-- template-only -->
> **This is `dev-template`**, a private GitHub template for new Java 25 / Maven / Spring Boot projects. It is a working
> project named `devtemplate`: `node scripts/init-template.mjs` renames it, and this block disappears.

## What is inside

| Area | Files |
|---|---|
| Build | Parent `pom.xml` (Spring Boot parent, Spotless ratchet from `origin/main`, enforcer, JaCoCo, surefire for unit tests, failsafe for `*IntegrationTest`), `mvnw`, `.java-version`, `.mvn/` (Central only, local build cache) |
| Code | `devtemplate-app`: one hexagonal module (domain, use case, web adapter) with tests. `devtemplate-architecture-tests`: [ps-archunit](https://github.com/psm8/ps-archunit) tiers over every module |
| CI | `.github/workflows/`: build, integration (Testcontainers), docs (actionlint, zizmor, shellcheck, lychee, OpenSpec), secrets (gitleaks), pr-title, renovate, film (started by hand: films the walkthroughs and puts them on YouTube), film-retry (goes on after the daily upload limit; off when nothing waits). Actions pinned by SHA. Every workflow runs `scripts/ci-local.sh`, so a local run is the CI run |
| Git hooks | `.githooks/`: pre-commit (gitleaks, Spotless on staged Java, `~/.config/git/hooks/pre-commit` if present), commit-msg (Conventional Commits), pre-push (memory export reminder) |
| Agents | `AGENTS.md`, `CODING_STANDARDS.md`, `GLOSSARY.md`, `docs/adr/`, `openspec/` (openspec-matt schema), skills pinned in `skills-lock.json`, `.claude/settings.json` (JDK env at session start, verify on stop) |
| Setup | `scripts/init-template.mjs`, `bootstrap.sh`, `scripts/gh-repo-settings.sh`, `scripts/memory-export`, `scripts/memory-import` |

## New project

1. On GitHub: **Use this template** → private repo `<name>`, then `git clone` it.
2. `node scripts/init-template.mjs <name> <groupId> <basePackage> 25 [--description "<one sentence>"]`
   renames the project, packages and modules, and creates the age keypair for the Hindsight memory export.
   It prints the private key once: **store it in your password manager**. Needs `age-keygen`
   1.3 or newer (`winget install FiloSottile.age` or `brew install age`); keys are post-quantum.
3. `bash bootstrap.sh`
4. Commit, push, then `bash scripts/gh-repo-settings.sh` (squash merges titled by the PR, merge commits for stacked PRs, secret scanning with
   push protection, branch protection on `main` requiring the CI jobs, issue labels). Set the secrets it lists.

The template repo itself skips the integration workflow (`is_template`); projects made from it run everything.
<!-- /template-only -->

## Build

```sh
scripts/ci-local.sh                 # everything CI runs: build integration docs secrets
scripts/ci-local.sh build           # enforcer, -Werror compile, unit tests, ArchUnit, JaCoCo, Spotless
scripts/mvnq -pl devtemplate-app -am verify   # one module, short output, full log in .logs/
./mvnw -Pformat verify              # format, then verify
```

A missing tool fails the job with an install hint; `shellcheck`, `lychee`, `zizmor` and `gitleaks` also run from their
pinned Docker images when the binary is missing. Optional: `export MVN=mvnd` runs every script on the
[Maven daemon](https://github.com/apache/maven-mvnd). The local Maven build cache restores unchanged modules
(off in CI; off for one run with `-Dmaven.build.cache.enabled=false`).

New machine or fresh clone: `bash bootstrap.sh`. It prints one line per item (OK, FIXED or MISSING): git hooks,
JDK from `.java-version`, gitleaks, age, Node tools (OpenSpec, openspec-matt, skills), skills from `skills-lock.json`,
OpenSpec skills, the Hindsight plugin, code-review-graph and its graph of this repo, and the memory import.

## AI workflow

1. **Issue.** Every piece of work starts as a GitHub issue; an idea in plain words is enough (`docs/agents/issue-tracker.md`).
   Before work that reshapes the whole system, `/system-design` makes or updates its one-page map, `docs/system.md`.
2. **Propose.** `/openspec-propose`: grilling (`grilling`, `grill-with-docs`), the glossary and ADRs (`domain-modeling`),
   a proposal with design, specs and tasks, then tickets as GitHub issues (`to-tickets`) once you say go.
   A change that adds or moves screens gets a clickable prototype first (`prototype`), you pick a version, and every PR
   that changes a screen shows it in screenshots.
3. **Build.** `/ps-autoloop <change>`: one ticket at a time, test first through the `ps-solid-agent` subagent
   (`ps-solid`), one stacked PR per ticket.
4. **Review.** Each PR passes `code-review` (standards and spec) and `/ps-anti-ai-slop-code-review`
   (`ps-contribution-critique`, `ps-solid`, `anti-slop`) until a round finds nothing. Then `ps-break-it` breaks the
   code, tries wrong entries and starts the PR description with what the owner has to decide and read. `wait-what` when a
   review or plan is unclear.
5. **PR.** Stacked PRs merge into the feature branch with a merge commit, bottom one first: a squash replaces commits the
   next PR still contains and makes it conflict. Everything merges into `main` by squash, with the PR title as the commit
   subject. When every ticket is merged, `/openspec-archive-change`
   first has the finished change performed and filmed (`ps-walkthrough`, hook in `openspec/config.yaml`), then folds it
   into `docs/specs/`, `GLOSSARY.md` and `docs/adr/`. `.github/workflows/film.yml` makes the films; for YouTube, set up
   the login once (`YOUTUBE.md` of `ps-walkthrough`). `handoff` passes unfinished work to a new session;
   `writing-for-agents` keeps `AGENTS.md` and skills short.

The `.claude/settings.json` hooks set `JAVA_HOME` from `.java-version` at session start and run `./mvnw -Pformat verify`
(offline, only the changed modules) when Claude stops after changing build inputs. Hindsight and code-review-graph
hooks are user-level: their own installers register them (bootstrap runs them).

## Hindsight memory

The [Hindsight](https://github.com/vectorize-io/hindsight) bank of this repo (`coding-agent::<repo dir>`) travels
with the repo, encrypted with [age](https://github.com/FiloSottile/age) to the public key in `.hindsight/recipient.txt`.

- **Before you switch machines:** `scripts/memory-export`. It exports the bank from the local daemon, encrypts it and
  force-pushes it as the single commit of the orphan branch `hindsight-memory`, so `main` never carries the blob.
  The pre-push hook reminds you when the export is missing or older than 14 days.
- **On the other machine:** put the private key from your password manager in `~/.config/dev-template/age.key`
  (one `AGE-SECRET-KEY-…` line per project), then `bash bootstrap.sh`, or `scripts/memory-import` directly.
  Import restores into a fresh bank only: if the bank already exists it says so and stops; it never merges.

`HINDSIGHT_URL` (default `http://127.0.0.1:9077`), `HINDSIGHT_BANK` and `HINDSIGHT_AGE_KEY_FILE` override the defaults.
