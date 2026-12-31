// Puts the clips of a walkthrough on YouTube, for the TV. Needs Node 22 or newer and no packages. Setup: YOUTUBE.md.
//
//   node youtube.mjs login --client <file.json> --repo <owner/name> [--repo ...]
//   node youtube.mjs publish <folder> --repo <owner/name> --visibility <private|unlisted> [--app <name>] [--change <name>]
//        [--commit <sha>] [--run <number>]       exit code 75: stopped by the upload limit, start it again tomorrow
//   node youtube.mjs remove <clip ...> --repo <owner/name>
//
// <folder> has <clip>.mp4 and <clip>.json ({"title": ..., "description": ...}) for each clip.
import { execFileSync, spawn } from 'node:child_process'
import { createHash, randomBytes } from 'node:crypto'
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { createServer } from 'node:http'
import { join } from 'node:path'
import { setTimeout as wait } from 'node:timers/promises'
import { pathToFileURL } from 'node:url'
import { parseArgs } from 'node:util'

const SECRET = 'YOUTUBE_CREDENTIALS'
const SCOPE = 'https://www.googleapis.com/auth/youtube'
const OUTDATED = '[Outdated] '
const MAX_TITLE = 100
const TRY_LATER = 75
const SCIENCE_AND_TECHNOLOGY = '28'

// ---- Clips

export function readClips(folder) {
  const names = readdirSync(folder).filter((file) => file.endsWith('.mp4')).map((file) => file.slice(0, -4)).sort()
  if (!names.length) throw new Error(`no .mp4 in ${folder}`)
  return names.map((name) => {
    const about = join(folder, `${name}.json`)
    if (!existsSync(about)) throw new Error(`${name}.mp4 has no ${name}.json with its title`)
    const { title, description = '' } = JSON.parse(readFileSync(about, 'utf8'))
    if (!title) throw new Error(`${name}.json has no title`)
    return { name, title, description, file: join(folder, `${name}.mp4`) }
  })
}

/** The last line of a description. It finds the video or playlist again, whatever its title is by then. */
const mark = (repo, what) => `walkthrough:${repo}/${what}`
const has = (item, line) => (item.snippet.description ?? '').split('\n').includes(line)
const filmed = ({ snippet }) => {
  const [, commit, run = 0] = /^Filmed on commit (\w+)(?:, run (\d+))?\.$/m.exec(snippet.description ?? '') ?? []
  return { commit, run: Number(run) }
}
/** YouTube refuses < and > in texts. */
const clean = (text) => text.replaceAll('<', '‹').replaceAll('>', '›')
const titled = (text) => clean(text).slice(0, MAX_TITLE)

// ---- YouTube

export class YouTube {
  #base
  #token

  constructor(token, base = 'https://www.googleapis.com') {
    this.#token = token
    this.#base = base
  }

