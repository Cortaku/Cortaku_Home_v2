// The Cloudflare Worker in front of both static sites: the personal homepage on https://www.cortaku.com and the
// Cortaku Studios company site on https://www.cortakustudios.com (tools/build-sites.mjs builds both into ./out).
// It redirects every other address of each domain to its www address, serves each domain its own pages, answers
// /api/status, verifies and posts leaderboard scores (on both domains), and keeps the leaderboard's Supabase
// project awake.
import { APPS, SUPABASE_KEY, SUPABASE_URL } from '../src/lib/site';
import { dailySeed, replayRun } from '../src/game/replay';

type Env = {
  ASSETS: { fetch(request: Request): Promise<Response> };
  /** Signs run tickets and authorises score posts with the database. Set with `wrangler secret put RUN_SECRET`. */
  RUN_SECRET?: string;
  /**
   * What cortaku.com shows, set in wrangler.jsonc: "personal" (the default) for the personal homepage, or
   * "studio" to keep showing the company site there (from the studio's folder) while it moves to its own domain.
   */
  CORTAKU_COM?: string;
};
type Context = { waitUntil(promise: Promise<unknown>): void };

const STATUS_TTL_SECONDS = 60;
const TIMEOUT_MS = 4_000;
/** How long a run ticket stays good. */
const TICKET_MS = 12 * 60 * 60 * 1000;
/** Slack for the "no faster than it took to play" check. */
const CLOCK_SLACK_MS = 3_000;
const MAX_BODY_BYTES = 512 * 1024;
/** A daily run with at least this many inputs (about five jumps) is keyed on the run itself; see postScore. */
const DAILY_KEY_MIN_INPUTS = 10;

const json = (body: unknown, status = 200) =>
  Response.json(body, { status, headers: { 'Cache-Control': 'no-store' } });

// ---------- App status ----------

async function isUp(url: string): Promise<boolean> {
  try {
    const res = await fetch(url, { method: 'HEAD', redirect: 'manual', signal: AbortSignal.timeout(TIMEOUT_MS) });
    // A redirect or a 401 still means the app is up.
    return res.status < 500;
  } catch {
    return false;
  }
}

/** Up/down state of every app, cached at the edge so visitors don't each trigger six checks. */
async function status(request: Request, ctx: Context): Promise<Response> {
  const cache = (caches as unknown as { default: Cache }).default;
  const key = new Request(new URL('/api/status', request.url));
  const hit = await cache.match(key);
  if (hit) return hit;

  const results = await Promise.all(APPS.map(async (app) => [app.id, await isUp(app.url)] as const));
  const response = Response.json(Object.fromEntries(results), {
    headers: { 'Cache-Control': `public, max-age=${STATUS_TTL_SECONDS}` },
  });
  ctx.waitUntil(cache.put(key, response.clone()));
  return response;
}

// ---------- Run tickets ----------
// A ticket is `id.seed.issuedAt.signature`. The id makes each endless run postable once, the seed is the endless
// course, and issuedAt lets the Worker refuse a score that arrives faster than the run could be played.

const encoder = new TextEncoder();

function hmacKey(secret: string, use: 'sign' | 'verify') {
  return crypto.subtle.importKey('raw', encoder.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, [use]);
}

