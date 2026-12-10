import type { Metadata } from 'next';
import PersonalHome from '@/components/PersonalHome';
import StudioHome from '@/components/studio/StudioHome';
import { STUDIO_SITE } from '@/lib/site';

export const metadata: Metadata = { alternates: { canonical: '/' } };

export default function HomePage() {
  return STUDIO_SITE ? <StudioHome /> : <PersonalHome />;
}
