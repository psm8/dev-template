---
name: ps-walkthrough
description: Performs finished work as scenes on the packaged application, checks each result and films it, so one script is both the acceptance check and the user's video. Use when finished work is ready for acceptance, when a change alters behaviour visible from outside, or when the user asks for a walkthrough, tutorial or onboarding video.
---

# ps-walkthrough

A **scene** is one user task, or one step of it: what is said, a real action on the packaged application, and a check of the result. The same scene runs with or without the camera.

- **Check run**: all scenes, no camera. Runs in CI on every pull request.
- **Film run**: the new and changed scenes, with camera, captions and voice. Runs at acceptance.

Scenes, fakes and the runner live in the application's repo, in `walkthroughs/`. Read its README and an existing scene first, and extend that runner. With no runner yet, build the smallest one its scenes need, in Node with Playwright.

## Scenes

- **Which stories**: every added or changed story whose behaviour is visible from outside gets a scene. Every other story names the test that covers it.
- **Application**: the packaged artifact, started locally with a fresh database. External services are small fake servers that it calls over HTTP, so its real client code runs. A scene shows the application doing the task; the output of a test suite is not a scene.
- **Data**: invented, and prepared through the application's own interface.
- **Check**: compare the actual result with the expected one: response, exit code, or what is on the page. Read the database or file store only when nothing visible from outside shows the result, and only read.
- **Narration**: say what the user can do and what they will see. It is also the caption, and the name of the scene when it fails.
- **Red once**: break the application where the narration makes its claim, and see this scene fail on its own check. Then restore it and see it pass. A scene that stayed green is fixed and broken again. Report every break that stayed green.

A ticket that changes a story updates its scene in the same pull request.

## Film

- A page is filmed as it is. For a service, show the live output in a terminal-style page and film that: the command, the expected and the actual result, and the input when it is a picture. Print only what the application returned.
- An Android app is driven and filmed on an emulator: read [`ANDROID.md`](ANDROID.md) before writing or running its scenes.
- Voice and language are the application's own setting; the default is English, Microsoft Zira. Speak all scenes first, then hold each scene at least as long as its speech.
- One clip per topic, made of the scenes a user would look for together, usually 30 to 90 seconds. A changed story then only needs its own clip again.
- A failed scene ends the run with an error and leaves no video.
- Look at a frame of every scene: text readable, nothing cut off, no secret on screen.

## Acceptance

1. **Match**: list every story the change adds or changes next to its scene or its named test. Done when no story is without one.
2. **Check run** on the change branch, or on the last fix branch stacked on it, from a fresh package. Done when every scene passes.
3. **Red once** for each new or changed scene that has no recorded break yet.
4. **Film run** for the new and changed scenes. A change with none needs no film.
5. **Publish** the clips (below), and remove or replace clips that show a flow as it no longer is.
6. **Record** in the change PR: the commit, the table from step 1, the breaks, and the links to the clips.

The change is accepted only when all six are done. If the user overrides a stop, write their reason in the change PR.

**A scene finds a bug**: when the application contradicts the spec, fix it in a pull request to the change branch, with a failing test first. Leave the merge to the user, who reviews each fix, and keep going: return to step 2 on the fix branch, and stack the next fix as a pull request on the previous one. At the end, give the user the links in merge order. When their review changes a fix, repeat from step 2. When the spec itself looks wrong, or the fix needs a design decision, stop and report.

## Publish

`to` in `walkthroughs/publish.json` names the place. When it is missing, ask the user once and save the answer. When publishing there fails, stop and report; use no other place instead.

- `youtube`: for watching on a TV, with playlists. Read [`YOUTUBE.md`](YOUTUBE.md) before the first upload or the setup.
- `wiki`: `<repo>.wiki.git`. One page per application: a title and a line or two per task, with its clip.
- `release`: a GitHub release, with the same text as its description.

Videos stay out of the application's git history.
