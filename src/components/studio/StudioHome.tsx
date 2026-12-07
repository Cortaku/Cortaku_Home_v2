import Link from 'next/link';
import { ArrowUpRight, LifeBuoy, Mail, MapPin, Monitor, Paintbrush, Phone, Smartphone, type LucideIcon } from 'lucide-react';
import InstagramIcon from './InstagramIcon';
import PlayPrototype from './PlayPrototype';
import StudioHero from './StudioHero';
import { StudioFooter, StudioHeader } from './StudioChrome';
import {
  COMPANY, COMPANY_MAP_LINK, LANDMARK_LAYERS, SCENE_COUNT, SITE_URL, STUDIO_INSTAGRAM, STUDIO_REGION, SUN_X,
} from '@/lib/site';

const PILLARS: { icon: LucideIcon; title: string; body: string }[] = [
  {
    icon: Monitor,
    title: 'PC games on Steam',
    body: 'Original games for Windows PCs, released and updated through Steam.',
  },
  {
    icon: Smartphone,
    title: 'Mobile games',
    body: 'Games built for touch on iPhone, iPad and Android, released on the App Store and Google Play.',
  },
  {
    icon: Paintbrush,
    title: 'Designed in-house',
    body: 'Every game is designed and programmed in the studio, so each one has its own look, feel and ideas.',
  },
];

/** The card art for JumpBot: one of its scenes, layer by layer, the way the game draws it. */
const CARD_SCENE = 8;
function sceneLayers(set: number) {
  const dir = `/game-assets/Backgrounds/${set}/day`;
  const marks = LANDMARK_LAYERS[set] ?? [];
  const bottomUp: { url: string; size: string; repeat: string; position: string }[] = [
    { url: `${dir}/1.webp`, size: '100% 100%', repeat: 'no-repeat', position: '0 0' },
    { url: `${dir}/sun.webp`, size: 'auto 100%', repeat: 'no-repeat', position: `${SUN_X[set] * 100}% 0` },
  ];
  for (let n = 2; n <= 5; n++) {
    bottomUp.push({ url: `${dir}/${n}.webp`, size: 'auto 100%', repeat: 'repeat-x', position: '50% 0' });
    if (marks.includes(n)) bottomUp.push({ url: `${dir}/${n}-landmark.webp`, size: 'auto 100%', repeat: 'no-repeat', position: '50% 0' });
  }
  // CSS lists backgrounds top layer first.
  const layers = bottomUp.reverse();
  return {
    backgroundImage: layers.map((l) => `url(${l.url})`).join(', '),
    backgroundSize: layers.map((l) => l.size).join(', '),
    backgroundRepeat: layers.map((l) => l.repeat).join(', '),
    backgroundPosition: layers.map((l) => l.position).join(', '),
  };
}

/** Organization details for search engines, matching what the page says. */
const ORGANIZATION = {
  '@context': 'https://schema.org',
  '@type': 'Organization',
  name: COMPANY.legalName,
  alternateName: COMPANY.name,
  url: SITE_URL,
  email: COMPANY.email,
  telephone: '+1-707-992-5532',
  sameAs: [STUDIO_INSTAGRAM.url],
  address: {
    '@type': 'PostalAddress',
    streetAddress: COMPANY.street,
    addressLocality: COMPANY.city,
    addressRegion: COMPANY.region,
    postalCode: COMPANY.postalCode,
    addressCountry: 'US',
  },
};

