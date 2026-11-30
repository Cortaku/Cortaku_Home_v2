'use client';

import { ThemeProvider } from 'next-themes';
import ArcadeProvider from '@/components/ArcadeProvider';
import Secrets from '@/components/Secrets';

export function Providers({ children }: { children: React.ReactNode }) {
  return (
    <ThemeProvider attribute="class" defaultTheme="system" enableSystem>
      <ArcadeProvider>
        {children}
        {/* On every page: a secret (the Konami code) can be found on the 404 page too. */}
        <Secrets />
      </ArcadeProvider>
    </ThemeProvider>
  );
}