  /** YouTube needs a moment before it knows a new playlist or video everywhere. An upload is never sent twice. */
  async #call(method, path, query, body) {
    for (let attempt = 1; ; attempt++) {
      const answer = await fetch(`${this.#base}/youtube/v3/${path}?${new URLSearchParams(query)}`, {
        method,
        headers: { authorization: `Bearer ${this.#token}`, 'content-type': 'application/json' },
        body: body && JSON.stringify(body),
      })
      if (answer.ok) return answer.status === 204 ? undefined : answer.json()
      const text = await answer.text()
      const isPassing = answer.status >= 500 || answer.status === 409 || /(playlist|video)NotFound/.test(text)
      if (!isPassing || attempt === 4) throw new Error(`YouTube refused ${method} ${path}: ${answer.status} ${text}`)
      await wait(attempt * 1_000)
    }
  }

  async #all(path, query) {
    const found = []
    for (let pageToken; ; ) {
      const page = await this.#call('GET', path, { ...query, maxResults: 50, ...(pageToken && { pageToken }) })
      found.push(...(page.items ?? []))
      if (!(pageToken = page.nextPageToken)) return found
    }
  }

  channel = async () => (await this.#call('GET', 'channels', { part: 'snippet', mine: true })).items?.[0]

  playlists = () => this.#all('playlists', { part: 'snippet', mine: true })

  createPlaylist = (title, description, visibility) =>
    this.#call('POST', 'playlists', { part: 'snippet,status' }, { snippet: { title: titled(title), description }, status: { privacyStatus: visibility } })

  itemsOf = (playlist) => this.#all('playlistItems', { part: 'snippet', playlistId: playlist.id })

  add = (playlist, videoId, position) =>
    this.#call('POST', 'playlistItems', { part: 'snippet' }, {
      snippet: { playlistId: playlist.id, resourceId: { kind: 'youtube#video', videoId }, ...(position !== undefined && { position }) },
    })

  takeOut = (item) => this.#call('DELETE', 'playlistItems', { id: item.id })

  async upload(file, { title, description, visibility }) {
    const about = {
      snippet: { title: titled(title), description, categoryId: SCIENCE_AND_TECHNOLOGY },
      status: { privacyStatus: visibility, selfDeclaredMadeForKids: false },
    }
    const film = readFileSync(file)
    const start = await fetch(
      `${this.#base}/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status&notifySubscribers=false`,
      {
        method: 'POST',
        headers: {
          authorization: `Bearer ${this.#token}`,
          'content-type': 'application/json',
          'x-upload-content-type': 'video/mp4',
          'x-upload-content-length': String(film.length),
        },
        body: JSON.stringify(about),
      },
    )
    if (!start.ok) {
      const text = await start.text()
      if (text.includes('uploadLimitExceeded')) {
        const error = new Error('The channel has reached its upload limit of today. Run the same again tomorrow: what is there already is skipped.')
        throw Object.assign(error, { exitCode: TRY_LATER })
      }
      throw new Error(`YouTube refused ${file}: ${start.status} ${text}`)
    }
    const answer = await fetch(start.headers.get('location'), { method: 'PUT', headers: { 'content-type': 'video/mp4' }, body: film })
    if (!answer.ok) throw new Error(`YouTube refused ${file}: ${answer.status} ${await answer.text()}`)
    const video = await answer.json()
    const actual = video.status.privacyStatus
    if (actual !== visibility) throw new Error(`YouTube made ${link(video.id)} ${actual}, not ${visibility}`)
    return video
  }

  /** The old video keeps its link, for whoever has it. */
  async markOutdated(videoId, replacement) {
    const video = (await this.#call('GET', 'videos', { part: 'snippet', id: videoId })).items?.[0]
    if (!video || video.snippet.title.startsWith(OUTDATED)) return
    const { title, description, categoryId } = video.snippet
    const reason = replacement ? `Outdated. The current video: ${link(replacement)}` : 'Outdated: the application no longer works like this.'
    await this.#call('PUT', 'videos', { part: 'snippet' }, {
      id: videoId,
      snippet: { title: titled(OUTDATED + title), description: `${reason}\n\n${description}`, categoryId },
    })
  }
}

const link = (id) => `https://youtu.be/${id}`
const playlistLink = ({ id }) => `https://www.youtube.com/playlist?list=${id}`

// ---- Publish

/**
 * Every clip is in the playlist of the application, which is its user guide, and in the one of the change, which is for
 * the review. A new video takes the place of the one before in both. A clip that is there from the same commit is skipped,
 * so a run that stopped can be started again. By then a later run may have filmed the clip again: the newer film stays.
 */
