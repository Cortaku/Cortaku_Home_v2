// The Worker's front door: one address for search engines, pages handed to the static assets, and the API marked
// noindex. The API handlers themselves aren't called here.
import { describe, expect, it } from 'vitest';
import worker from './index';

const assets = { fetch: async (req: Request) => new Response(`asset ${new URL(req.url).pathname}`) };
const env = { ASSETS: assets, RUN_SECRET: '' } as unknown as Parameters<typeof worker.fetch>[1];
const ctx = { waitUntil() {}, passThroughOnException() {} } as unknown as Parameters<typeof worker.fetch>[2];
const get = (url: string, method = 'GET') => worker.fetch(new Request(url, { method }), env, ctx);

describe('worker', () => {
  it.each([
    ['https://cortaku.com/', 'https://www.cortaku.com/'],
    ['http://cortaku.com/privacy', 'https://www.cortaku.com/privacy'],
    ['http://www.cortaku.com/terms?x=1', 'https://www.cortaku.com/terms?x=1'],
  ])('redirects %s permanently to %s', async (from, to) => {
    const res = await get(from);
    expect(res.status).toBe(301);
    expect(res.headers.get('Location')).toBe(to);
  });

  it('serves pages on the canonical address from the static assets', async () => {
    const res = await get('https://www.cortaku.com/support');
    expect(res.status).toBe(200);
    expect(await res.text()).toBe('asset /support');
  });

  it('leaves local and preview hosts alone', async () => {
    expect((await get('http://localhost:8787/')).status).toBe(200);
  });

  it('marks API answers noindex', async () => {
    const res = await get('https://www.cortaku.com/api/run');
    expect(res.status).toBe(405);
    expect(res.headers.get('X-Robots-Tag')).toBe('noindex');
    expect((await get('https://www.cortaku.com/api/nothing')).status).toBe(404);
  });
});
