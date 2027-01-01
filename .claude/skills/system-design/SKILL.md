---
name: system-design
description: Makes or reshapes docs/system.md, the one-page map of a whole system.
disable-model-invocation: true
---

Call the Skill tool twice, for "grilling" and "domain-modeling". Where they differ from this file, this file wins. Then take the branch that fits.

A system of several repositories has one page. When one of them is private, the page lives there. It links files in the others by full address.

## No page yet

1. Read the docs, open changes, open issues, code and deploy files of every repository in the system. Write `docs/system.md` from [TEMPLATE.md](TEMPLATE.md) before the first question. Draw only what is built. List the rest in one line under the map, with any number it promises and links to its ADRs and issues (a change folder is deleted at archive): "Not built yet: ...". Something deployed counts as built, also while its ticket is open.
2. Compare the numbers at both ends of every line, also in open changes and issues, and every promised number, built or not, with the setting that limits it in the deploy and config files: timeout, quota, size. Where they differ, write both on the page and "disputed" until the user settles it.
3. Grill only about clashes, gaps, and choices that are costly to undo and have no written reason. At most five questions a round, the costliest first; say how many wait. Recommend an answer, except for step 4.
4. Ask for a past reason without suggesting one: "Why X? I found no reason." A "yes" to your guess would record your reason as the user's. "No strong reason" is a full answer: write it down as such.
5. Check facts the user states against the code.
6. Change only the page, ADRs the user agrees to, and, once the user accepts the page, one line in the `AGENTS.md` of every repository of the system: "The whole system on one page, with its promises: `docs/system.md`", with the repository's name where the page lives elsewhere. List what is wrong in other files at the end.

`npx openspec-matt lint` checks the format and the links inside this repository. Check the links to other repositories yourself, and that each of their ADRs is linked.

Done when lint passes, nothing is disputed, and every reason on the page has a source: a file, or the user's own words. Before you say so, check each sentence with "every", "all", "only", "never", "nothing" or "exactly" against the code.

## Page exists

1. Say in at most five lines what the idea touches: parts, promises, decisions.
2. Grill the shape, at most five questions a round:
   - which promises stop being true, and who relies on them;
   - who owns each piece of data, and what still works when a part is down;
   - the one or two choices that are costly to undo, each with the best rejected answer;
   - what should be open for extension, naming the concrete second case;
   - the way from today, with stored data and installed apps.
3. The map and the promises keep showing the running system. Costly choices become ADRs marked "not built yet". Under `## Next shape`, link them and list the steps in order, one line each.

Done when `npx openspec-matt lint` passes and the first step could start as a normal change. Stop there.