/** The Cortaku Studios company homepage. Shown when STUDIO_SITE is true. */
export default function StudioHome() {
  return (
    <>
      <StudioHeader />

      <main>
        <StudioHero />

        <section id="studio" className="section">
          <div className="section-inner">
            <p className="eyebrow">The studio</p>
            <h2>Small studio. Handmade games.</h2>
            <p className="lede studio-lede">
              {COMPANY.legalName} is an independent game developer based in {STUDIO_REGION}. We design,
              build and publish original games for PC on Steam and for mobile devices on the App Store and Google
              Play.
            </p>
            <ul className="pillars">
              {PILLARS.map(({ icon: Icon, title, body }) => (
                <li key={title} className="pillar">
                  <span className="pillar-icon"><Icon className="size-6" aria-hidden="true" /></span>
                  <h3>{title}</h3>
                  <p>{body}</p>
                </li>
              ))}
            </ul>
          </div>
        </section>

        <section id="games" className="section section-alt">
          <div className="section-inner">
            <p className="eyebrow">Games</p>
            <h2>What we&rsquo;re making</h2>
            <div className="game-list">
            <article className="game-card">
              <div className="game-art game-art-photo" role="img" aria-label="Space Waste gameplay: a starfighter among drifting rocks and two glowing black holes">
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src="/studio/space-waste.webp" alt="" width={960} height={516} />
              </div>
              <div className="game-body">
                <p className="game-status">In development</p>
                <h3>Space Waste</h3>
                <p className="game-platforms">Coming to Steam for Windows and Steam Deck</p>
                <p>
                  A fast arcade shooter where gravity changes everything. Pilot a ship that keeps its momentum through
                  ten sectors of drifting rock, where black holes bend your shots, the rocks and your ship. Blast
                  asteroids into ever smaller pieces, collect star dust to upgrade at the station between sectors, and
                  face bosses like the Mothership and the Swarm Queen.
                </p>
                <ul className="game-features">
                  <li>A 50-wave campaign across 10 sectors, with bosses</li>
                  <li>Endless, Daily Challenge and Classic modes</li>
                  <li>Steam achievements, leaderboards and cloud saves</li>
                </ul>
              </div>
            </article>

            <article className="game-card">
              <div className="game-art game-art-neon" role="img" aria-label="The BrickTrip logo in glowing neon over rows of neon bricks">
                <span className="neon-bricks" aria-hidden="true">
                  {Array.from({ length: 18 }, (_, i) => <span key={i} />)}
                </span>
                <span className="neon-logo" aria-hidden="true"><b>BRICK</b><b>TRIP</b></span>
                <span className="neon-ball" aria-hidden="true" />
                <span className="neon-paddle" aria-hidden="true" />
              </div>
              <div className="game-body">
                <p className="game-status">In development</p>
                <h3>BrickTrip</h3>
                <p className="game-platforms">Coming to iOS and Android</p>
                <p>
                  A neon breakout that trips out the deeper you go. Bounce, curve and blast the ball through 100 levels
                  that start calm and slowly turn psychedelic, with a boss every ten levels, then keep going in the
                  endless Roulette, where every round brings new rules.
                </p>
                <ul className="game-features">
                  <li>More than 20 brick types and 19 power-ups</li>
                  <li>Spin paddles that curve the ball</li>
                  <li>Leaderboards, plus reduced-motion and colorblind options</li>
                </ul>
              </div>
            </article>

            <article className="game-card">
              <div className="game-art" style={sceneLayers(CARD_SCENE)} role="img" aria-label="A scene from JumpBot: San Francisco by day">
                <span className="game-robot" aria-hidden="true" />
              </div>
              <div className="game-body">
                <p className="game-status game-status-play">Just for fun</p>
                <h3>JumpBot</h3>
                <p className="game-platforms">Free to play right here in your browser</p>
                <p>
                  A one-button runner about a small robot on a long trip. Jump the gaps across {SCENE_COUNT} hand-drawn
                  places, from Mount Fuji to London, each with its own day and night. Chase a spot on the global
                  leaderboard, or take on the Daily Run, one shared course that changes every 24 hours.
                </p>
                <div className="game-card-actions">
                  <PlayPrototype />
                  <span className="game-note">Press Space, click or tap to jump.</span>
                </div>
              </div>
            </article>
            </div>
          </div>
        </section>

        <section id="contact" className="section">
          <div className="section-inner">
            <p className="eyebrow">Contact</p>
            <h2>Get in touch</h2>
            <p className="lede">For business inquiries, publishing, press or player support, email us and we&rsquo;ll get back to you.</p>
            <div className="contact-grid">
              <div className="contact-card">
                <h3>{COMPANY.legalName}</h3>
                <address>
                  <a href={COMPANY_MAP_LINK} target="_blank" rel="noopener noreferrer" className="contact-line">
                    <MapPin className="size-5" aria-hidden="true" />
                    <span>
                      <span className="contact-kind">Business address</span>
                      {COMPANY.street}
                      <br />
                      {COMPANY.city}, {COMPANY.region} {COMPANY.postalCode}
                      <br />
                      {COMPANY.country}
                    </span>
                    <ArrowUpRight className="size-4 contact-arrow" aria-hidden="true" />
                  </a>
                  <a href={`mailto:${COMPANY.email}`} className="contact-line">
                    <Mail className="size-5" aria-hidden="true" />
                    <span>{COMPANY.email}</span>
                  </a>
                  <a href={COMPANY.phoneLink} className="contact-line">
                    <Phone className="size-5" aria-hidden="true" />
                    <span>{COMPANY.phone}</span>
                  </a>
                  <a href={STUDIO_INSTAGRAM.url} target="_blank" rel="noopener noreferrer" className="contact-line">
                    <InstagramIcon className="size-5" />
                    <span>{STUDIO_INSTAGRAM.handle}</span>
                    <ArrowUpRight className="size-4 contact-arrow" aria-hidden="true" />
                  </a>
                </address>
              </div>
              <div className="contact-card">
                <h3>Players</h3>
                <p>Trouble with a game, or want your leaderboard name removed? Our support page has answers and a way to reach us.</p>
                <Link href="/support" className="contact-line">
                  <LifeBuoy className="size-5" aria-hidden="true" />
                  <span>Support</span>
                  <ArrowUpRight className="size-4 contact-arrow" aria-hidden="true" />
                </Link>
              </div>
            </div>
          </div>
        </section>
      </main>

      <StudioFooter />
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(ORGANIZATION) }} />
    </>
  );
}
