// Builds both sites from this one codebase into ./out, which the Worker serves (worker/index.ts):
//   out/          the personal homepage, for cortaku.com
//   out/_studio/  the Cortaku Studios company site, for cortakustudios.com
// Each is a complete static export of its own (pages, /_next files, public assets); NEXT_PUBLIC_SITE picks which
// one a build is (STUDIO_SITE in src/lib/site.ts). The Worker maps studio-domain paths into out/_studio.
//
//   node tools/build-sites.mjs              build both
//   node tools/build-sites.mjs dev studio   `next dev` as the studio site (or `dev personal`)
import { spawnSync } from 'node:child_process';
import { appendFileSync, existsSync, readFileSync, renameSync, rmSync } from 'node:fs';

const OUT = 'out';
const STUDIO_OUT = `${OUT}/_studio`;
// `next build` empties ./out each time, so the studio export waits here while the personal one builds.
const HOLD = '.out-studio';

function next(command, site) {
  console.log(`\n> next ${command} (${site} site)\n`);
  const result = spawnSync(`npx next ${command}`, {
    stdio: 'inherit',
    shell: true,
    env: { ...process.env, NEXT_PUBLIC_SITE: site },
  });
  if (result.status !== 0) process.exit(result.status ?? 1);
}

const [mode = 'build', site = 'studio'] = process.argv.slice(2);

if (mode === 'dev') {
  next('dev', site);
} else {
  rmSync(HOLD, { recursive: true, force: true });
  next('build', 'studio');
  renameSync(OUT, HOLD);
  next('build', 'personal');
  if (existsSync(STUDIO_OUT)) throw new Error(`${STUDIO_OUT} is a path the personal site uses`);
  renameSync(HOLD, STUDIO_OUT);
  // Cloudflare reads only the top-level _headers, and matches it against the path inside the assets, so the
  // studio's rules (public/_headers) move there with the folder in front: /x becomes /_studio/x.
  const studioHeaders = `${STUDIO_OUT}/_headers`;
  if (existsSync(studioHeaders)) {
    const rules = readFileSync(studioHeaders, 'utf8').replace(/^\//gm, '/_studio/');
    appendFileSync(`${OUT}/_headers`, `\n${rules}`);
    rmSync(studioHeaders);
  }
  console.log(`\nBuilt ${OUT} (cortaku.com) and ${STUDIO_OUT} (cortakustudios.com).`);
}
