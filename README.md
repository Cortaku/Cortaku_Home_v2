# Cortaku Homepage

Technical specification for [www.cortaku.com](https://www.cortaku.com): a personal homepage built around a browser jump game with a global leaderboard, plus a launcher for a self-hosted homelab.

## 1. Overview

The site is a single page with four parts:

| Part | What it is |
| --- | --- |
| Hero | The game's attract mode: a parallax pixel scene, drifting petals and the robot mascot. Play (or Space) morphs the scene into the game. |
| Arcade | Leaderboard (all-time and today's daily run), controls, and the robot skin picker. |
| Home base | Links to six self-hosted apps, each with a live up/down indicator. |
| Elsewhere | YouTube, Letterboxd, Instagram and email. |

A header carries section links and a paper lantern on a pull cord that switches day and night.

**Two sites, one codebase.** The same code builds two sites, and one Worker serves both. **cortaku.com** is this personal homepage (`src/components/PersonalHome.tsx`). **cortakustudios.com** is the company site for Cortaku Studios LLC (`src/components/studio`). The studio site steps the scenes through all twenty places behind the studio's name, then has sections on the studio, its games (Space Waste for Steam and BrickTrip for iOS and Android, both in development, and JumpBot, playable just for fun) and contact details with the business address. It also has `/privacy`, `/terms` and `/support`, which app store listings link to. `STUDIO_SITE` in `src/lib/site.ts` says which site a build is; it is set by `NEXT_PUBLIC_SITE=studio` at build time. The title, description, share image, canonical addresses and sitemap follow it. On the studio site only the Play JumpBot button opens the game; Space doesn't. `tools/build-sites.mjs` builds the personal site into `out/` and the studio site into `out/_studio/`. The Worker serves cortakustudios.com from that folder. It redirects the company pages and `/_studio/*` on cortaku.com to the studio's domain, and the bare domains and plain http to the www addresses. **For now cortaku.com still shows the company site:** `CORTAKU_COM` is `"studio"` in `wrangler.jsonc`, so the Worker serves cortaku.com from the studio folder as well and doesn't redirect the company pages. Set it to `"personal"` and deploy to bring the personal homepage back there. The game card art and the Instagram images are made by the scripts in `tools/brand`: `robot-head.mjs` for the logo, `space-waste.mjs` for the Space Waste card and `instagram-launch.mjs` for the launch carousel. Company name and address live in `COMPANY` in `site.ts` and must match the company's D-U-N-S record.

## 2. Stack

| Layer | Choice |
| --- | --- |
| Framework | Next.js 16, App Router, static export |
| UI | React 19 with the React Compiler enabled |
| Language | TypeScript 6 |
| Styling | Tailwind CSS v4 for utilities; component styles in plain CSS (`src/app/globals.css`) |
| Fonts | Bricolage Grotesque (text) and Pixelify Sans (arcade), via `next/font` |
| Icons | lucide-react |
| Theming | next-themes, class-based; until a visitor picks, it follows their clock (night from 7 pm to 7 am) |
| Game | Canvas 2D and Web Audio; no game library |
| Leaderboard | Supabase (Postgres with row-level security), called from the browser over REST |
| Tests | Vitest |
| Hosting | Cloudflare Workers: static assets plus a small Worker |

There is no `.env` file and no server-side secret. The only runtime dependencies are `next`, `react`, `react-dom`, `next-themes`, `lucide-react` and Tailwind.

## 3. Architecture

### 3.1 Rendering

`next build` exports the whole site as static files (`output: 'export'`). `src/app/page.tsx` is prerendered to HTML and the interactive parts are client components mounted into it. There is no Next.js server in production; the dynamic endpoints (`/api/status`, `/api/run` and `/api/score`) are served by the Cloudflare Worker in `worker/index.ts`.

### 3.2 Layout of the source

```
src/
  app/
    layout.tsx            fonts, metadata, viewport
    page.tsx              the page
    providers.tsx         theme + arcade providers
    globals.css           design tokens and all component styles
    icon.svg              favicon (the robot)
    opengraph-image.tsx   share card, generated at build time
    not-found.tsx         the 404 page
  components/
    ArcadeProvider.tsx    game open/close, scene, scores, easter eggs
    Hero.tsx              parallax scene, title, Play button
    Petals.tsx            seasonal particle canvas (sakura, fireflies, maple, snow)
    Mascot.tsx            the robot on the homepage
    JumpGame.tsx          game shell: menus, HUD, input, score entry
    ScoreBoard.tsx        two-tab leaderboard (used on the page and in the game)
    Leaderboard.tsx       homepage wrapper for ScoreBoard
    SkinPicker.tsx        skin selection (used on the page and in the game)
    AppLauncher.tsx       app tiles with status dots
    EmailCard.tsx         email link that also copies the address
    ThemeToggle.tsx       the lantern theme switch
    MoonRabbit.tsx        the rabbit let out on the fifth pull
    FallenLantern.tsx     the lantern after its cord snaps
    Logo.tsx
  game/
    sim.ts                rules (see 4.1)
    sim.test.ts           tests for the rules
    replay.ts             run recording format and the replay the Worker verifies with
    share.ts              the shareable run result
    engine.ts             fixed-step loop and renderer (see 4.2)
    assets.ts             image loading, scenes, obstacle sprites
    skins.ts              skin definitions and recolouring
    audio.ts              sound
    profile.ts            per-browser player data
  lib/
    site.ts               all site content and configuration
    scores.ts             leaderboard client
    motion.ts             reduced-motion check
    theme.ts              theme-by-clock script
worker/index.ts           Cloudflare Worker: app status, run tickets, verified score posts, keep-alive
wrangler.jsonc            Cloudflare deployment config
supabase/migrations/      leaderboard schema and access rules
tools/scenes/             Aseprite scripts that draw the scenes (kit, tokyo, journey)
tools/sprites/lantern.lua Aseprite script that draws the lantern, tassel and rabbit
public/game-assets/       scene layers, robot sprite sheet, sounds
public/sprites/           lantern, tassel and rabbit sprites
```

### 3.3 Configuration

Everything that names a URL, a link or a count lives in `src/lib/site.ts`: the site URL, Supabase URL and key, the app list, social links, email address, `SCENE_COUNT` and `DEFAULT_SCENE`.

## 4. The game

A one-button endless runner. The robot runs; the player jumps obstacles; speed rises over time.

### 4.1 Rules (`src/game/sim.ts`)

The rules are a single class, `Sim`, with no browser APIs. Given the same seed and the same inputs on the same ticks it always produces the same run. That property makes the daily run fair and lets the rules be unit-tested.

| Parameter | Value |
| --- | --- |
| Playfield | 800 × 450 game px; ground at y = 350 |
| Tick | 1/120 s, fixed |
| Gravity / jump velocity | 3600 px/s² / 900 px/s (apex about 112 px, 0.5 s in the air) |
| Variable jump | Releasing early cuts upward speed to 45 %, after a minimum 0.08 s rise |
| Input buffer | A press up to 0.11 s before landing still jumps |
| Speed | 300 px/s, +21 px/s per second to 720, then +6 px/s per second to a cap of 1080 |
| Score | 10 points per second × (speed / 300)^1.5 |
| Zones | Zone *n* begins at 150 · n · (n + 1) points: 300, 900, 1800, 3000, … |

**Obstacles.** Three sizes (26 × 24, 36 × 33, 48 × 44) arranged in nine group patterns, from a single small one to a row of three. Patterns unlock with difficulty, and a pattern is only eligible if a short hop can clear it at the current speed. Groups are spaced by distance, 0.62 s apart at minimum. Obstacles come from a fixed pool of 24, so play allocates nothing.

**Hitboxes.** The robot is two boxes (head, then narrower legs). Each obstacle is three stacked bands that follow its pile shape. Append `?hitbox` to the URL to draw them.

**Seeds.** An endless run uses a random seed. The daily run uses a hash of the UTC date, so every player gets the same course until midnight UTC.

### 4.2 Engine (`src/game/engine.ts`)

- Advances `Sim` in fixed 1/120 s steps from an accumulator and interpolates positions when drawing, so the game behaves identically at any refresh rate.
- Renders to a Canvas 2D context at the device's pixel ratio (capped at 2× and 1920 px wide), with coordinates snapped to whole screen pixels.
- Draws five parallax layers per scene at 0, 0.05, 0.15, 0.3 and 0.5 of ground speed.
- Handles presentation only: squash and stretch, dust, the death tumble, screen shake, and a 0.9 s crossfade between scenes.
- Pauses automatically when the tab is hidden or loses focus.

### 4.3 Scenes

Twenty scene sets, each with a day and a night version, shared by the game and the homepage hero. The first four are Japan; the rest are places lived in and travelled to, in order:

1. Mount Fuji, with a pagoda, torii gate and cherry trees
2. A neon city, with Tokyo Tower and the Skytree
3. Osaka: the castle on its stone walls, Tsutenkaku, the Umeda Sky Building and Abeno Harukas, and a Dotonbori block of signs, the giant crab and a pufferfish lantern along the lantern-lit canal
4. A Kyoto bamboo forest
5. Maryland: the Chesapeake Bay, a screw-pile lighthouse and a skipjack
6. Southwest Florida: thunderheads over the Gulf, a fishing pier and palms, with the flamingos and a banyan of Bonita Springs' Everglades Wonder Gardens
7. Los Angeles: the Hollywood sign, downtown and palm-lined boulevards
8. San Francisco: the Golden Gate Bridge, fog over the Marin Headlands, and a street of row houses, corner shops and trees with the Painted Ladies and a cable car
9. Joshua Tree: Joshua trees, granite boulder piles and Skull Rock, with the Milky Way at night
10. Napa Valley: vineyards on the valley floor and up golden hills, a Mission-style winery among cypresses, and hot-air balloons over the Mayacamas by day (lit farmhouses on the slopes by night)
11. Yosemite: Half Dome, El Capitan and Bridalveil Fall over the pines
12. New York City: the Empire State and Chrysler buildings, One World Trade Center, and the Brooklyn Bridge and the Statue of Liberty in the harbour
13. The Great Smoky Mountains: misty ridges, a cabin, autumn woods and fireflies at night
14. Seattle: Mount Rainier and the Space Needle
15. Washington DC: the Monument, the Capitol and cherry trees
16. The Grand Canyon: the canyon wall, the Colorado running off down the canyon between its spurs, and a mule up on the top rim looking down into it
17. Chicago: the Willis and Hancock towers and the L
18. Portland, Maine: Portland Head Light
19. Paris: the Eiffel Tower, Haussmann rooftops and the quays
20. London: the Eye, the Palace of Westminster and a bus on the bridge

The homepage opens on scene 1, and its left and right arrows step back and forth through the sets in order, wrapping at either end. A run visits them in an order shuffled by its seed (`sceneOrder` in `src/game/scenes.ts`), one per zone, flipping between day and night: an endless run sets off from the scene the game opened with, and the daily run from scene 1, so each day's trip is the same for everyone and different from the day before. The names, sun positions and landmark layers are listed in `SCENES` in `src/lib/site.ts`. Decoded layers are kept for the last few scenes only (`MAX_IMAGES` in `src/game/assets.ts`).

**Homepage drawing.** The hero's moving scene is one canvas, drawn by `src/game/backdrop.ts`: the layers drift and lean with the pointer, and day and night cross-fade inside it. It used to be stacked CSS layers, but phones couldn't keep that many screen-sized layers drawn, and blocks of the scene went missing on theme switches and scrolling. The 404 page's still scene is plain CSS layers.

**Format.** `public/game-assets/Backgrounds/<set>/<day|night>/1.webp` to `5.webp`, each 576 × 324, saved as lossless WebP (about a quarter the size of the same PNG, pixel for pixel). Layer 1 is an opaque sky; layers 2 to 5 are transparent and tile horizontally. `sun.webp`, the same size, holds just the sun (the moon at night). It is drawn once and never tiled, between the sky and layer 2, so a wide screen shows one sun; the homepage places it at the same fraction of the screen width as it sits in the tile (`sunX` in `SCENES` in `src/lib/site.ts`, which must match the script). On a portrait screen that would put it behind the title, so there it sits in the top-left corner instead (`PORTRAIT_SUN` in `backdrop.ts`).

**Landmarks.** Fuji, the towers, the castle, the bridges, the pagodas, the gates and the tea house live in `N-landmark.webp`, drawn over layer N. On the homepage each crosses the screen once at its layer's speed, then comes back from off the right edge, so a wide screen shows one of each at a time; a pass is always a whole number of tiles, so a landmark comes back to the same patch of hill. A screen narrower than a tile (a phone, a tall window) can't show two, so there a landmark comes round with every tile, and a layer whose landmark would open off screen starts drifted far enough to show it (`shiftsFor` in `backdrop.ts`, using the tile x given for each landmark layer in `SCENES`). Landmarks the script marks `behind` (Fuji, the tea house and its gate) have whatever of the layer covers them cut out. The 404 page shows them once, centred. In the game the view is one tile wide, so a landmark in every tile would often show twice, one leaving as the next arrives; each is drawn in every second tile, starting with the one in view when its scene comes in (`placeMarks` in `src/game/engine.ts`). The game also names each place as a run reaches it, in small type down in the road for a few seconds (`.game-place`). Which layers have one, and where in the tile it is, is listed under `landmarks` in `SCENES` in `src/lib/site.ts`, which must match the script.

**Source.** Scenes 1 to 4 are drawn by `tools/scenes/tokyo.lua` and 5 to 20 by `tools/scenes/journey.lua`, scripts run inside Aseprite; both load the shared shapes and the output step from `tools/scenes/kit.lua`. They build each layer from shape functions and a seeded random generator, and draw day and night from the same layout with different palettes. To regenerate, set the global `SCENE_OUT_DIR` to the `Backgrounds` folder and run a script. To add a scene, add a scene function to a script (the rules that keep a scene drawing cleanly are at the top of `journey.lua`), create its `<set>/day` and `<set>/night` folders, and add it to `SCENES` in `src/lib/site.ts`.

### 4.4 Obstacle art

Obstacles are the 💩 emoji in whatever font the visitor's device provides. Because the glyph differs by platform, `assets.ts` renders it once per size, crops it to its visible pixels and fits it to the hitbox size, so the drawing always matches what can be hit.

### 4.5 Skins

Recolours of the robot sprite sheet. Six unlock with the player's best score in any mode; four are secrets, found on the homepage and shown as a locked "???" with a clue until then:

| Skin | Unlocks at |
| --- | --- |
| Classic | 0 |
| Sakura | 300 |
| Mint | 800 |
| Sunset | 1,800 |
| Midnight | 3,500 |
| Gold | 10,000 |
| Tsuki | catch the moon rabbit (see section 6) |
| Springy | make the robot in the hero jump 30 times in one visit |
| Voyager | see every scene with the hero's scene button (counted across visits, in `Profile.seen`) |
| Retro | type the Konami code, which also throws the confetti party |

`skins.ts` recolours the sheet in the browser, keeping the original outlines and shading. The chosen skin is worn in the game and by the homepage mascot. A secret is unlocked with `findSecret` in `profile.ts`, and the first time, `Secrets.tsx` shows the new skin in a pill along the bottom of the window.

### 4.6 Controls and layout

| Input | Action |
| --- | --- |
| Space, ↑, W, click or tap | Start, jump (hold for height), resume, retry |
| P | Pause |
| M | Mute |
| Esc | Close a dialog, or exit the game |

The game screen is the largest 16:9 box that fits, sized entirely in CSS with container units. On a handheld held upright the stage is rotated 90° to fill the screen; name entry and the leaderboard stay upright. The whole screen, letterbox bars included, is the jump button. Safe-area insets keep the game clear of notches.

### 4.7 Sound

Jump and death effects play through Web Audio for low latency; a zone chime is synthesised; the soundtrack streams through an `<audio>` element. Audio unlocks on the first key press or completed touch.

### 4.8 Player data

Stored in `localStorage` under `cortaku.profile`: best endless score, best score ever, today's daily best and its date, chosen skin, mute setting, last leaderboard name and secret skins found. The legacy `highScore` key from the original game is still read and written.

## 5. Leaderboard

### 5.1 Design

Scores live in one Supabase table, `cortaku_high_scores`. The browser reads it directly through Supabase's REST API with the project's publishable key (`src/lib/scores.ts`). Scores are posted through the Worker, which replays each run before saving it (5.4).

### 5.2 Schema

| Column | Type | Notes |
| --- | --- | --- |
| `id` | bigint identity | primary key |
| `player_name` | text | 1 to 15 characters |
| `score` | integer | 0 to 1,000,000 |
| `challenge_date` | date | null for an endless run; the UTC date for a daily run |
| `run_id` | text, unique | an endless run's ticket id; for a daily run, a hash of its inputs (`daily:<date>:<hash>`), or the ticket id if it is very short. Either way each run posts once |
| `ip_address` | text | set by trigger; not readable by clients |
| `created_at` | timestamptz | set by trigger |

### 5.3 Access rules

All enforced in the database (`supabase/migrations/`):

- Row-level security is on. Anonymous clients may select `id`, `player_name`, `score` and `challenge_date`. Nothing else: no updates, no deletes, no access to `ip_address`.
- New scores go through `cortaku_post_score`, a `security definer` function that only accepts calls carrying the shared key in `private.cortaku_settings`. Only the Worker holds that key (its `RUN_SECRET`).
- A daily score is accepted only for today's or yesterday's UTC date.
- A `before insert` trigger trims the name, records the visitor's address (passed along by the Worker), and rejects more than five posts a minute from one address.

### 5.4 Verification

The rules are deterministic (4.1), so a run is fully described by its seed and its inputs.

1. When the game opens it asks `/api/run` for a ticket: a random id, the endless seed and the time, signed with HMAC-SHA256. A spare ticket is always fetched ahead (and dropped after 6 hours, well before the Worker's 12-hour limit), so starting a run rarely waits on the network; when it must, it waits up to 3 seconds and then plays without one.
2. The engine records every press and release by simulation tick (`replay.ts`).
3. To post, the browser sends the ticket, the inputs, the name and the score to `/api/score`. The Worker checks the signature and the ticket's age, replays the inputs through the same `Sim` (the daily seed comes from the date), and requires the replay to die with the claimed score. It also refuses a run that arrives faster than it took to play. Only then does it post the replayed score. The daily course is the same for everyone, so a daily run of ten or more inputs is keyed on the run itself, not its ticket: the same run can't be posted twice under fresh tickets.

This stops edited scores, forged requests and instant scripted runs. A bot that plays in real time could still get through; stopping that would need the server to run the game live. A run started offline (no ticket) still plays, but can't be posted. Replaying 25 minutes of play takes about 15 ms; typical runs take 1 to 2 ms. On the Workers free plan (10 ms of CPU per request) runs longer than about 20 minutes may fail to post.

### 5.5 Keep-alive

Supabase pauses free-plan projects that see little activity for about a week. The Worker has a cron trigger that reads the leaderboard every 12 hours, which keeps the project active.

### 5.6 Other tables

The same Supabase project holds an unrelated Mealie database. The second migration enables row-level security on those tables with no policies, which closes them to the publishable key.

## 6. Homepage features

- **Hero.** The five scene layers scroll at different speeds with CSS animations and lean toward the pointer. A button steps through the scenes.
- **Seasons.** One canvas of pixel particles on a breeze that follows the pointer; a click or tap throws a burst. They follow the visitor's month: sakura in spring, glowing fireflies in summer, maple leaves in autumn, snow in winter (`?season=winter` and so on overrides it). It stops when off-screen or while the game is open.
- **Mascot.** The robot runs in place, hops when clicked, and speaks up after seven seconds of inactivity.
- **Game launch.** Opening and closing the game uses the View Transitions API to morph between the hero scene and the game. The game code is loaded on demand.
- **App launcher.** The Worker's `/api/status` sends a `HEAD` request to each app with a 4 s timeout and caches the result at the edge for 60 s. Any response below 500 counts as up, since a login redirect still means the app is running. An app that doesn't answer is shown as napping, and when all of them are down a note says the homelab is asleep.
- **Email.** The email card opens a pre-addressed message and also copies the address, because a `mailto:` link does nothing on a machine with no mail app.
- **Share card.** `opengraph-image.tsx` generates the social preview image at build time.
- **Theme lantern.** A pixel paper lantern hangs from the top of the screen, unlit by day and glowing at night. Clicking it, or dragging its tassel down, switches the theme with a tug and a swing. Until a visitor pulls it, the theme follows their clock, set by a script in `<head>` before the first paint.
- **Sharing.** After a run, Share copies a short result (one 🌸 per zone cleared, then the crash and the score; daily runs are numbered). Phones open the share sheet instead.
- **404.** A missing page shows the hero scene standing still, with the robot stopped at a gap in the road.
- **Analytics.** Cloudflare Web Analytics, cookieless, loaded only on cortaku.com itself so local and preview visits don't count.
- **Easter eggs.** The fifth pull lets a moon rabbit out of the lantern to hop across the road; catching it unlocks the secret Tsuki skin. The tenth snaps the cord: the lantern falls onto the hero's road and stays there until reload, and both it and the cord stub still switch the theme. The Konami code, on any page (the 404 page too), triggers a short rainbow party and unlocks the secret Retro skin.
- **Accessibility.** All motion (parallax, petals, mascot, transitions) is disabled under `prefers-reduced-motion`. Controls are keyboard reachable and labelled.

## 7. Build and run

### Local development

```bash
git clone https://github.com/Cortaku/Cortaku_Home_v2.git
cd Cortaku_Home_v2
npm install
npm run dev
```

The site is served at http://localhost:3000. No configuration is needed, but the Worker endpoints don't exist there: app status stays "checking" and scores can't be posted.

To run the Worker locally, put the run secret in a `.dev.vars` file (gitignored) and use `npm run preview`:

```
RUN_SECRET=<the same value as the database's score_key>
```

### Scripts

| Command | Purpose |
| --- | --- |
| `npm run dev` | Next.js development server |
| `npm run build` | Checks the scene art (`check:art`), then builds both sites: the personal site to `./out`, the studio site to `./out/_studio` |
| `npm run dev:studio` | Dev server for the studio site (`npm run dev` is the personal site) |
| `npm run preview` | Build, then serve through the Worker locally (`wrangler dev`) |
| `npm run deploy` | Build, then `wrangler deploy` |
| `npm run lint` | ESLint |
| `npm test` | Vitest |
| `npm run check:art` | Checks the generated scene art (`tools/scenes/art.test.ts`): every layer present and tile-sized, day skies opaque, solid ground under the road, and suns and landmarks where `SCENES` in `src/lib/site.ts` says. Runs before every build, so a bad regeneration stops a deploy |

### Hosting

The site runs on Cloudflare Workers as `cortaku-home`, configured in `wrangler.jsonc`:

- The static export in `./out` is served as Worker assets. Requests for files never run Worker code.
- Only `/api/*` reaches the Worker (`worker/index.ts`).
- A cron trigger runs the leaderboard keep-alive every 12 hours.
- The secret `RUN_SECRET` signs run tickets and authorises score posts (`npx wrangler secret put RUN_SECRET`). It must match `score_key` in the database's `private.cortaku_settings`.
- `www.cortaku.com` and `cortaku.com` are attached as custom domains.

Pushing to `main` on GitHub deploys automatically through Cloudflare Workers Builds, which runs `npm run build` and then `npx wrangler deploy`.

### Pointing at a different Supabase project

Run the migrations in `supabase/migrations/` in order, then store the run secret (never committed):

```sql
insert into private.cortaku_settings (name, value) values ('score_key', '<RUN_SECRET>');
```

Change `SUPABASE_URL` and `SUPABASE_KEY` in `src/lib/site.ts`, and set the same `RUN_SECRET` on the Worker.

## 8. Tests

`src/game/sim.test.ts` covers the rules:

- the speed curve and zone thresholds
- jump height, the short hop, and the input buffer
- identical output for identical seeds, and different output for different seeds
- a robot that never jumps dies
- every course is beatable: a scripted player survives three minutes on 150 different courses

`src/game/replay.test.ts` covers verification: recorded runs replay to exactly the same score and length (up to 25 minutes of play), a different seed or doctored inputs give a different result, malformed input lists are refused, and a long replay stays fast.

`src/game/share.test.ts` covers the share text and daily numbering. `src/game/road.test.ts` covers the road palette.

The engine and UI have no automated tests.

## 9. License

This project is open source and available for personal use and modification.
