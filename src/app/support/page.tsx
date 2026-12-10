import type { Metadata } from 'next';
import Link from 'next/link';
import { StudioDocument } from '@/components/studio/StudioChrome';
import { COMPANY, COMPANY_ADDRESS } from '@/lib/site';

export const metadata: Metadata = { title: `Support · ${COMPANY.name}`, alternates: { canonical: '/support' } };

const subject = (s: string) => `mailto:${COMPANY.email}?subject=${encodeURIComponent(s)}`;

export default function SupportPage() {
  return (
    <StudioDocument eyebrow="Help" title="Support">
      <p>
        Need help with one of our games, found a bug, or have a question? Email us at{' '}
        <a href={subject('Support request')}>{COMPANY.email}</a>. Tell us which game and device you&rsquo;re playing
        on, and we&rsquo;ll get back to you as soon as we can.
      </p>

      <h2>Common questions</h2>

      <h3>The game won&rsquo;t load or runs slowly</h3>
      <p>
        Make sure your browser is up to date, then reload the page. JumpBot is made to run in any up-to-date browser,
        on computers, phones and tablets. If it still won&rsquo;t play, tell us which browser and device you&rsquo;re
        using.
      </p>

      <h3>My score didn&rsquo;t appear on the leaderboard</h3>
      <p>
        Scores are checked before they are saved, and there is a short wait between scores posted from the same
        connection. If a score still
        doesn&rsquo;t appear, <a href={subject('Missing score')}>let us know</a> roughly when you played.
      </p>

      <h3>I want my name removed from a leaderboard</h3>
      <p>
        <a href={subject('Remove my leaderboard entry')}>Email us</a> the name and score, and we&rsquo;ll remove it.
        Our <Link href="/privacy">privacy policy</Link> explains what else you can ask us for.
      </p>

      <h3>I lost my best score or colors</h3>
      <p>
        These are kept in your browser on your device. Clearing your browser&rsquo;s data, or playing in a private
        window or on another device, starts fresh.
      </p>

      <h3>Business, press and partnerships</h3>
      <p>
        Email <a href={subject('Business inquiry')}>{COMPANY.email}</a> with a few details and we&rsquo;ll reply.
      </p>

      <h2>Company</h2>
      <address>
        {COMPANY.legalName}
        <br />
        {COMPANY_ADDRESS}
        <br />
        {COMPANY.country}
        <br />
        <a href={`mailto:${COMPANY.email}`}>{COMPANY.email}</a>
        <br />
        <a href={COMPANY.phoneLink}>{COMPANY.phone}</a>
      </address>
    </StudioDocument>
  );
}
