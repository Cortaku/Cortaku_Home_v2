import type { MetadataRoute } from 'next';
import { SITE_URL, STUDIO_SITE } from '@/lib/site';

export const dynamic = 'force-static';

/**
 * Every page meant for search results, at its canonical address (https, www, no trailing slash). The personal
 * site is its homepage; the company pages belong to the studio site (cortaku.com redirects them there).
 */
export default function sitemap(): MetadataRoute.Sitemap {
  const home: MetadataRoute.Sitemap = [{ url: `${SITE_URL}/`, changeFrequency: 'monthly', priority: 1 }];
  if (!STUDIO_SITE) return home;
  return [
    ...home,
    { url: `${SITE_URL}/support`, changeFrequency: 'yearly', priority: 0.5 },
    { url: `${SITE_URL}/privacy`, changeFrequency: 'yearly', priority: 0.3 },
    { url: `${SITE_URL}/terms`, changeFrequency: 'yearly', priority: 0.3 },
  ];
}
