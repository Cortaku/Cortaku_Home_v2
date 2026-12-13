import type { Metadata } from 'next';
import Link from 'next/link';
import { StudioDocument } from '@/components/studio/StudioChrome';
import { COMPANY, COMPANY_ADDRESS, POLICIES_UPDATED } from '@/lib/site';

export const metadata: Metadata = { title: `Terms of use · ${COMPANY.name}`, alternates: { canonical: '/terms' } };

export default function TermsPage() {
  return (
    <StudioDocument eyebrow="Legal" title="Terms of use" updated={POLICIES_UPDATED}>
      <p>
        These terms cover your use of cortakustudios.com and the games playable on it, run by {COMPANY.legalName}{' '}
        (&ldquo;we&rdquo;, &ldquo;us&rdquo;). By using the site you agree to them. Games we release on the App Store,
        Google Play or Steam are also covered by that store&rsquo;s terms.
      </p>

      <h2>Using the site and games</h2>
      <p>
        You may play the games on this site for free, for your own personal, non-commercial enjoyment. Please don&rsquo;t
        try to break, overload or get around the site&rsquo;s security, or post scores you did not earn by playing.
      </p>

      <h2>Leaderboards</h2>
      <p>
        Names you put on a leaderboard are shown publicly. Don&rsquo;t use names that are offensive, impersonate someone
        else, or include personal details such as phone numbers. We may remove any entry, including scores we believe
        were not earned fairly, without notice.
      </p>

      <h2>Our content</h2>
      <p>
        The games, artwork, characters, music, code and other content on this site are owned by or licensed to{' '}
        {COMPANY.legalName} and are protected by copyright and trademark law. You may share screenshots and videos of our games; please
        don&rsquo;t copy, sell or redistribute the games or their art.
      </p>

      <h2>Prototypes</h2>
      <p>
        Games on this site may be prototypes or works in progress. They can change, reset scores or be taken down at
        any time.
      </p>

      <h2>Privacy</h2>
      <p>
        Our <Link href="/privacy">privacy policy</Link> explains what we collect and why.
      </p>

      <h2>No warranty</h2>
      <p>
        The site and games are provided &ldquo;as is&rdquo; and &ldquo;as available&rdquo;, without warranties of any
        kind. To the fullest extent the law allows, we are not liable for any indirect or consequential loss arising
        from your use of the site or games.
      </p>

      <h2>Governing law</h2>
      <p>These terms are governed by the laws of the State of Florida, United States.</p>

      <h2>Changes</h2>
      <p>We may update these terms. The date at the top shows when they last changed.</p>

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