const toBase64Url = (bytes: ArrayBuffer) =>
  btoa(String.fromCharCode(...new Uint8Array(bytes))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');

function fromBase64Url(text: string): Uint8Array<ArrayBuffer> | null {
  try {
    const binary = atob(text.replace(/-/g, '+').replace(/_/g, '/'));
    return Uint8Array.from(binary, (c) => c.charCodeAt(0));
  } catch {
    return null;
  }
}

async function issueRun(secret: string): Promise<Response> {
  const id = crypto.randomUUID();
  const seed = crypto.getRandomValues(new Uint32Array(1))[0];
  const body = `${id}.${seed}.${Date.now()}`;
  const signature = await crypto.subtle.sign('HMAC', await hmacKey(secret, 'sign'), encoder.encode(body));
  return json({ token: `${body}.${toBase64Url(signature)}`, seed });
}

type Ticket = { id: string; seed: number; issued: number };

async function readTicket(secret: string, token: string): Promise<Ticket | null> {
  const parts = token.split('.');
  if (parts.length !== 4) return null;
  const [id, seed, issued, signature] = parts;
  const bytes = fromBase64Url(signature);
  if (!bytes) return null;
  const valid = await crypto.subtle.verify('HMAC', await hmacKey(secret, 'verify'), bytes, encoder.encode(`${id}.${seed}.${issued}`));
  return valid ? { id, seed: Number(seed), issued: Number(issued) } : null;
}

// ---------- Scores ----------

type Submission = { token: string; name: string; score: number; date: string | null; inputs: number[] };

function parseSubmission(body: unknown): Submission | null {
  const b = body as Partial<Submission> | null;
  if (!b || typeof b.token !== 'string' || typeof b.name !== 'string' || !Number.isInteger(b.score) || !Array.isArray(b.inputs)) return null;
  const name = b.name.trim();
  if (name.length < 1 || name.length > 15) return null;
  const date = b.date ?? null;
  if (date !== null && (typeof date !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(date))) return null;
  return { token: b.token, name, score: b.score!, date, inputs: b.inputs };
}

const TOO_LARGE = Symbol('too large');

/**
 * The body as JSON (null if it isn't), counting bytes as they arrive: a chunked request has no
 * Content-Length, so the header alone can't hold it to MAX_BODY_BYTES.
 */
async function readJson(request: Request): Promise<unknown> {
  if (Number(request.headers.get('Content-Length') ?? 0) > MAX_BODY_BYTES) return TOO_LARGE;
  const reader = request.body?.getReader();
  if (!reader) return null;
  const decoder = new TextDecoder();
  let size = 0;
  let text = '';
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.byteLength;
    if (size > MAX_BODY_BYTES) {
      await reader.cancel();
      return TOO_LARGE;
    }
    text += decoder.decode(value, { stream: true });
  }
  text += decoder.decode();
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}

/** SHA-256 of a list of inputs, base64url. */
async function digest(inputs: readonly number[]): Promise<string> {
  return toBase64Url(await crypto.subtle.digest('SHA-256', encoder.encode(inputs.join(','))));
}

/** Replays the run; posts the replayed score only if it matches and the run took as long as it claims. */
async function postScore(request: Request, secret: string): Promise<Response> {
  const body = await readJson(request);
  if (body === TOO_LARGE) return json({ error: 'invalid' }, 413);
  const submission = parseSubmission(body);
  if (!submission) return json({ error: 'invalid' }, 400);

  const ticket = await readTicket(secret, submission.token);
  if (!ticket) return json({ error: 'invalid' }, 400);
  const age = Date.now() - ticket.issued;
  if (age > TICKET_MS) return json({ error: 'expired' }, 400);

  const run = replayRun(submission.date ? dailySeed(submission.date) : ticket.seed, submission.inputs);
  if (!run || Math.abs(run.score - submission.score) > 1) return json({ error: 'invalid' }, 400);
  if (age < run.seconds * 1000 - CLOCK_SLACK_MS) return json({ error: 'invalid' }, 400);

  // Each row's run_id is unique. An endless run is its ticket. A daily course is the same for everyone and
  // doesn't depend on the ticket, so there the run itself is the key: the same run can't go up twice under
  // fresh tickets. Very short runs (no jumps, say) stay on the ticket: two players can easily play the same
  // one, and it isn't worth copying.
  const byRun = submission.date !== null && run.played.length >= DAILY_KEY_MIN_INPUTS;
  const runId = byRun ? `daily:${submission.date}:${await digest(run.played)}` : ticket.id;

  const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/cortaku_post_score`, {
    method: 'POST',
    headers: { apikey: SUPABASE_KEY, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      p_key: secret,
      p_name: submission.name,
      p_score: run.score,
      p_date: submission.date,
      p_run_id: runId,
      p_ip: request.headers.get('CF-Connecting-IP'),
    }),
  });
  if (res.ok) return json({ ok: true, score: run.score });

  const error = (await res.json().catch(() => null)) as { code?: string; message?: string } | null;
  if (error?.message?.startsWith('Rate limit')) return json({ error: 'rate-limited' }, 429);
  if (error?.code === '23505') return json({ error: 'duplicate' }, 409);
  if (error?.message?.startsWith('Daily run is closed')) return json({ error: 'expired' }, 400);
  return json({ error: 'failed' }, 502);
}

// ---------- Entry points ----------

/** The two sites, by domain. Each is served at its www address, from its own folder of the static assets. */
const PERSONAL = { domain: 'cortaku.com', host: 'www.cortaku.com', folder: '' };
const STUDIO = { domain: 'cortakustudios.com', host: 'www.cortakustudios.com', folder: '/_studio' };
type Site = typeof PERSONAL;

/** The company pages, which moved from cortaku.com to the studio's domain. */
const STUDIO_PAGES = new Set(['/privacy', '/terms', '/support']);

const siteFor = (hostname: string): Site | null =>
  [PERSONAL, STUDIO].find((site) => hostname === site.domain || hostname.endsWith(`.${site.domain}`)) ?? null;

/** /privacy, /privacy/ and /privacy.html are one page. */
const pageOf = (pathname: string) => pathname.replace(/(\.html|\/)$/, '') || '/';

/**
 * Where a request belongs if it isn't where it is: another address of either domain, plain http, a company page
 * asked for on cortaku.com, or the studio's folder asked for by name. Null when it is already in the right place.
 */
function redirectFor(url: URL, site: Site, personalLive: boolean): string | null {
  let { host } = site;
  let path = url.pathname;
  if (site === PERSONAL && personalLive && STUDIO_PAGES.has(pageOf(path))) {
    host = STUDIO.host;
    path = pageOf(path);
  } else if (site === PERSONAL && (path === STUDIO.folder || path.startsWith(`${STUDIO.folder}/`))) {
    host = STUDIO.host;
    path = path.slice(STUDIO.folder.length) || '/';
  }
  if (host === url.hostname && path === url.pathname && url.protocol === 'https:') return null;
  return `https://${host}${path}${url.search}`;
}

