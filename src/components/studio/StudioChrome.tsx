import Link from 'next/link';
import Logo from '@/components/Logo';
import InstagramIcon from './InstagramIcon';
import ThemeToggle from '@/components/ThemeToggle';
import { COMPANY, COMPANY_ADDRESS, STUDIO_INSTAGRAM } from '@/lib/site';

/** The company site's header. Links go through "/" so they also work from the policy pages. */
export function StudioHeader() {
  return (
    <header className="site-header">
      <Link href="/" className="brand" aria-label={`${COMPANY.name}, home`}>
        <Logo className="size-7" />
        <span>{COMPANY.name}</span>
      </Link>
      <nav className="site-nav" aria-label="Sections">
        <Link href="/#studio">Studio</Link>
        <Link href="/#games">Games</Link>
        <Link href="/#contact">Contact</Link>
      </nav>
      <div className="site-tools">
        <ThemeToggle />
      </div>
    </header>
  );
}

export function StudioFooter() {
  return (
    <footer className="site-footer studio-footer">
      <div className="studio-footer-company">
        <span className="brand">
          <Logo className="size-5" />
          {COMPANY.legalName}
        </span>
        <span>{COMPANY_ADDRESS}</span>
        <span>© {new Date().getFullYear()} {COMPANY.legalName}. All rights reserved.</span>
      </div>
      <nav className="studio-footer-links" aria-label="Legal and support">
        <Link href="/support">Support</Link>
        <Link href="/privacy">Privacy policy</Link>
        <Link href="/terms">Terms of use</Link>
        <a href={STUDIO_INSTAGRAM.url} target="_blank" rel="noopener noreferrer" className="footer-social" aria-label={`Instagram ${STUDIO_INSTAGRAM.handle}`}>
          <InstagramIcon className="size-4" />
          {STUDIO_INSTAGRAM.handle}
        </a>
      </nav>
    </footer>
  );
}

/** A plain document page (privacy, terms, support) inside the company header and footer. */
export function StudioDocument({ eyebrow, title, updated, children }: {
  eyebrow: string;
  title: string;
  updated?: string;
  children: React.ReactNode;
}) {
  return (
    <>
      <StudioHeader />
      <main className="section doc-page">
        <article className="section-inner doc">
          <p className="eyebrow">{eyebrow}</p>
          <h1>{title}</h1>
          {updated && <p className="doc-updated">Last updated {updated}</p>}
          {children}
        </article>
      </main>
      <StudioFooter />
    </>
  );
}
