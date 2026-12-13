/**
 * Which site this build is. The same code builds two sites (tools/build-sites.mjs): the personal homepage with
 * the arcade and the self-hosted apps (components/PersonalHome.tsx) for cortaku.com, and the Cortaku Studios
 * company site (components/studio) for cortakustudios.com, chosen by NEXT_PUBLIC_SITE=studio at build time.
 */
export const STUDIO_SITE = process.env.NEXT_PUBLIC_SITE === 'studio';
export const PERSONAL_URL = 'https://www.cortaku.com';
export const STUDIO_URL = 'https://www.cortakustudios.com';
/** This build's own address: every canonical link, the sitemap and the share text use it. */
export const SITE_URL = STUDIO_SITE ? STUDIO_URL : PERSONAL_URL;

/** Both values are public by design; row-level security decides what the key can do. */
export const SUPABASE_URL = 'https://giqylsntwontlxqrppto.supabase.co';
export const SUPABASE_KEY = 'sb_publishable_gbvl5dHFQFgboRczPUcSPg_U25_ZHgc';

/** Cloudflare Web Analytics beacon token: public, cookieless. Only loaded on cortaku.com itself. */
export const ANALYTICS_TOKEN = 'ec6b45de5df54c299101ffe9eb980b9d';

export const TAGLINE = 'Sakura, sprites, and sights';

export type AppLink = {
  id: string;
  title: string;
  blurb: string;
  url: string;
  hue: 'pink' | 'green' | 'blue' | 'purple' | 'yellow';
};

export const APPS: AppLink[] = [
  { id: 'fitness', title: 'Fitness', blurb: 'Workout tracker', url: 'https://sparky.cortaku.com', hue: 'pink' },
  { id: 'mealie', title: 'Mealie', blurb: 'Recipes & meal plans', url: 'https://mealie.cortaku.com', hue: 'green' },
  { id: 'plex', title: 'Plex', blurb: 'Movies & TV', url: 'https://plex.cortaku.com/web/index.html', hue: 'blue' },
  { id: 'audiobooks', title: 'Audiobooks', blurb: 'Stories on tap', url: 'https://books.cortaku.com', hue: 'purple' },
  { id: 'photos', title: 'Photos', blurb: 'The camera roll', url: 'https://photos.cortaku.com', hue: 'yellow' },
  { id: 'music', title: 'Music', blurb: 'Tunes, self-hosted', url: 'https://music.cortaku.com', hue: 'pink' },
];

export const EMAIL = 'cort@cortaku.com';
export const EMAIL_LINK = `mailto:${EMAIL}?subject=${encodeURIComponent('Hello from cortaku.com')}`;

/** The company as it is registered: the name and address must match its D-U-N-S record. */
export const COMPANY = {
  name: 'Cortaku Studios',
  legalName: 'Cortaku Studios LLC',
  street: '915 Middle River Drive, Suite 517',
  city: 'Fort Lauderdale',
  region: 'FL',
  postalCode: '33304',
  country: 'United States',
  email: EMAIL,
  phone: '(707) 992-5532',
  phoneLink: 'tel:+17079925532',
};
/** The studio's own social accounts, shown on the company site (the personal ones are in SOCIALS). */
export const STUDIO_INSTAGRAM = { handle: '@cortaku.studios', url: 'https://www.instagram.com/cortaku.studios/' };
/**
 * Where the studio says it is. The address in COMPANY is the business address (a virtual office) for mail and
 * records, so the site describes the studio by the region it actually works from.
 */
export const STUDIO_REGION = 'Southwest Florida';
export const COMPANY_ADDRESS = `${COMPANY.street}, ${COMPANY.city}, ${COMPANY.region} ${COMPANY.postalCode}`;
export const COMPANY_MAP_LINK = `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(COMPANY_ADDRESS)}`;
export const STUDIO_TAGLINE = 'Independent games for PC and mobile';
/** When the privacy policy and terms last changed. */
export const POLICIES_UPDATED = 'December 7, 2026';

export type SocialLink = { id: string; title: string; handle: string; url: string };

export const SOCIALS: SocialLink[] = [
  { id: 'youtube', title: 'YouTube', handle: '@cortaku', url: 'https://www.youtube.com/@cortaku' },
  { id: 'letterboxd', title: 'Letterboxd', handle: 'ScreenPeeper', url: 'https://letterboxd.com/ScreenPeeper/' },
  { id: 'instagram', title: 'Instagram', handle: '@cort.a_', url: 'https://www.instagram.com/cort.a_/' },
  { id: 'email', title: 'Email', handle: EMAIL, url: EMAIL_LINK },
];

