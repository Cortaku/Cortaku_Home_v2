// The Worker's front door: one address per page for search engines, each domain served its own site from the
// static assets, and the API marked noindex. The API handlers themselves aren't called here.
import { describe, expect, it } from 'vitest';
import worker from './index';

/** Echoes the asset path asked for; a trailing slash gets the redirect Cloudflare's assets answer with. */
const assets = {
  fetch: async (req: Request) => {
    const { pathname } = new URL(req.url);
    if (pathname.length > 1 && pathname.endsWith('/') && pathname !== '/_studio/') {
      return new Response(null, { status: 307, headers: { Location: pathname.slice(0, -1) } });
    }
    return new Response(`asset ${pathname}`);
  },
};
const env = { ASSETS: assets, RUN_SECRET: '' } as unknown as Parameters<typeof worker.fetch>[1];
const ctx = { waitUntil() {}, passThroughOnException() {} } as unknown as Parameters<typeof worker.fetch>[2];
const get = (url: string, method = 'GET') => worker.fetch(new Request(url, { method }), env, ctx);

describe('worker', () => {
  it.each([
    ['https://cortaku.com/', 'https://www.cortaku.com/'],
    ['http://www.cortaku.com/?skin=retro', 'https://www.cortaku.com/?skin=retro'],
    ['https://cortakustudios.com/', 'https://www.cortakustudios.com/'],
    ['http://www.cortakustudios.com/support', 'https://www.cortakustudios.com/support'],
    // The company pages moved to the studio's domain, in one hop from any cortaku.com address.
    ['http://cortaku.com/privacy', 'https://www.cortakustudios.com/privacy'],
    ['https://www.cortaku.com/terms?x=1', 'https://www.cortakustudios.com/terms?x=1'],
    ['https://www.cortaku.com/support/', 'https://www.cortakustudios.com/support'],
    ['https://www.cortaku.com/privacy.html', 'https://www.cortakustudios.com/privacy'],
    // The studio's folder isn't a second copy of the studio site on cortaku.com.
    ['https://www.cortaku.com/_studio', 'https://www.cortakustudios.com/'],
    ['https://www.cortaku.com/_studio/terms', 'https://www.cortakustudios.com/terms'],
  ])('redirects %s permanently to %s', async (from, to) => {
    const res = await get(from);
    expect(res.status).toBe(301);
    expect(res.headers.get('Location')).toBe(to);
  });

  it('serves cortaku.com the personal site', async () => {
    expect(await (await get('https://www.cortaku.com/')).text()).toBe('asset /');
    expect(await (await get('https://www.cortaku.com/game-assets/a.webp')).text()).toBe('asset /game-assets/a.webp');
  });

  it.each([
    ['/', '/_studio/'],
    ['/privacy', '/_studio/privacy'],
    ['/robots.txt', '/_studio/robots.txt'],
    ['/_next/static/chunks/app.js', '/_studio/_next/static/chunks/app.js'],
  ])('serves cortakustudios.com%s from the studio folder', async (path, asset) => {
    const res = await get(`https://www.cortakustudios.com${path}`);
    expect(res.status).toBe(200);
    expect(await res.text()).toBe(`asset ${asset}`);
  });

  it('keeps the studio folder out of redirects the assets answer with', async () => {
    const res = await get('https://www.cortakustudios.com/support/');
    expect(res.status).toBe(307);
    expect(res.headers.get('Location')).toBe('/support');
  });

  it('leaves local and preview hosts alone', async () => {
    const res = await get('http://localhost:8787/privacy');
    expect(res.status).toBe(200);
    expect(await res.text()).toBe('asset /privacy');
  });

  it.each(['https://www.cortaku.com', 'https://www.cortakustudios.com'])('answers the API on %s, marked noindex', async (origin) => {
    const res = await get(`${origin}/api/run`);
    expect(res.status).toBe(405);
    expect(res.headers.get('X-Robots-Tag')).toBe('noindex');
    expect((await get(`${origin}/api/nothing`)).status).toBe(404);
  });

  describe('while cortaku.com still shows the company site', () => {
    const studioEnv = { ...env, CORTAKU_COM: 'studio' } as typeof env;
    const getHere = (url: string) => worker.fetch(new Request(url), studioEnv, ctx);

    it.each([
      ['/', '/_studio/'],
      ['/privacy', '/_studio/privacy'],
      ['/sitemap.xml', '/_studio/sitemap.xml'],
    ])('serves www.cortaku.com%s from the studio folder', async (path, asset) => {
      const res = await getHere(`https://www.cortaku.com${path}`);
      expect(res.status).toBe(200);
      expect(await res.text()).toBe(`asset ${asset}`);
    });

    it('still sends the bare domain and http to https://www.cortaku.com', async () => {
      const res = await getHere('http://cortaku.com/terms');
      expect(res.status).toBe(301);
      expect(res.headers.get('Location')).toBe('https://www.cortaku.com/terms');
    });

    it('serves cortakustudios.com as usual', async () => {
      expect(await (await getHere('https://www.cortakustudios.com/support')).text()).toBe('asset /_studio/support');
    });
  });
});
