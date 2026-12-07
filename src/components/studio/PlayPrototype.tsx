'use client';

import { Play } from 'lucide-react';
import { useArcade } from '@/components/ArcadeProvider';

/** Opens the browser build of JumpBot over the page. */
export default function PlayPrototype() {
  const { openGame } = useArcade();
  return (
    <button type="button" className="btn-arcade btn-arcade-sm" onClick={openGame}>
      <Play className="size-4 fill-current" aria-hidden="true" />
      Play JumpBot
    </button>
  );
}
