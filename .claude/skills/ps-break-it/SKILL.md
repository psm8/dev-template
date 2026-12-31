---
name: ps-break-it
description: Breaks finished code on purpose and feeds it wrong entries, has a fresh agent check the results, and tells the owner what to decide, what to read and what is proven. Use when a ticket, branch or pull request is finished and before its owner reviews it, or when the user asks what tests miss or whether finished work can be trusted.
---

# ps-break-it

The **owner** merges the code and has little time to read it. This skill replaces most of that reading with evidence, and leaves the owner what only they can settle.

- **break**: one deliberate mistake in the code, the kind a teammate could make.
- **caught**: a named test ran and failed on its assertion or expected exception, because of the break. An exit code, a compile error, a timeout or a killed run is no result: repair the break and run it again.
- **survived**: the whole suite stayed green, and no walkthrough scene checks that behaviour.
- **wrong entry**: a value or an order of steps that a hurried user or another system could send to the intact code.

Input: the diff command, and the ticket, spec and design behind it. Skip a diff that does not change what the application does (docs, formatting, configuration of tools) and say so.

Two fresh subagents do the work: the **breaker**, who wrote neither the code nor its tests, then the **checker**, who is neither the implementer nor the breaker. Start both from the main conversation, because subagents cannot start subagents. They work in a scratch clone and leave the user's checkouts, real data and running applications alone. Give each the section below that is theirs, the input, and the hard limits of the repo.

## Breaker

1. Run the affected tests on the intact code. They must pass.
2. List every acceptance criterion, and every rule, branch, calculation, query and failure path in the diff, before reading the tests. Choose at least one break for each, the most harmful one that is plausible. A list of what the implementer already broke stays unread.
3. Apply one break at a time and run the affected tests with the build cache off. Restore the code after each.
4. Run every break that stayed green against the whole suite, and look for a scene that checks it, before calling it survived.
5. Feed the intact code wrong entries, through the real use cases and storage where possible: values that contradict each other, amounts and dates far out of range, invisible characters from a paste, steps skipped or done out of order. Go through every value a user or another system can enter. For each one accepted without a word:
   - the spec or the application's own message forbids it: **bug**;
   - the spec or design accepts it: nothing to report;
   - neither says anything: a **Decide** line. Leave the behaviour as it is.
6. Return one table row per criterion and rule: the break as `path:line`, caught by which test or survived, and the output line that shows it. Then every bug and Decide line with the exact entry, and whether it was run or only read.

Done when every criterion and rule has a row, every break has a result, and every enterable value was tried or is listed as not tried.

Judge each survivor: **gap** when a user, stored data, money, security or an external caller would notice, with one line on the effect; otherwise the code may not be needed, so name it.

## Owner section

Write it from the breaker's results, at most 15 lines, headed `## For the owner`:

- **Decide**: choices left open by the ticket, spec, design and ADRs: what the application does today, the alternative, and what changing it later costs.
- **Read**: the places where a mistake is expensive and only the owner's own knowledge settles it, as `path:line` with the question to answer there.
- **Proven**: each acceptance criterion with the test or run that shows it, and caught/total.
- **Not proven**: the gaps, and everything claimed but not seen in output, including manual checks not done.

Order each list by the cost of a mistake. Write "None" under an empty heading. Use plain words from the project's glossary.

## Checker

Tries to prove the owner section wrong, and returns corrections with evidence:

1. Rerun every demonstrated bug, and look for another layer that prevents it. Recount the results from the output. A sample of the caught rows must have failed because of their break.
2. Search the spec, design, ADRs, tickets and pull request texts for each Decide line, and drop the decided ones, naming the place.
3. Read each Read place. Answer the question where the code answers it, and keep the rest.
4. Judge the severity of each bug and gap again: who is hurt, how often, and what limits the damage.
5. Read the riskiest code of the diff for an expensive mistake that nobody listed. Spend most of the effort here.

Apply the corrections to the owner section. A line the checker could not confirm moves to **Not proven**.

## Whole change

For several tickets or stacked pull requests, run it on each one, then once more on the last branch with the diff of all of them. This run covers only what crosses tickets: a rule one ticket sets and another bypasses, values that travel between them, and owner sections that contradict each other. Then join all Decide and Read lines into one list, most expensive mistake first.

## Report

- **Chat**: bugs, the owner section, and the gaps with their effect.
- **Pull request**: put the owner section at the top of the description of the user's own pull request, replacing an earlier one and leaving the rest as it is. A security hole in a public repository goes to chat only.

The skill reports. Fixing bugs and adding tests for gaps belongs to whoever called it: each fix starts with a failing test, and each new test must catch the break that survived.
