import PersonalHome from '@/components/PersonalHome';
import StudioHome from '@/components/studio/StudioHome';
import { STUDIO_SITE } from '@/lib/site';

export default function HomePage() {
  return STUDIO_SITE ? <StudioHome /> : <PersonalHome />;
}