export async function publish(youtube, { clips, repo, app = repo.split('/')[1], change, visibility, commit, run, log = console.log }) {
  const playlists = await youtube.playlists()
  const wanted = [{ title: app, line: mark(repo, 'guide') }]
  if (change) wanted.push({ title: `${app}: ${change}`, line: mark(repo, `change/${change}`) })
  const targets = []
  for (const { title, line } of wanted) {
    const playlist = playlists.find((it) => has(it, line)) ?? (await youtube.createPlaylist(title, line, visibility))
    targets.push({ playlist, title, items: await youtube.itemsOf(playlist) })
  }
  for (const { name, title, description, file } of clips) {
    const line = mark(repo, name)
    const origin = commit && `Filmed on commit ${commit}${run ? `, run ${run}` : ''}.`
    const isNewer = (item) => has(item, line) && filmed(item).run > run
    if (run && targets.some(({ items }) => items.some(isNewer))) {
      log(`- ${title}: a newer film is there`)
      continue
    }
    if (commit && targets.every(({ items }) => items.some((item) => has(item, line) && filmed(item).commit === commit))) {
      log(`- ${title}: is there already`)
      continue
    }
    const text = [clean(description), origin, line].filter(Boolean).join('\n\n')
    const video = await youtube.upload(file, { title: `${title} | ${app}`, description: text, visibility })
    const old = new Set()
    for (const { playlist, items } of targets) {
      const before = items.filter((item) => has(item, line))
      await youtube.add(playlist, video.id, before[0]?.snippet.position)
      for (const item of before) {
        await youtube.takeOut(item)
        old.add(item.snippet.resourceId.videoId)
      }
    }
    for (const id of old) await youtube.markOutdated(id, video.id)
    log(`- [${title}](${link(video.id)})${old.size ? ' (replaces the video before)' : ''}`)
  }
  for (const { playlist, title } of targets) log(`\nPlaylist [${title}](${playlistLink(playlist)})`)
}

/** For clips of what the application no longer does. */
export async function remove(youtube, { names, repo, log = console.log }) {
  const ours = (await youtube.playlists()).filter((it) => has(it, mark(repo, 'guide')) || it.snippet.description.includes(mark(repo, 'change/')))
  const items = (await Promise.all(ours.map(youtube.itemsOf))).flat()
  for (const name of names) {
    const found = items.filter((item) => has(item, mark(repo, name)))
    if (!found.length) throw new Error(`no video of ${name} in the playlists of ${repo}`)
    for (const item of found) await youtube.takeOut(item)
    for (const id of new Set(found.map((item) => item.snippet.resourceId.videoId))) await youtube.markOutdated(id)
    log(`removed ${name}`)
  }
}

// ---- Access

async function token(parameters) {
  const answer = await fetch('https://oauth2.googleapis.com/token', { method: 'POST', body: new URLSearchParams(parameters) })
  const tokens = await answer.json()
  if (tokens.error === 'invalid_grant') throw new Error('Google no longer accepts the login. Run "youtube.mjs login" again (YOUTUBE.md).')
  if (!answer.ok) throw new Error(`Google refused the login: ${answer.status} ${JSON.stringify(tokens)}`)
  return tokens
}

async function connect() {
  const secret = process.env[SECRET]
  if (!secret) throw new Error(`${SECRET} is not set. Run "youtube.mjs login" for this repo first (YOUTUBE.md).`)
  const { access_token } = await token({ ...JSON.parse(secret), grant_type: 'refresh_token' })
  return new YouTube(access_token)
}

