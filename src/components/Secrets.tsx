'use client';

import { useEffect, useState } from 'react';
import { SECRET_FOUND } from '@/game/profile';
import { SKINS, loadSkinSheet } from '@/game/skins';

const TOAST_MS = 4000;

/**
 * Says so whenever a secret skin is found anywhere on the page (see findSecret), with a pill showing the new
 * skin for a few seconds.
 */
export default function Secrets() {
  const [found, setFound] = useState<{ id: string; name: string; art: string | null; key: number } | null>(null);

  useEffect(() => {
    let timer: ReturnType<typeof setTimeout> | undefined;
    const onFound = (e: Event) => {
      const id = (e as CustomEvent<string>).detail;
      const skin = SKINS.find((s) => s.id === id);
      if (!skin) return;
      const key = Date.now();
      setFound({ id, name: skin.name, art: null, key });
      loadSkinSheet(id)
        .then((sheet) => setFound((prev) => (prev?.key === key ? { ...prev, art: sheet.url } : prev)))
        .catch(() => {});
      clearTimeout(timer);
      timer = setTimeout(() => setFound(null), TOAST_MS);
    };
    window.addEventListener(SECRET_FOUND, onFound);
    return () => {
      window.removeEventListener(SECRET_FOUND, onFound);
      clearTimeout(timer);
    };
  }, []);

  if (!found) return null;
  return (
    <p key={found.key} className="secret-toast" role="status">
      <span className="skin-art" style={found.art ? { backgroundImage: `url(${found.art})` } : undefined} />
      Secret skin found: {found.name}
    </p>
  );
}
