import type { MetadataRoute } from 'next';
import { SITE_URL } from '@/lib/site';

export const dynamic = 'force-static';

/**
 * Everything may be crawled; the sitemap lists the pages. The API isn't blocked here (a block would only show
 * up as "Blocked by robots.txt" in Search Console): the Worker marks its answers noindex instead.
 * Cloudflare may add its own content-signal comments to the top of this file; they don't change these rules.
 */
export default function robots(): MetadataRoute.Robots {
  return {
    rules: { userAgent: '*', allow: '/' },
    sitemap: `${SITE_URL}/sitemap.xml`,
    host: SITE_URL,
  };
}
