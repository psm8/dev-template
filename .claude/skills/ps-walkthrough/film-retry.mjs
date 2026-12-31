// Starts the publishing of film runs again that the upload limit of YouTube stopped. Needs Node 22 or newer and no packages.
// Run by the workflow film-retry.yml, with GITHUB_TOKEN (actions: write) and GITHUB_REPOSITORY. Rules: YOUTUBE.md.
import { pathToFileURL } from 'node:url'

const HOUR = 3_600_000
/** The clips of a run are kept for 7 days. */
const KEPT = 7 * 24 * HOUR
/** The limit of YouTube is one of 24 hours. */
const PAUSE = 24 * HOUR
/** One runs and one waits: GitHub cancels a third run of the group "film". */
const AT_ONCE = 2
/** film.yml has this step in its job "publish". It succeeds only after a stop by the limit. */
const STOPPED = 'try again tomorrow'

export async function retry({ repo, token, base = 'https://api.github.com', now = Date.now(), log = console.log }) {
  const call = async (method, path) => {
    const answer = await fetch(`${base}/repos/${repo}/actions/${path}`, {
      method,
      headers: { authorization: `Bearer ${token}`, accept: 'application/vnd.github+json' },
    })
    if (!answer.ok) throw new Error(`GitHub refused ${method} ${path}: ${answer.status} ${await answer.text()}`)
    return method === 'GET' ? answer.json() : undefined
  }

  // Off before the look: a film run that stops meanwhile switches it on again, and that stays.
  await call('PUT', 'workflows/film-retry.yml/disable')
  const since = new Date(now - KEPT).toISOString().slice(0, 19) + 'Z'
  const { workflow_runs: failed } = await call('GET', `workflows/film.yml/runs?status=failure&per_page=100&created=%3E${since}`)
  const waiting = []
  for (const run of failed) {
    const { jobs } = await call('GET', `runs/${run.id}/jobs?per_page=100`)
    const stop = jobs.flatMap(({ steps }) => steps ?? []).find(({ name, conclusion }) => name === STOPPED && conclusion === 'success')
    if (stop) waiting.push({ ...run, stopped: Date.parse(stop.completed_at) })
  }
  if (!waiting.length) return log('No film run waits. This workflow is off until one does.')
  await call('PUT', 'workflows/film-retry.yml/enable')

  waiting.sort((one, other) => one.run_number - other.run_number)
  const due = waiting.filter(({ stopped }) => now - stopped >= PAUSE).slice(0, AT_ONCE)
  for (const run of due) {
    await call('POST', `runs/${run.id}/rerun-failed-jobs`)
    log(`Started again: ${run.html_url}`)
  }
  log(`${waiting.length - due.length} more waiting`)
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  retry({ repo: process.env.GITHUB_REPOSITORY, token: process.env.GITHUB_TOKEN }).catch((error) => {
    console.error(error.message)
    process.exitCode = 1
  })
}