/**
 * Scene sets in public/game-assets/Backgrounds, in the order a run passes through them: Japan first
 * (tools/scenes/tokyo.lua), then the places lived in and travelled to (tools/scenes/journey.lua).
 * For each: its name, where its sun (and moon) sits across the 576 px tile (the homepage puts it at the same
 * fraction of the screen, once), and the layers with a landmark image (`N-landmark.webp`: Fuji, the towers, a
 * bridge, a lighthouse), which pass the screen one at a time instead of tiling. Each landmark layer gives the
 * tile x of the thing to look at, so a screen narrower than a tile can open with it in view, or a list when the
 * layer has more than one (the first is the one brought into view). Sun and landmarks must match the scripts.
 */
const SCENES: { name: string; sunX: number; landmarks: Record<number, number | number[]> }[] = [
  { name: 'Mount Fuji', sunX: 452, landmarks: { 2: 210, 3: 438, 4: 120 } },
  { name: 'Tokyo', sunX: 280, landmarks: { 2: 408 } },
  // Two on the far layer: the Umeda Sky Building, and Abeno Harukas.
  { name: 'Osaka', sunX: 132, landmarks: { 2: [70, 497], 3: 312, 5: 432 } },
  { name: 'Kyoto', sunX: 404, landmarks: { 4: 320 } },
  { name: 'Maryland', sunX: 150, landmarks: { 4: 392 } },
  { name: 'Southwest Florida', sunX: 440, landmarks: { 4: 263, 5: 500 } },
  { name: 'Los Angeles', sunX: 500, landmarks: { 3: 149 } },
  // The bridge, Ghirardelli Square, and the Painted Ladies with the cable car.
  { name: 'San Francisco', sunX: 300, landmarks: { 3: 288, 4: 168, 5: 380 } },
  { name: 'Joshua Tree', sunX: 132, landmarks: { 4: 300 } },
  // Two balloons on the far layer (farmhouses by night), and the winery.
  { name: 'Napa Valley', sunX: 452, landmarks: { 2: [176, 238], 4: 336 } },
  { name: 'Yosemite', sunX: 262, landmarks: { 2: 330, 3: 125 } },
  // On the near layer: the Brooklyn Bridge, then the Statue of Liberty.
  { name: 'New York City', sunX: 92, landmarks: { 2: 214, 3: 300, 4: [200, 488] } },
  { name: 'Great Smoky Mountains', sunX: 424, landmarks: { 4: 317 } },
  { name: 'Seattle', sunX: 470, landmarks: { 2: 176, 3: 410 } },
  { name: 'Washington DC', sunX: 290, landmarks: { 3: 404 } },
  // The mule on the rim at the left lip of the opening, and the river.
  { name: 'Grand Canyon', sunX: 438, landmarks: { 2: [144, 288] } },
  { name: 'Chicago', sunX: 300, landmarks: { 2: 176, 4: 180 } },
  { name: 'Portland, Maine', sunX: 118, landmarks: { 4: 320 } },
  { name: 'Paris', sunX: 446, landmarks: { 2: 236 } },
  { name: 'London', sunX: 300, landmarks: { 2: 132, 3: 330 } },
];
const byScene = <T,>(pick: (scene: (typeof SCENES)[number]) => T): Record<number, T> =>
  Object.fromEntries(SCENES.map((scene, i) => [i + 1, pick(scene)]));

export const SCENE_COUNT = SCENES.length;
export const SCENE_NAMES = byScene((s) => s.name);
export const SUN_X = byScene((s) => s.sunX / 576);
export const LANDMARK_LAYERS = byScene((s) => Object.keys(s.landmarks).map(Number));
/** Per landmark layer, the tile x of everything worth seeing on it; the first is the one to bring into view. */
export const LANDMARK_SPOTS = byScene((s) =>
  Object.fromEntries(Object.entries(s.landmarks).map(([layer, at]) => [layer, typeof at === 'number' ? [at] : at])) as Record<number, number[]>,
);
/** Per landmark layer, the tile x of the thing to bring into view. */
export const LANDMARK_FOCUS = byScene((s) =>
  Object.fromEntries(Object.entries(s.landmarks).map(([layer, at]) => [layer, typeof at === 'number' ? at : at[0]])) as Record<number, number>,
);
/** The scene the homepage and the game open with. */
export const DEFAULT_SCENE = 1;
