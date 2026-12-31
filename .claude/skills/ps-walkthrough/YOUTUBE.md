# YouTube

`youtube.mjs`, beside this file, uploads the clips of one repo to a channel made for films. It needs Node 22 and no packages.

- **Playlists**: one per application with every current clip, which is its user guide, and one per change with the clips of that change, for the review. A clip is in both.
- **New version**: YouTube cannot replace a video. The new one takes the old one's place in the playlists. The old one keeps its link, is titled "[Outdated]" and links to the new one.
- **Who can watch**: `unlisted` for a public repo, `private` for a private one. Private films open only for the account of the channel, so the user signs in to it on the TV.
- **Format**: 16:9. YouTube shows an upright film of up to 3 minutes as a Short, so put a phone's picture into a wide frame.
- **Upload limit**: YouTube limits the uploads of a channel per day and publishes no number. A new channel took 10. Advanced features (Studio, Settings, Channel, Feature eligibility) can raise it. A run stopped by the limit goes on by itself: `film-retry.yml` starts its publishing again after 24 hours and skips what is there. The clips are kept for 7 days; after that, start the film workflow again.

## Publish

A workflow in the application's repo films on GitHub and then runs `youtube.mjs publish`. Its folder has `<clip>.mp4` and `<clip>.json` with `title` and `description` for each clip. The file name identifies the clip, so keep it when a clip changes; the title can change.

```sh
gh workflow run film.yml --ref <branch> -f change=<name> -f clips="<clip> <clip>"
```

The summary of the run has the links for the change PR. When a flow is gone, start the workflow with `remove="<clip>"`. GitHub starts a workflow by hand or by the clock only when it is also on the default branch.

`film-retry.yml` runs `film-retry.mjs`. It switches itself off when no run waits, and a stopped film run switches it on, so "disabled" in the list of workflows is its normal state.

`walkthroughs/publish.json` has the settings: `{ "to": "youtube", "app": "<name of the application>" }`.

## Set up

Once per channel, by the user, signed in to Google as the account of the films. Use an account made only for them: the login can manage its whole channel, also delete videos. Use a private browser window with only this account: an app made by another account ends in the error `client_user_mismatch`.

1. Open youtube.com and create the channel.
2. Open https://console.cloud.google.com/auth/overview/personal, accept the terms, and create a project and an OAuth client of the type **Desktop app**, without the box for an AI-powered agent. "Personal" means that only this account can use it; Google then neither reviews it nor ends the login after 7 days. Download the client's JSON file.
3. Open https://console.cloud.google.com/apis/library/youtube.googleapis.com, choose the same project, press **Enable**.
4. Run the login with every repo that films. It opens the browser, shows the name of the channel and asks before it saves anything:

   ```sh
   node youtube.mjs login --client <file.json> --repo <owner/name> --repo <owner/name>
   ```

The login goes into the Actions secret `YOUTUBE_CREDENTIALS` of these repos, and nothing stays on the computer. Keep the JSON file in a password manager for the next repo, and delete the download. Whoever can push to one of the repos can use the secret; end its access at https://myaccount.google.com/connections.

A login unused for 6 months ends. Then repeat step 4.
