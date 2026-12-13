import type { Metadata } from 'next';
import Link from 'next/link';
import { StudioDocument } from '@/components/studio/StudioChrome';
import { COMPANY, COMPANY_ADDRESS, POLICIES_UPDATED } from '@/lib/site';

export const metadata: Metadata = { title: `Privacy policy · ${COMPANY.name}`, alternates: { canonical: '/privacy' } };

// Describes what this site and the browser game actually do: worker/index.ts and supabase/migrations for the
// leaderboard, src/game/profile.ts for what stays on the device, layout.tsx for the analytics beacon.
export default function PrivacyPage() {
  return (
    <StudioDocument eyebrow="Legal" title="Privacy policy" updated={POLICIES_UPDATED}>
      <p>
        This policy explains what information {COMPANY.legalName} (&ldquo;we&rdquo;, &ldquo;us&rdquo;) collects through
        cortakustudios.com and the games we make, how we use it, and the choices you have.
      </p>

      <h2>What we collect</h2>
      <h3>When you post a score</h3>
      <p>
        If you choose to put a score on a JumpBot leaderboard, we store the name you enter, your score, the date of a
        Daily Run, and the button presses from that run, which we replay to check that the score is genuine. We also
        record the IP address the score was sent from, only to limit how often scores can be posted and to stop abuse.
        Names and scores are shown publicly on the leaderboard; IP addresses and replays are not.
      </p>
      <h3>On your device</h3>
      <p>
        The game keeps your best score, unlocked colors and the places you have visited in your browser&rsquo;s local
        storage so they are there next time. This stays on your device and is not sent to us. Clearing your
        browser&rsquo;s site data removes it.
      </p>
      <h3>Site analytics</h3>
      <p>
        We use Cloudflare Web Analytics to count visits and page views. It does not use cookies, does not track you
        across other sites, and gives us only totals, not information about individual visitors.
      </p>
      <h3>When you contact us</h3>
      <p>If you email us, we keep your email address and message so we can reply and help.</p>

      <h2>What we don&rsquo;t do</h2>
      <ul>
        <li>We do not sell or rent personal information.</li>
        <li>We do not show advertising or use advertising trackers.</li>
        <li>We do not use cookies to track you.</li>
        <li>We do not ask for accounts, passwords or payment details on this site.</li>
      </ul>

      <h2>Who processes it for us</h2>
      <p>
        The site runs on Cloudflare, which hosts our pages and provides the analytics described above. Leaderboard
        scores are stored in a database run by Supabase. These providers handle data only to provide their services
        to us.
      </p>

      <h2>Our games on app stores</h2>
      <p>
        When we release games on the App Store, Google Play or Steam, we will update this policy to describe anything
        those games collect before they are released, and each store listing will link here. Purchases made through
        a store are handled by that store; we never see your payment details.
      </p>

      <h2>Keeping and deleting information</h2>
      <p>
        Leaderboard entries are kept while the leaderboard runs. Emails are kept for as long as needed to help you. To
        have a leaderboard entry removed, or to ask what we hold about you or to delete it, email us from the{' '}
        <Link href="/support">support page</Link> and we will act on it promptly.
      </p>

      <h2>Children</h2>
      <p>
        Our site and games are not directed at children under 13, and we do not knowingly collect personal
        information from them. If you believe a child has sent us personal information, contact us and we will
        delete it.
      </p>

      <h2>Changes</h2>
      <p>If we change this policy, we will post the new version here and update the date at the top.</p>

      <h2>Contact</h2>
      <address>
        {COMPANY.legalName}
        <br />
        {COMPANY_ADDRESS}
        <br />
        <a href={`mailto:${COMPANY.email}`}>{COMPANY.email}</a>
        <br />
        <a href={COMPANY.phoneLink}>{COMPANY.phone}</a>
      </address>
    </StudioDocument>
  );
}