/**
 * The studio's pages from its folder of the assets. A redirect the assets answer with (/support/ to /support,
 * say) names a path in that folder; the visitor gets it without the folder.
 */
async function studioAsset(request: Request, env: Env, url: URL): Promise<Response> {
  const inFolder = new URL(url);
  inFolder.pathname = `${STUDIO.folder}${url.pathname}`;
  const response = await env.ASSETS.fetch(new Request(inFolder, request));
  const location = response.headers.get('Location');
  if (!location) return response;
  const target = new URL(location, inFolder);
  if (!target.pathname.startsWith(`${STUDIO.folder}/`)) return response;
  const out = new Response(response.body, response);
  out.headers.set('Location', `${target.pathname.slice(STUDIO.folder.length)}${target.search}`);
  return out;
}

async function api(request: Request, env: Env, ctx: Context, pathname: string): Promise<Response> {
  if (pathname === '/api/status') return status(request, ctx);
  if (pathname === '/api/run' || pathname === '/api/score') {
    if (request.method !== 'POST') return json({ error: 'method' }, 405);
    if (!env.RUN_SECRET) return json({ error: 'unavailable' }, 503);
    return pathname === '/api/run' ? issueRun(env.RUN_SECRET) : postScore(request, env.RUN_SECRET);
  }
  return json({ error: 'not found' }, 404);
}

/** The API answers data to the site's own pages; search engines shouldn't list it as pages of its own. */
function noindex(response: Response): Response {
  const out = new Response(response.body, response);
  out.headers.set('X-Robots-Tag', 'noindex');
  return out;
}

const worker = {
  async fetch(request: Request, env: Env, ctx: Context): Promise<Response> {
    const url = new URL(request.url);
    const site = siteFor(url.hostname);
    // One address per page for search engines: the bare domains and plain http move permanently to the www
    // address over https, keeping the path and query. Local and preview hosts are left alone (personal site).
    // Until the personal homepage goes back up on cortaku.com, that domain shows the company site as well.
    const personalLive = env.CORTAKU_COM !== 'studio';
    const destination = site && redirectFor(url, site, personalLive);
    if (destination) return Response.redirect(destination, 301);
    const { pathname } = url;
    if (pathname.startsWith('/api/')) return noindex(await api(request, env, ctx, pathname));
    const studio = site === STUDIO || (site === PERSONAL && !personalLive);
    return studio ? studioAsset(request, env, url) : env.ASSETS.fetch(request);
  },

  // Supabase pauses idle free projects; a read twice a day (see wrangler.jsonc) keeps it active.
  async scheduled(): Promise<void> {
    await fetch(`${SUPABASE_URL}/rest/v1/cortaku_high_scores?select=id&limit=1`, { headers: { apikey: SUPABASE_KEY } });
  },
};

export default worker;