/** Asks in the browser for access to one channel, then saves it as a secret of the repos. Nothing stays on this computer. */
async function login(clientFile, repos) {
  const { client_id, client_secret } = JSON.parse(readFileSync(clientFile, 'utf8')).installed ?? {}
  if (!client_id) throw new Error(`${clientFile} is not a client of the type "Desktop app"`)
  for (const repo of repos) execFileSync('gh', ['repo', 'view', repo, '--json', 'name'], { stdio: ['ignore', 'ignore', 'inherit'] })

  const state = randomBytes(24).toString('base64url')
  const verifier = randomBytes(48).toString('base64url')
  const { promise: finished, resolve, reject } = Promise.withResolvers()
  const server = createServer()
  await new Promise((ready) => server.listen(0, '127.0.0.1', ready))
  const redirect_uri = `http://127.0.0.1:${server.address().port}`
  let tokens

  const pages = {
    async '/'(query) {
      if (query.get('error')) throw new Error(`Google answered: ${query.get('error')}`)
      tokens = await token({ code: query.get('code'), client_id, client_secret, redirect_uri, code_verifier: verifier, grant_type: 'authorization_code' })
      const channel = await new YouTube(tokens.access_token).channel()
      if (!channel) throw new Error('This account has no YouTube channel yet. Create it on youtube.com, then try again.')
      const name = escape(channel.snippet.title)
      return `<h1>Publish films to "${name}"?</h1><p>The secret is saved in ${repos.map(escape).join(', ')}.</p>
        <p><a href="/save?state=${state}">Yes, use this channel</a> &nbsp; <a href="/cancel?state=${state}">No, wrong channel</a></p>`
    },
    async '/save'() {
      const secret = JSON.stringify({ client_id, client_secret, refresh_token: tokens.refresh_token })
      for (const repo of repos) execFileSync('gh', ['secret', 'set', SECRET, '-R', repo], { input: secret, stdio: ['pipe', 'inherit', 'inherit'] })
      setImmediate(resolve)
      return '<h1>Done</h1><p>You can close this page.</p>'
    },
    async '/cancel'() {
      await fetch('https://oauth2.googleapis.com/revoke', { method: 'POST', body: new URLSearchParams({ token: tokens.refresh_token }) })
      setImmediate(reject, new Error('Cancelled. Nothing was saved.'))
      return '<h1>Cancelled</h1><p>Nothing was saved.</p>'
    },
  }
  server.on('request', async (request, response) => {
    const { pathname, searchParams } = new URL(request.url, redirect_uri)
    if (pathname === '/login') return response.writeHead(302, { location: question }).end()
    const isOurs = searchParams.get('state') === state && (pathname === '/' || tokens)
    if (!pages[pathname] || !isOurs) return response.writeHead(404).end()
    response.setHeader('content-type', 'text/html; charset=utf-8')
    try {
      response.end(await pages[pathname](searchParams))
    } catch (error) {
      response.end(`<h1>That did not work</h1><p>${escape(error.message)}</p>`)
      setImmediate(reject, error)
    }
  })

  const question = `https://accounts.google.com/o/oauth2/v2/auth?${encoded({
    client_id,
    redirect_uri,
    response_type: 'code',
    scope: SCOPE,
    state,
    code_challenge: createHash('sha256').update(verifier).digest('base64url'),
    code_challenge_method: 'S256',
    // Both are needed for a login that lasts.
    access_type: 'offline',
    prompt: 'consent select_account',
  })}`
  // Short, so that it can be pasted into a window where the account of the films is signed in.
  const page = `${redirect_uri}/login`
  console.log(`Choose the account of the films in the browser. If no page opens, open ${page}`)
  openBrowser(page)
  try {
    await finished
  } finally {
    server.close()
    server.closeAllConnections()
  }
  console.log(`${SECRET} is saved in ${repos.join(', ')}`)
}

/** With %20 for a space. */
const encoded = (parameters) => String(new URLSearchParams(parameters)).replaceAll('+', '%20')

const escape = (text) => text.replace(/[&<>"]/g, (sign) => `&#${sign.charCodeAt(0)};`)

function openBrowser(url) {
  const [program, ...parameters] =
    process.platform === 'win32' ? ['rundll32', 'url.dll,FileProtocolHandler'] : [process.platform === 'darwin' ? 'open' : 'xdg-open']
  spawn(program, [...parameters, url], { stdio: 'ignore', detached: true }).on('error', () => {}).unref()
}

// ---- Command line

async function main() {
  const { values, positionals } = parseArgs({
    allowPositionals: true,
    options: {
      client: { type: 'string' },
      repo: { type: 'string', multiple: true, default: [] },
      app: { type: 'string' },
      change: { type: 'string' },
      visibility: { type: 'string' },
      commit: { type: 'string' },
      run: { type: 'string' },
    },
  })
  const [command, ...rest] = positionals
  const { client, repo: repos, app, change, visibility, commit, run } = values
  if (command === 'login' && client && repos.length) return login(client, repos)
  if (command === 'publish' && rest.length === 1 && repos.length === 1 && ['private', 'unlisted'].includes(visibility)) {
    const clips = readClips(rest[0])
    return publish(await connect(), { clips, repo: repos[0], app: app || undefined, change, visibility, commit, run: Number(run ?? 0) })
  }
  if (command === 'remove' && rest.length && repos.length === 1) return remove(await connect(), { names: rest, repo: repos[0] })
  throw new Error('usage: the first lines of youtube.mjs')
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main().catch((error) => {
    console.error(error.message)
    process.exitCode = error.exitCode ?? 1
  })
}
